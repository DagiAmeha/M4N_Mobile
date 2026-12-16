import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import '../../core/theme/sanctuary.dart';
import '../../modules/home/controllers/home_controller.dart';
import '../../routes/app_routes.dart';
import '../api_constants.dart';
import '../models/app_notification.dart';
import 'auth_service.dart';

class NotificationService extends GetxService {
  static bool get pushSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static const _maxItems = 100;
  static const _permissionRequested = 'pushPermissionRequested';
  static const _deviceRoute = '/users/fcm-token';
  static const _inboxRoute = '/users/notifications';

  late final _auth = Get.find<AuthService>();
  final _storage = GetStorage();
  final _connect = GetConnect();
  FirebaseMessaging get _fcm => FirebaseMessaging.instance;
  final notifications = <AppNotificationItem>[].obs;
  final unreadCount = 0.obs;
  final permissionOff = false.obs;

  final _listeners = <StreamSubscription<dynamic>>[];
  final _accountWorkers = <Worker>[];
  String? _owner;
  String? _registeredToken;
  RemoteMessage? _pendingTap;
  bool _appReady = false;
  bool _detaching = false;
  bool _syncAgain = false;
  Future<void>? _sync;
  Future<void>? _inboxSync;
  DateTime? _clearedThrough;
  Timer? _retry;
  int _attempts = 0;
  int _accountRevision = 0;

  @override
  void onInit() {
    super.onInit();
    _connect.baseUrl = ApiConstants.baseUrl;
    _connect.timeout = const Duration(seconds: 10);
    _accountWorkers.add(ever(_auth.isLoggedIn, (_) => _syncAccount()));
    _accountWorkers.add(ever(_auth.userProfile, (_) => _syncAccount()));
    _syncAccount();
    if (!pushSupported) return;
    _listeners.add(FirebaseMessaging.onMessage.listen(_handleForeground));
    _listeners.add(FirebaseMessaging.onMessageOpenedApp.listen(_handleTap));
    _listeners.add(_fcm.onTokenRefresh.listen((_) => _syncDevice()));
  }

  void appReady() {
    if (_appReady || isClosed) return;
    _appReady = true;
    unawaited(refreshInbox());
    if (!pushSupported) return;
    if (_pendingTap case final message?) {
      _pendingTap = null;
      _handleTap(message);
    }
    unawaited(_initialNotification());
    refreshDeviceRegistration();
  }

  Future<void> _initialNotification() async {
    try {
      final message = await _fcm.getInitialMessage();
      if (!isClosed && message != null) _handleTap(message);
    } catch (_) {
      // The inbox remains accessible if the system could not return the tap.
    }
  }

  void _syncAccount() {
    final uid = _auth.signedInUserId;
    if (_owner == uid) return;
    _accountRevision++;
    _owner = uid;
    _detaching = false;
    _registeredToken = null;
    _inboxSync = null;
    _clearedThrough = uid == null
        ? null
        : DateTime.tryParse(_storage.read<String>(_clearKey(uid)) ?? '');
    permissionOff.value = false;
    final saved = uid == null ? null : _storage.read(_inboxKey(uid));
    final rows = saved is List ? saved : const [];
    notifications.assignAll(
      rows
          .whereType<Map>()
          .map(AppNotificationItem.fromJson)
          .whereType<AppNotificationItem>()
          .take(_maxItems),
    );
    _updateCount();
    refreshDeviceRegistration();
    unawaited(refreshInbox());
  }

  String _inboxKey(String uid) =>
      'notificationInbox.${base64UrlEncode(utf8.encode(uid))}';

  String _clearKey(String uid) => '${_inboxKey(uid)}.clearedThrough';

  Future<void> forgetAccountInbox(String uid) async {
    await _storage.remove(_inboxKey(uid));
    await _storage.remove(_clearKey(uid));
  }

  bool _wasCleared(AppNotificationItem item) {
    final cutoff = _clearedThrough;
    return cutoff != null && !item.receivedAt.isAfter(cutoff);
  }

  Future<void> refreshInbox() {
    final uid = _owner;
    if (!_appReady || isClosed || _detaching || uid == null) {
      return Future.value();
    }
    final revision = _accountRevision;
    return _inboxSync ??= _fetchInbox(uid, revision).whenComplete(() {
      if (revision == _accountRevision) _inboxSync = null;
    });
  }

  Future<void> _fetchInbox(String uid, int revision) async {
    try {
      Future<Response<dynamic>?> fetch({bool refresh = false}) async {
        final bearer = await _auth.tokenForUser(uid, forceRefresh: refresh);
        if (!_isCurrent(uid, revision)) return null;
        return _connect.get(
          _inboxRoute,
          headers: {'Authorization': 'Bearer $bearer'},
        );
      }

      var response = await fetch();
      if (response?.statusCode == 401 && _isCurrent(uid, revision)) {
        response = await fetch(refresh: true);
      }
      final body = response?.body;
      if (!_isCurrent(uid, revision) ||
          response?.isOk != true ||
          body is! Map ||
          body['data'] is! List) {
        return;
      }
      final merged = {for (final item in notifications) item.id: item};
      final isOpen = Get.currentRoute == Routes.NOTIFICATIONS;
      for (final row in (body['data'] as List).whereType<Map>()) {
        final item = AppNotificationItem.fromJson(row);
        if (item != null && !_wasCleared(item)) {
          merged.putIfAbsent(item.id, () => isOpen ? item.markRead() : item);
        }
      }
      if (merged.length == notifications.length) return;
      final items = merged.values.toList()
        ..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));
      notifications.assignAll(items.take(_maxItems));
      _persist();
    } catch (_) {
      // Keep the locally saved inbox available while offline.
    }
  }

  void refreshDeviceRegistration() {
    _attempts = 0;
    _retry?.cancel();
    _syncDevice();
  }

  void _syncDevice() {
    final uid = _owner;
    if (!pushSupported || !_appReady || isClosed || _detaching || uid == null) {
      return;
    }
    if (_sync != null) {
      _syncAgain = true;
      return;
    }
    _sync = _register(uid, _accountRevision).whenComplete(() {
      _sync = null;
      if (_syncAgain) {
        _syncAgain = false;
        _syncDevice();
      }
    });
    unawaited(_sync);
  }

  bool _isCurrent(String uid, int revision) =>
      !isClosed &&
      !_detaching &&
      revision == _accountRevision &&
      _auth.signedInUserId == uid;

  Future<void> _register(String uid, int revision) async {
    try {
      var settings = await _fcm.getNotificationSettings();
      if (!_isCurrent(uid, revision)) return;
      if (!_allowsPush(settings) &&
          _storage.read<bool>(_permissionRequested) != true) {
        settings = await _fcm.requestPermission();
        await _storage.write(_permissionRequested, true);
        if (!_isCurrent(uid, revision)) return;
      }
      final allowed = _allowsPush(settings);
      permissionOff.value = !allowed;
      if (!allowed) return;
      if (defaultTargetPlatform == TargetPlatform.iOS &&
          await _fcm.getAPNSToken() == null) {
        _retryRegistration(uid, revision);
        return;
      }
      if (!_isCurrent(uid, revision)) return;
      final token = await _fcm.getToken();
      if (!_isCurrent(uid, revision)) return;
      if (token == null) {
        _retryRegistration(uid, revision);
        return;
      }
      if (_registeredToken == token) return;

      Future<Response<dynamic>?> send({bool refresh = false}) async {
        final bearer = await _auth.tokenForUser(uid, forceRefresh: refresh);
        if (!_isCurrent(uid, revision)) return null;
        return _connect.post(
          _deviceRoute,
          {'token': token},
          headers: {'Authorization': 'Bearer $bearer'},
        );
      }

      var response = await send();
      if (response?.statusCode == 401 && _isCurrent(uid, revision)) {
        response = await send(refresh: true);
      }
      if (!_isCurrent(uid, revision)) return;
      if (response?.isOk == true) {
        _registeredToken = token;
        _attempts = 0;
        _retry?.cancel();
      } else {
        _retryRegistration(uid, revision);
      }
    } catch (_) {
      _retryRegistration(uid, revision);
    }
  }

  bool _allowsPush(NotificationSettings settings) =>
      settings.authorizationStatus == AuthorizationStatus.authorized ||
      settings.authorizationStatus == AuthorizationStatus.provisional;

  void _retryRegistration(String uid, int revision) {
    if (!_isCurrent(uid, revision) || _attempts >= 4) return;
    _retry?.cancel();
    _retry = Timer(Duration(seconds: 2 << _attempts++), _syncDevice);
  }

  Future<void> prepareForSignOut() async {
    final uid = _owner;
    if (!pushSupported || uid == null) return;
    _detaching = true;
    _retry?.cancel();
    final token = _registeredToken;
    Future<void> unlink() async {
      if (token == null) return;
      final bearer = await _auth.tokenForUser(uid);
      await _connect.request(
        _deviceRoute,
        'DELETE',
        body: {'token': token},
        headers: {'Authorization': 'Bearer $bearer'},
      );
    }

    try {
      await Future.wait([
        unlink(),
        _fcm.deleteToken(),
      ]).timeout(const Duration(seconds: 3));
    } catch (_) {
      // Users can still sign out when offline or when push is unavailable.
    }
  }

  void signOutFailed() {
    _detaching = false;
    _registeredToken = null;
    refreshDeviceRegistration();
  }

  void _handleForeground(RemoteMessage message) {
    final item = _record(message);
    if (item == null ||
        !_appReady ||
        item.isRead ||
        Get.key.currentState == null) {
      return;
    }
    Get.closeCurrentSnackbar();
    Get.snackbar(
      item.title,
      item.body,
      snackPosition: SnackPosition.TOP,
      backgroundColor: ThemeProvider.colors.dock,
      colorText: ThemeProvider.colors.text,
      duration: const Duration(seconds: 5),
      onTap: (_) => openNotification(item),
    );
  }

  void _handleTap(RemoteMessage message) {
    if (!_appReady) {
      _pendingTap = message;
      return;
    }
    final item = _record(message, opened: true);
    if (item != null) openNotification(item);
  }

  AppNotificationItem? _record(RemoteMessage message, {bool opened = false}) {
    _syncAccount();
    final uid = _owner;
    final recipient = message.data['userId'];
    if (uid == null || _detaching || (recipient != null && recipient != uid)) {
      return null;
    }
    final item = AppNotificationItem.fromMessage(message);
    if (item == null || _wasCleared(item)) return null;
    final existing = notifications.firstWhereOrNull(
      (saved) => saved.id == item.id,
    );
    if (existing != null) return opened ? existing : null;
    final saved = opened || Get.currentRoute == Routes.NOTIFICATIONS
        ? item.markRead()
        : item;
    notifications.insert(0, saved);
    if (notifications.length > _maxItems) notifications.removeLast();
    _persist();
    return saved;
  }

  void openNotificationsInbox() {
    if (Get.currentRoute != Routes.NOTIFICATIONS) {
      Get.toNamed(Routes.NOTIFICATIONS);
    }
  }

  void markAllAsRead() {
    if (unreadCount.value == 0) return;
    notifications.assignAll(
      notifications.map((item) => item.markRead()).toList(),
    );
    _persist();
  }

  void clearNotifications() {
    final uid = _owner;
    for (final item in notifications) {
      final cutoff = _clearedThrough;
      if (cutoff == null || item.receivedAt.isAfter(cutoff)) {
        _clearedThrough = item.receivedAt;
      }
    }
    if (uid != null && _clearedThrough != null) {
      unawaited(
        _storage
            .write(_clearKey(uid), _clearedThrough!.toIso8601String())
            .catchError((Object _) {}),
      );
    }
    notifications.clear();
    _persist();
  }

  void openNotification(AppNotificationItem item) {
    final index = notifications.indexWhere((saved) => saved.id == item.id);
    if (index < 0 || _owner != _auth.signedInUserId || _owner == null) return;
    if (!notifications[index].isRead) {
      notifications[index] = notifications[index].markRead();
      _persist();
    }
    final destination = item.destination ?? Routes.NOTIFICATIONS;
    if (destination == Routes.HOME && Get.isRegistered<HomeController>()) {
      unawaited(Get.find<HomeController>().loadDashboard());
    }
    if (Get.key.currentState != null && Get.currentRoute != destination) {
      Get.toNamed(destination);
    }
  }

  void _updateCount() {
    unreadCount.value = notifications.where((item) => !item.isRead).length;
  }

  void _persist() {
    _updateCount();
    final uid = _owner;
    if (uid == null) return;
    final rows = notifications.map((item) => item.toJson()).toList();
    unawaited(_storage.write(_inboxKey(uid), rows).catchError((Object _) {}));
  }

  @override
  void onClose() {
    _retry?.cancel();
    for (final listener in _listeners) {
      unawaited(listener.cancel());
    }
    for (final worker in _accountWorkers) {
      worker.dispose();
    }
    super.onClose();
  }
}
