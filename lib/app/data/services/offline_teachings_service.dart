import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../models/offline_teaching.dart';
import '../models/sermon_model.dart';
import 'auth_service.dart';
import 'offline_teaching_api.dart';
import 'offline_teaching_store.dart';

typedef _Session = ({String uid, int revision});
typedef OfflineTeachingPlayback = ({File file, DownloadedTeaching entry});

class TeachingDownloadTask {
  TeachingDownloadTask(this.teaching, {this.removing = false});

  final SermonModel teaching;
  final bool removing;
  final progress = RxnDouble();
  final _cancel = CancelToken();

  void cancel() => _cancel.cancel();
}

class OfflineTeachingsService extends GetxService {
  OfflineTeachingsService(
    this._auth, {
    OfflineTeachingStore? store,
    OfflineTeachingApi? api,
  }) : _store = store ?? OfflineTeachingStore(),
       _api = api ?? OfflineTeachingApi(_auth);

  static bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  final AuthService _auth;
  final OfflineTeachingStore _store;
  final OfflineTeachingApi _api;
  final _owner = RxnString();
  String? get owner => _owner.value;
  Future<void> forgetAccount(String uid) => _store.forgetAccount(uid);
  final _entries = <String, DownloadedTeaching>{}.obs;
  final _tasks = <String, TeachingDownloadTask>{}.obs;
  final _accountWorkers = <Worker>[];
  final loading = false.obs;
  final loadFailed = false.obs;
  Future<void> _ready = Future.value();
  int _revision = 0;

  DownloadedTeaching? entry(String id) => _entries[id];
  TeachingDownloadTask? task(String id) => _tasks[id];
  List<DownloadedTeaching> get entries =>
      _entries.values.toList()..sort((a, b) => b.savedAt.compareTo(a.savedAt));
  List<TeachingDownloadTask> get tasks => _tasks.values.toList();

  Worker watchOwner(void Function(String?) callback) => ever(_owner, callback);
  Worker watchDownloads(void Function() callback) =>
      ever(_entries, (_) => callback());

  @override
  void onInit() {
    super.onInit();
    _accountWorkers.add(ever(_auth.isLoggedIn, (_) => _syncAccount()));
    _accountWorkers.add(ever(_auth.userProfile, (_) => _syncAccount()));
    // Also clean up interrupted playback after a launch while signed out.
    unawaited(_store.initialize().then<void>((_) {}, onError: (Object _) {}));
    _syncAccount();
  }

  void _syncAccount() {
    final uid = _auth.signedInUserId;
    if (uid == owner) return;
    _revision++;
    for (final transfer in _tasks.values) {
      transfer.cancel();
    }
    _tasks.clear();
    _entries.clear();
    _owner.value = uid;
    loadFailed(false);
    loading(uid != null);
    _ready = uid == null
        ? Future.value()
        : _restore((uid: uid, revision: _revision));
  }

  bool _isCurrent(_Session session) =>
      !isClosed &&
      _revision == session.revision &&
      _auth.signedInUserId == session.uid;

  void _check(_Session session, [CancelToken? cancel]) {
    final cancellation = cancel?.cancelError;
    if (cancellation != null) throw cancellation;
    if (!_isCurrent(session)) {
      throw const TeachingDownloadException('signInToContinue');
    }
  }

  _Session _session() {
    _syncAccount();
    final uid = owner;
    if (uid == null) throw const TeachingDownloadException('signInToContinue');
    return (uid: uid, revision: _revision);
  }

  Future<void> _restore(_Session session) async {
    try {
      final saved = await _store.load(session.uid);
      if (_isCurrent(session)) {
        _entries.assignAll({for (final item in saved) item.teaching.id: item});
      }
    } catch (_) {
      if (_isCurrent(session)) loadFailed(true);
    } finally {
      if (_isCurrent(session)) loading(false);
    }
  }

  void retryLoad() {
    final session = _session();
    if (loading.value) return;
    loadFailed(false);
    loading(true);
    _ready = _restore(session);
  }

  Future<bool> download(SermonModel teaching) async {
    final session = _session();
    final id = teaching.id;
    if (task(id) != null) return false;
    final transfer = TeachingDownloadTask(teaching);
    final cancel = transfer._cancel;
    void checkAccess() => _check(session, cancel);
    _tasks[id] = transfer;
    try {
      await _ready;
      checkAccess();
      final grant = await _api.getGrant(id, session.uid, cancel);
      checkAccess();
      final previous = entry(id);
      final DownloadedTeaching saved;
      if (previous != null &&
          previous.license.contentVersion == grant.license.contentVersion) {
        saved = previous.withLicense(grant.license);
        await _store.updateLicense(session.uid, saved, checkAccess);
      } else {
        final audio = await _api.getAudio(grant, session.uid, cancel);
        checkAccess();
        saved = await _store.save(
          uid: session.uid,
          license: grant.license,
          extension: audio.extension,
          audio: audio.bytes,
          expectedBytes: audio.length,
          thumbnail: _api.thumbnail(grant.license.teaching.imageUrl, cancel),
          checkAccess: checkAccess,
          previous: previous,
          onProgress: (value) => transfer.progress.value = value,
        );
      }
      if (!_isCurrent(session)) return false;
      _entries[id] = saved;
      return true;
    } on DioException catch (error) {
      if (!CancelToken.isCancel(error)) rethrow;
      return false;
    } finally {
      if (identical(task(id), transfer)) _tasks.remove(id);
    }
  }

  Future<OfflineTeachingPlayback?> preparePlayback(String id) async {
    _syncAccount();
    if (owner == null) return null;
    final session = _session();
    await _ready;
    _check(session);
    var saved = entry(id);
    if (saved == null) return null;
    if (task(id) != null) {
      throw const TeachingDownloadException('offlineInProgress');
    }
    if (!saved.license.permitsPlaybackAt(DateTime.now().toUtc())) {
      saved = await _renew(session, saved);
    }
    final active = saved;
    void checkAccess() {
      _check(session);
      if (!identical(entry(id), active) ||
          !active.license.permitsPlaybackAt(DateTime.now().toUtc())) {
        throw const TeachingDownloadException('offlineConnectionRequired');
      }
    }

    final file = await _store.preparePlayback(session.uid, active, checkAccess);
    try {
      checkAccess();
      return (file: file, entry: active);
    } catch (_) {
      await _store.discardPlayback(file);
      rethrow;
    }
  }

  Future<DownloadedTeaching> _renew(
    _Session session,
    DownloadedTeaching previous,
  ) async {
    final id = previous.teaching.id;
    final task = TeachingDownloadTask(previous.teaching);
    _tasks[id] = task;
    final cancel = task._cancel;
    void checkAccess() => _check(session, cancel);
    try {
      final grant = await _api.getGrant(id, session.uid, cancel);
      checkAccess();
      if (previous.license.contentVersion != grant.license.contentVersion) {
        throw const TeachingDownloadException('offlineTeachingUpdated');
      }
      final renewed = previous.withLicense(grant.license);
      await _store.updateLicense(session.uid, renewed, checkAccess);
      checkAccess();
      _entries[id] = renewed;
      return renewed;
    } finally {
      if (identical(this.task(id), task)) _tasks.remove(id);
    }
  }

  Future<void> remove(String id) async {
    final session = _session();
    final saved = entry(id);
    if (saved == null || task(id) != null) return;
    // Lock this row during removal so it cannot be replaced mid-delete.
    final transfer = TeachingDownloadTask(saved.teaching, removing: true);
    _tasks[id] = transfer;
    try {
      await _store.remove(session.uid, saved);
      if (_isCurrent(session)) _entries.remove(id);
    } finally {
      if (identical(task(id), transfer)) _tasks.remove(id);
    }
  }

  Future<void> discardPlayback(File file) => _store.discardPlayback(file);

  @override
  void onClose() {
    for (final watcher in _accountWorkers) {
      watcher.dispose();
    }
    for (final transfer in _tasks.values) {
      transfer.cancel();
    }
    super.onClose();
  }
}
