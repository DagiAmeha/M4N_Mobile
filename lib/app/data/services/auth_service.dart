import 'dart:convert';
import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_storage/get_storage.dart';
import '../../routes/app_routes.dart';
import '../../widgets/app_feedback.dart';
import '../api_constants.dart';
import 'notification_service.dart';
import 'offline_books_service.dart';
import 'offline_teachings_service.dart';

class AuthService extends GetxService with WidgetsBindingObserver {
  AuthService({FirebaseAuth? firebaseAuth, GetConnect? sessionApi})
    : _firebaseAuth = firebaseAuth,
      _sessionApi = sessionApi ?? GetConnect(timeout: _sessionTimeout);

  final FirebaseAuth? _firebaseAuth;
  FirebaseAuth get _auth => _firebaseAuth ?? FirebaseAuth.instance;
  final _secureStorage = const FlutterSecureStorage();
  final GetConnect _sessionApi;
  static const _tokenKey = 'token';
  static const _userDataKey = 'user_data';
  static const _authUrl = '${ApiConstants.baseUrl}/auth';
  static const _sessionTimeout = Duration(seconds: 8);
  static const _sessionCheckInterval = Duration(seconds: 30);

  var isLoggedIn = false.obs;
  var token = "".obs;
  String? postSignInRoute;
  Future<void>? _sessionRestoration;
  StreamSubscription<User?>? _tokenChanges;
  Worker? _loginChanges;
  Timer? _sessionTimer;
  Future<void>? _signingOut;
  Future<void> _storageWrites = Future.value();
  int _sessionRevision = 0;
  bool _checkingSession = false;
  bool _deletingAccount = false;
  bool _establishingSession = false;

  // Firebase emits a token before registration/profile sync has completed.
  // Keep those events from opening a partially registered session.
  void beginSignIn() {
    _establishingSession = true;
    _sessionRevision++;
    isLoggedIn.value = false;
  }

  void finishSignIn() => _establishingSession = false;

  // Holds the MongoDB user data (username, _id, is_premium, etc.)
  var userProfile = <String, dynamic>{}.obs;

  // Keep track of events joined in this session
  var joinedEventIds = <String>{}.obs;

  @override
  void onInit() {
    super.onInit();
    unawaited(
      hydrateSession().then((_) {
        if (!isClosed) _initAuthListener();
      }),
    );
  }

  @override
  void onReady() {
    super.onReady();
    WidgetsBinding.instance.addObserver(this);
    _loginChanges = ever(isLoggedIn, (_) => _updateSessionChecks());
    _updateSessionChecks();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _updateSessionChecks();
    if (state == AppLifecycleState.resumed) unawaited(_checkSession());
  }

  Future<void> hydrateSession() =>
      _sessionRestoration ??= _restoreSecureSession();

  Future<void> _restoreSecureSession() async {
    final revision = _sessionRevision;
    try {
      final savedToken = await _secureStorage.read(key: _tokenKey) ?? "";
      token.value = savedToken;

      final rawUser = await _secureStorage.read(key: _userDataKey);
      if (rawUser != null && rawUser.isNotEmpty) {
        final decoded = jsonDecode(rawUser);
        if (decoded is Map<String, dynamic>) {
          userProfile.value = decoded;
          joinedEventIds.clear();
          if (decoded['events_joined'] != null) {
            joinedEventIds.addAll(List<String>.from(decoded['events_joined']));
          }
        }
      }
    } catch (_) {
      // This cache is optional. Firebase persists its own browser session.
      token.value = "";
      userProfile.value = {};
      joinedEventIds.clear();
    }

    // Wait for Firebase to restore IndexedDB/local persistence before routing.
    // Reading currentUser before this event can incorrectly report sign-out.
    final user = await _auth.authStateChanges().first;
    if (isClosed || revision != _sessionRevision) return;
    if (user == null) {
      logout(navigate: false);
      return;
    }
    if (!_uidMatches(user.uid)) {
      token.value = '';
      userProfile.value = {};
      joinedEventIds.clear();
    }
    if (userProfile.isEmpty) {
      // Repositories can use the authenticated uid even when the optional
      // profile cache is unavailable; full details are loaded from the API.
      replaceUser({'id': user.uid});
    }
    try {
      final freshToken = await user.getIdToken().timeout(_sessionTimeout);
      if (!_isCurrentSession(user.uid, revision)) return;
      if (freshToken != null && freshToken.isNotEmpty) {
        token.value = freshToken;
        _queueStorageWrite(
          () => _secureStorage.write(key: _tokenKey, value: freshToken),
        );
      }
    } on FirebaseAuthException catch (error) {
      if (_sessionEnded(error) && _isCurrentSession(user.uid, revision)) {
        await signOut(everywhere: false);
        return;
      }
    } catch (_) {
      // Keep Firebase's persisted session through temporary network failures.
    }
    if (_isCurrentSession(user.uid, revision)) {
      isLoggedIn.value = _uidMatches(user.uid);
    }
  }

  /// Checks whether the Firebase uid matches the stored profile.
  bool _uidMatches(String uid) {
    final stored =
        userProfile['firebaseUid']?.toString() ??
        userProfile['id']?.toString() ??
        '';
    // If we have no stored profile yet (e.g., first launch after signup),
    // allow login rather than blocking it.
    if (stored.isEmpty) return true;
    return stored == uid;
  }

  void setUser(Map<String, dynamic> data) {
    if (_auth.currentUser == null || _signingOut != null) return;
    // Merge new data into the existing profile to avoid erasing fields.
    final merged = Map<String, dynamic>.from(userProfile);
    merged.addAll(data);
    userProfile.value = merged;

    // Keep joined-events list in sync.
    if (data['events_joined'] != null) {
      joinedEventIds.addAll(List<String>.from(data['events_joined']));
    }

    _saveProfile(merged);
  }

  /// Completely replaces the profile (use on login/session creation).
  void replaceUser(Map<String, dynamic> data) {
    userProfile.value = Map<String, dynamic>.from(data);
    joinedEventIds.clear();
    if (data['events_joined'] != null) {
      joinedEventIds.addAll(List<String>.from(data['events_joined']));
    }
    _saveProfile(data);
  }

  void _saveProfile(Map<String, dynamic> data) {
    final encoded = jsonEncode(data);
    _queueStorageWrite(
      () => _secureStorage.write(key: _userDataKey, value: encoded),
    );
  }

  // Keep sign-out deletions behind any writes that were already in progress.
  void _queueStorageWrite(Future<void> Function() write) {
    _storageWrites = _storageWrites
        .then((_) => write())
        .catchError((Object _) {});
  }

  bool isEventJoined(String id) => joinedEventIds.contains(id);

  void _initAuthListener() {
    _tokenChanges = _auth.idTokenChanges().listen((User? user) async {
      if (isClosed ||
          _signingOut != null ||
          _deletingAccount ||
          _establishingSession) {
        return;
      }
      if (user == null) {
        if (_auth.currentUser != null) return;
        if (isLoggedIn.value) {
          logout();
        } else {
          token.value = '';
        }
        return;
      }

      final revision = _sessionRevision;
      if (!_isCurrentSession(user.uid, revision)) return;
      if (!_uidMatches(user.uid)) {
        isLoggedIn.value = false;
      }
      try {
        final freshToken = await user.getIdToken();
        if (freshToken == null || !_isCurrentSession(user.uid, revision)) {
          return;
        }
        token.value = freshToken;
        _queueStorageWrite(
          () => _secureStorage.write(key: _tokenKey, value: freshToken),
        );
        isLoggedIn.value = _uidMatches(user.uid);
      } on FirebaseAuthException catch (error) {
        if (_sessionEnded(error) && _isCurrentSession(user.uid, revision)) {
          await signOut(everywhere: false);
        }
      } catch (_) {
        // Keep the cached session during temporary connection failures.
      }
    });
  }

  bool _isCurrentSession(String uid, int revision) =>
      !isClosed &&
      !_establishingSession &&
      _sessionRevision == revision &&
      _auth.currentUser?.uid == uid;

  bool _sessionEnded(FirebaseAuthException error) => const {
    'id-token-revoked',
    'invalid-user-token',
    'user-disabled',
    'user-not-found',
    'user-token-expired',
  }.contains(error.code);

  bool _wasRevoked(Response<dynamic> response) {
    final body = response.body;
    return response.statusCode == 401 &&
        body is Map &&
        body['code'] == 'SESSION_REVOKED';
  }

  void _updateSessionChecks() {
    final state = WidgetsBinding.instance.lifecycleState;
    if (!isLoggedIn.value ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _sessionTimer?.cancel();
      _sessionTimer = null;
      return;
    }
    if (_sessionTimer != null) return;
    _sessionTimer = Timer.periodic(
      _sessionCheckInterval,
      (_) => _checkSession(),
    );
    unawaited(_checkSession());
  }

  Future<void> _checkSession() async {
    if (!isLoggedIn.value ||
        _checkingSession ||
        _signingOut != null ||
        _deletingAccount) {
      return;
    }
    final user = _auth.currentUser;
    if (user == null || signedInUserId != user.uid) return;
    final revision = _sessionRevision;
    _checkingSession = true;
    try {
      final idToken = await user.getIdToken().timeout(_sessionTimeout);
      if (idToken == null || !_isCurrentSession(user.uid, revision)) return;
      final response = await _sessionApi.get(
        '$_authUrl/session',
        headers: {'Authorization': 'Bearer $idToken'},
      );
      if (_wasRevoked(response) && _isCurrentSession(user.uid, revision)) {
        await signOut(everywhere: false);
      }
    } on FirebaseAuthException catch (error) {
      if (_sessionEnded(error) && _isCurrentSession(user.uid, revision)) {
        await signOut(everywhere: false);
      }
    } catch (_) {
      // An unreachable server is not proof that a session ended.
    } finally {
      _checkingSession = false;
    }
  }

  Future<bool> _revokeSessions(User user, int revision) async {
    try {
      final idToken = await user.getIdToken().timeout(_sessionTimeout);
      if (idToken == null || !_isCurrentSession(user.uid, revision)) {
        return false;
      }
      final response = await _sessionApi.post(
        '$_authUrl/logout',
        null,
        headers: {'Authorization': 'Bearer $idToken'},
      );
      return response.statusCode == 204 || _wasRevoked(response);
    } catch (_) {
      return false;
    }
  }

  Future<void> signOut({bool everywhere = false}) => _signingOut ??= _signOut(
    everywhere,
  ).whenComplete(() => _signingOut = null);

  Future<void> _signOut(bool everywhere) async {
    final user = _auth.currentUser;
    final revision = ++_sessionRevision;
    final syncRequested = everywhere && user != null;
    final notifications = Get.isRegistered<NotificationService>()
        ? Get.find<NotificationService>()
        : null;
    final synced = !syncRequested || await _revokeSessions(user, revision);
    await notifications?.prepareForSignOut();
    final currentUid = _auth.currentUser?.uid;
    if (isClosed ||
        _sessionRevision != revision ||
        (currentUid != null && currentUid != user?.uid)) {
      return;
    }
    try {
      await _auth.signOut();
    } catch (_) {
      notifications?.signOutFailed();
      if (Get.key.currentState != null) {
        showAppFeedback('Sign out', 'Couldn’t sign out. Try again.');
      }
      return;
    }
    logout();
    if (!synced && Get.key.currentState != null) {
      showAppFeedback(
        'Signed out on this device',
        'Other devices may still be signed in.',
      );
    }
  }

  String? get accountEmail => _auth.currentUser?.email;

  Future<bool> deleteAccount(String email, String password) async {
    if (_deletingAccount || _signingOut != null) {
      throw const AccountDeletionException(
        'An account action is already in progress.',
      );
    }
    _deletingAccount = true;
    final initial = _auth.currentUser;
    User? user;
    try {
      if (initial == null) {
        user = (await _auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        )).user;
      } else if (initial.email?.toLowerCase() == email.toLowerCase()) {
        final credential = EmailAuthProvider.credential(
          email: email,
          password: password,
        );
        user = (await initial.reauthenticateWithCredential(credential)).user;
      }
      final idToken = await user?.getIdToken(true);
      if (user == null ||
          idToken == null ||
          user.uid != _auth.currentUser?.uid) {
        throw const AccountDeletionException(
          'Sign in to the account you want to delete.',
        );
      }
      final response = await GetConnect(timeout: const Duration(seconds: 30))
          .delete(
            '$_authUrl/account',
            headers: {'Authorization': 'Bearer $idToken'},
          );
      if (response.statusCode != 202) {
        throw AccountDeletionException(
          response.statusCode == 401 || response.statusCode == 403
              ? 'Verify your account again and try deleting it.'
              : 'Couldn’t start account deletion. Try again.',
        );
      }

      // Invalidate cached identity before removing account data from this device.
      final accountEmail = user.email ?? email;
      logout(navigate: false);
      try {
        await _auth.signOut();
      } catch (_) {
        // The backend already accepted deletion and will revoke the account.
      }
      final uid = user.uid;
      final local = GetStorage();
      try {
        await Future.wait([
          _storageWrites,
          local.remove('savedTeachings.$accountEmail'),
          local.remove('testimonyDraft.$uid'),
          local.remove('testimonyDraft.$accountEmail'),
          local.remove('pending_subscription_tx_ref'),
          local.remove('pending_subscription_plan_id'),
          if (Get.isRegistered<NotificationService>())
            Get.find<NotificationService>().forgetAccountInbox(uid),
          if (Get.isRegistered<OfflineTeachingsService>())
            Get.find<OfflineTeachingsService>().forgetAccount(uid),
          if (Get.isRegistered<OfflineBooksService>())
            Get.find<OfflineBooksService>().forgetAccount(uid),
        ]);
        return true;
      } catch (_) {
        return false;
      }
    } finally {
      if (initial == null &&
          user != null &&
          _auth.currentUser?.uid == user.uid) {
        try {
          await _auth.signOut();
        } catch (_) {}
      }
      _deletingAccount = false;
    }
  }

  void logout({bool navigate = true}) {
    _sessionRevision++;
    postSignInRoute = null;
    token.value = "";
    isLoggedIn.value = false;
    userProfile.value = {};
    joinedEventIds.clear();

    _queueStorageWrite(() async {
      await Future.wait([
        _secureStorage.delete(key: _tokenKey),
        _secureStorage.delete(key: _userDataKey),
      ]);
    });

    // Navigate to sign-in only when the widget tree is ready.
    final canNavigate = Get.key.currentState != null;
    if (navigate && canNavigate && Get.currentRoute != Routes.SIGN_IN) {
      Get.offAllNamed(Routes.SIGN_IN);
    }
  }

  String get authToken => token.value;

  String? get signedInUserId {
    if (!isLoggedIn.value) return null;
    final user = _auth.currentUser;
    return user != null && _uidMatches(user.uid) ? user.uid : null;
  }

  Future<String> tokenForUser(String uid, {bool forceRefresh = false}) async {
    final user = _auth.currentUser;
    if (user == null || signedInUserId != uid) {
      throw StateError('Sign in to access your downloads');
    }
    final idToken = await user.getIdToken(forceRefresh);
    if (signedInUserId != uid || idToken == null || idToken.isEmpty) {
      throw StateError('Sign in to access your downloads');
    }
    return idToken;
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _sessionTimer?.cancel();
    _loginChanges?.dispose();
    unawaited(_tokenChanges?.cancel());
    super.onClose();
  }
}

class AccountDeletionException implements Exception {
  const AccountDeletionException(this.message);

  final String message;
}
