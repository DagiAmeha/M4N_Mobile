import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart'
    show AudioSession, AudioSessionConfiguration;
import 'package:audioplayers/audioplayers.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../widgets/app_feedback.dart';
import '../models/sermon_model.dart';
import 'auth_service.dart';
import 'entitlement_service.dart';
import 'offline_teaching_api.dart';
import 'offline_teachings_service.dart';
import 'sermons_repository.dart';

typedef TeachingPlaybackItem = ({SermonModel teaching, bool fromDownloads});

/// Owns the audio source across routes. All native player commands run in order.
class TeachingPlaybackService extends GetxService with WidgetsBindingObserver {
  TeachingPlaybackService(this._auth);

  final AuthService _auth;
  final current = Rxn<TeachingPlaybackItem>();
  final playing = false.obs;
  final preparing = false.obs;
  final position = Duration.zero.obs;
  final duration = Duration.zero.obs;
  final speed = 1.0.obs;

  final downloads = Get.isRegistered<OfflineTeachingsService>()
      ? Get.find<OfflineTeachingsService>()
      : null;
  final _entitlement = Get.isRegistered<EntitlementService>()
      ? Get.find<EntitlementService>()
      : null;
  final _workers = <Worker>[];
  final _subscriptions = <StreamSubscription<dynamic>>[];
  late final _media = _TeachingMediaHandler(this);
  AudioSession? _session;
  AudioPlayer? _player;
  OfflineTeachingPlayback? _offline;
  Timer? _leaseTimer;
  Future<void> _playerOperations = Future.value();
  String? _owner;
  int _request = 0;
  int? _sourceRequest;
  bool _sourceReady = false;
  bool _requiresMembership = false;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _workers.add(ever(_auth.isLoggedIn, (_) => _checkAccess()));
    _workers.add(ever(_auth.userProfile, (_) => _checkAccess()));
    final library = downloads;
    if (library != null) {
      _workers.add(library.watchDownloads(_checkAccess));
    }
    final membership = _entitlement;
    if (membership != null) {
      _workers.add(ever(membership.value, (_) => _checkAccess()));
    }
  }

  Future<void> initializeSystemControls() async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.speech());
    _session = session;
    _subscriptions.add(
      session.interruptionEventStream.listen((event) {
        if (event.begin) unawaited(pause());
      }),
    );
    _subscriptions.add(
      session.becomingNoisyEventStream.listen((_) {
        unawaited(pause());
      }),
    );
    await AudioService.init(
      builder: () => _media,
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'church_app.teaching_playback',
        androidNotificationChannelName: 'Teaching playback',
        androidNotificationIcon: 'drawable/ic_teaching_playback',
        androidStopForegroundOnPause: false,
        artDownscaleWidth: 256,
        artDownscaleHeight: 256,
      ),
    );
  }

  void selectTeaching(String id) {
    final active = current.value;
    if (active != null && active.teaching.id != id) unawaited(stop());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkAccess();
  }

  bool _canUse(OfflineTeachingPlayback offline) =>
      downloads?.entry(offline.entry.teaching.id)?.payloadId ==
          offline.entry.payloadId &&
      offline.entry.license.permitsPlaybackAt(DateTime.now().toUtc());

  bool get _hasAccess {
    final offline = _offline;
    if (offline != null) return _canUse(offline);
    return !_requiresMembership || _entitlement?.active == true;
  }

  void _checkAccess() {
    if (current.value != null &&
        (_auth.signedInUserId != _owner ||
            (_sourceRequest == _request && !_hasAccess))) {
      unawaited(stop());
    }
  }

  bool _isCurrent(int request) =>
      !isClosed && request == _request && _auth.signedInUserId == _owner;

  Future<void> _playerAction(Future<void> Function() action) {
    final next = _playerOperations.then((_) => action());
    _playerOperations = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  AudioPlayer _createPlayer() {
    final audio = AudioPlayer();
    _subscriptions.add(
      audio.eventStream.listen(
        (event) {
          if (_sourceRequest != _request || current.value == null) return;
          switch (event.eventType) {
            case AudioEventType.duration:
              duration.value = event.duration ?? Duration.zero;
              final item = _media.mediaItem.value;
              if (item != null) {
                _media.mediaItem.add(item.copyWith(duration: duration.value));
              }
              _publishPlaybackState();
            case AudioEventType.position:
              position.value = event.position ?? Duration.zero;
              final drift =
                  (_media.playbackState.value.position - position.value).abs();
              if (drift >= const Duration(seconds: 1)) _publishPlaybackState();
            case AudioEventType.complete:
              if (_sourceReady) unawaited(stop());
            default:
              break;
          }
        },
        onError: (Object _) {
          if (_sourceRequest == _request && _sourceReady && !preparing.value) {
            unawaited(_fail('accessCheckFailed'));
          }
        },
      ),
    );
    return audio;
  }

  Future<void> toggle() => playing.value ? pause() : resume();

  Future<void> playTeaching(
    SermonModel teaching, {
    required bool fromDownloads,
    required VoidCallback onMembershipRequired,
  }) async {
    if (current.value?.teaching.id == teaching.id) {
      if (!preparing.value) await toggle();
      return;
    }

    final released = stop();
    final request = _request;
    _owner = _auth.signedInUserId;
    preparing(true);
    current.value = (teaching: teaching, fromDownloads: fromDownloads);
    OfflineTeachingPlayback? local;
    var ownsLocalFile = false;
    try {
      await released;
      if (!_isCurrent(request)) return;
      local = await downloads?.preparePlayback(teaching.id);
      if (!_isCurrent(request)) return;

      final Source source;
      var needsMembership = false;
      if (local != null) {
        source = DeviceFileSource(local.file.path);
      } else {
        if (fromDownloads) {
          throw const TeachingDownloadException('offlineAudioUnavailable');
        }
        final fresh = await Get.find<SermonsRepository>().getSermonById(
          teaching.id,
        );
        if (!_isCurrent(request)) return;
        needsMembership = fresh.isPremium && !fresh.isFreePreview;
        final url = fresh.audioUrl;
        if (url == null || url.isEmpty) {
          if (needsMembership &&
              fresh.audioAvailable != false &&
              _entitlement?.active != true) {
            unawaited(stop());
            onMembershipRequired();
            return;
          }
          throw const TeachingDownloadException('offlineAudioUnavailable');
        }
        source = UrlSource(url);
      }

      await _playerAction(() async {
        if (!_isCurrent(request)) return;
        _sourceRequest = request;
        _offline = local;
        ownsLocalFile = local != null;
        // The detail endpoint supplies a fresh audio grant. Watch for expiry
        // when the app also has an active entitlement for this account.
        _requiresMembership = needsMembership && _entitlement?.active == true;
        if (!_hasAccess) {
          throw const TeachingDownloadException('offlineConnectionRequired');
        }

        final audio = _player ??= _createPlayer();
        if (_session != null &&
            defaultTargetPlatform == TargetPlatform.android) {
          await audio.setAudioContext(
            const AudioContext(
              android: AudioContextAndroid(
                contentType: AndroidContentType.speech,
                audioFocus: AndroidAudioFocus.none,
                stayAwake: true,
              ),
            ),
          );
        }
        if (!_isCurrent(request)) return;
        await audio.setSource(source);
        if (!_isCurrent(request)) return;
        _sourceReady = true;

        final art = Uri.tryParse(teaching.imageUrl);
        _media.mediaItem.add(
          MediaItem(
            id: teaching.id,
            title: teaching.title,
            artist: teaching.pastorName,
            album: teaching.series.isEmpty ? 'Teachings' : teaching.series,
            duration: duration.value > Duration.zero ? duration.value : null,
            artUri: local == null && art?.scheme == 'https' ? art : null,
          ),
        );
        final expiry = local?.entry.license.expiresAt;
        if (expiry != null) {
          _leaseTimer = Timer(expiry.difference(DateTime.now()), () {
            unawaited(stop());
          });
        }
        if (audio.playbackRate != speed.value) {
          await audio.setPlaybackRate(speed.value);
        }
        await _resume(request);
      });
    } on TeachingDownloadException catch (error) {
      if (_isCurrent(request)) await _fail(error.messageKey);
    } on DioException catch (error) {
      if (_isCurrent(request)) {
        if (CancelToken.isCancel(error)) {
          await stop();
        } else {
          await _fail('offlineConnectionRequired');
        }
      }
    } catch (_) {
      if (_isCurrent(request)) {
        await _fail(local != null ? 'offlineFileDamaged' : 'accessCheckFailed');
      }
    } finally {
      if (local != null && !ownsLocalFile) {
        await downloads!.discardPlayback(local.file);
      }
      if (_isCurrent(request)) {
        preparing(false);
        _publishPlaybackState();
      }
    }
  }

  Future<void> resume() async {
    if (current.value == null || preparing.value || playing.value) return;
    final request = _request;
    try {
      await _playerAction(() => _resume(request));
    } on TeachingDownloadException catch (error) {
      if (_isCurrent(request)) await _fail(error.messageKey);
    } catch (_) {
      if (_isCurrent(request)) await _fail('accessCheckFailed');
    }
  }

  Future<void> _resume(int request) async {
    if (!_isCurrent(request) || !_sourceReady || playing.value) return;
    if (!_hasAccess) {
      throw const TeachingDownloadException('offlineConnectionRequired');
    }
    if (await _session?.setActive(true) == false) {
      throw const TeachingDownloadException('accessCheckFailed');
    }
    if (!_isCurrent(request)) return;
    if (!_hasAccess) {
      throw const TeachingDownloadException('offlineConnectionRequired');
    }
    await _player!.resume();
    if (_isCurrent(request)) {
      playing(true);
      _publishPlaybackState();
    }
  }

  Future<void> pause() async {
    if (current.value == null) return;
    if (preparing.value) {
      await stop();
      return;
    }
    final request = _request;
    try {
      await _playerAction(() async {
        if (!_isCurrent(request) || !playing.value) return;
        await _player!.pause();
        if (_isCurrent(request)) {
          playing(false);
          _publishPlaybackState();
        }
        await _deactivateSession();
      });
    } catch (_) {
      if (_isCurrent(request)) await _fail('accessCheckFailed');
    }
  }

  Future<void> stop() {
    _request++;
    _leaseTimer?.cancel();
    final hadItem = current.value != null;
    current.value = null;
    playing(false);
    preparing(false);
    position.value = Duration.zero;
    duration.value = Duration.zero;
    if (hadItem) {
      _publishPlaybackState();
      _media.mediaItem.add(null);
    }
    return _playerAction(() async {
      final offline = _offline;
      _offline = null;
      _sourceReady = false;
      _requiresMembership = false;
      try {
        await _player?.release();
      } catch (_) {
        // Completion or process shutdown may already have released the player.
      } finally {
        await _deactivateSession();
        if (offline != null) await downloads!.discardPlayback(offline.file);
      }
    });
  }

  Future<void> _deactivateSession() async {
    try {
      await _session?.setActive(false);
    } catch (_) {
      // The OS may already have interrupted the session.
    }
  }

  Future<void> seek(Duration target) async {
    final request = _request;
    try {
      await _playerAction(() async {
        final end = duration.value;
        if (!_isCurrent(request) || !_sourceReady || end <= Duration.zero) {
          return;
        }
        final next = target < Duration.zero
            ? Duration.zero
            : target > end
            ? end
            : target;
        await _player!.seek(next);
        if (_isCurrent(request)) {
          position.value = next;
          _publishPlaybackState();
        }
      });
    } catch (_) {
      if (_isCurrent(request)) await _fail('accessCheckFailed');
    }
  }

  Future<void> changeSpeed() async {
    final next = switch (speed.value) {
      1.0 => 1.5,
      1.5 => 2.0,
      _ => 1.0,
    };
    speed.value = next;
    final request = _request;
    try {
      await _playerAction(() async {
        if (!_isCurrent(request) || !_sourceReady) return;
        await _player!.setPlaybackRate(speed.value);
        _publishPlaybackState();
      });
    } catch (_) {
      if (_isCurrent(request)) await _fail('accessCheckFailed');
    }
  }

  Future<void> _fail(String messageKey) async {
    final stopping = stop();
    if (Get.context?.mounted == true) {
      showAppFeedback('playbackError'.tr, messageKey.tr);
    }
    await stopping;
  }

  void _publishPlaybackState() {
    if (_media.mediaItem.value == null && current.value != null) return;
    final active = current.value != null;
    final isPlaying = playing.value;
    _media.playbackState.add(
      PlaybackState(
        processingState: active
            ? AudioProcessingState.ready
            : AudioProcessingState.idle,
        playing: active && isPlaying,
        controls: active
            ? [
                isPlaying ? MediaControl.pause : MediaControl.play,
                MediaControl.stop,
              ]
            : const [],
        androidCompactActionIndices: active ? const [0, 1] : null,
        systemActions: active && duration.value > Duration.zero
            ? const {MediaAction.seek}
            : const {},
        updatePosition: position.value,
        speed: speed.value,
      ),
    );
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final worker in _workers) {
      worker.dispose();
    }
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    unawaited(stop().then((_) => _player?.dispose()).catchError((Object _) {}));
    super.onClose();
  }
}

class _TeachingMediaHandler extends BaseAudioHandler {
  _TeachingMediaHandler(this.playback);

  final TeachingPlaybackService playback;

  @override
  Future<void> play() => playback.resume();

  @override
  Future<void> pause() => playback.pause();

  @override
  Future<void> stop() => playback.stop();

  @override
  Future<void> seek(Duration position) => playback.seek(position);

  @override
  Future<void> onTaskRemoved() => playback.stop();

  @override
  Future<void> onNotificationDeleted() => playback.stop();
}

TeachingPlaybackService useTeachingPlayback() =>
    Get.isRegistered<TeachingPlaybackService>()
    ? Get.find<TeachingPlaybackService>()
    : Get.put(
        TeachingPlaybackService(Get.find<AuthService>()),
        permanent: true,
      );
