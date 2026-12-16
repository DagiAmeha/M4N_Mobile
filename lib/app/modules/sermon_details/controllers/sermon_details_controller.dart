import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../../data/models/offline_teaching.dart';
import '../../../data/models/sermon_model.dart';
import '../../../data/services/entitlement_service.dart';
import '../../../data/services/offline_teaching_api.dart';
import '../../../data/services/offline_teachings_service.dart';
import '../../../data/services/teaching_playback_service.dart';
import '../../../widgets/app_feedback.dart';
import '../../subscriptions/views/plans_sheet.dart';

class SermonDetailsController extends GetxController {
  SermonDetailsController({
    this.initial,
    this.fromDownloads = false,
    this.stopOnClose = false,
  });

  final SermonModel? initial;
  final bool fromDownloads;
  final bool stopOnClose;
  SermonModel? sermon;
  late final playback = useTeachingPlayback();

  OfflineTeachingsService? get downloads => playback.downloads;
  DownloadedTeaching? get saved => downloads?.entry(sermon?.id ?? '');
  TeachingDownloadTask? get downloadTask => downloads?.task(sermon?.id ?? '');
  bool get isCurrent =>
      playback.current.value?.teaching.id == sermon?.id && sermon != null;
  bool get isPlaying => isCurrent && playback.playing.value;
  bool get isPreparing => isCurrent && playback.preparing.value;
  Duration get position => isCurrent ? playback.position.value : Duration.zero;
  Duration get duration => isCurrent ? playback.duration.value : Duration.zero;

  @override
  void onInit() {
    super.onInit();
    final item = initial ?? Get.arguments;
    if (item is! SermonModel) return;
    sermon = item;
    if (item.isPremium &&
        !fromDownloads &&
        Get.isRegistered<EntitlementService>()) {
      unawaited(useEntitlement().refresh());
    }
  }

  Future<void> togglePlay(BuildContext context) async {
    final item = sermon;
    if (item == null) return;
    await playback.playTeaching(
      item,
      fromDownloads: fromDownloads,
      onMembershipRequired: () {
        if (context.mounted &&
            (ModalRoute.isCurrentOf(context) ?? true) &&
            TickerMode.valuesOf(context).enabled) {
          unawaited(showPlansSheet(context, source: 'teaching_player'));
        }
      },
    );
  }

  Future<void> stop() async {
    if (isCurrent) await playback.stop();
  }

  Future<void> seek(double seconds) async {
    if (isCurrent) {
      await playback.seek(Duration(milliseconds: (seconds * 1000).round()));
    }
  }

  Future<void> downloadAudio() async {
    final library = downloads;
    final item = sermon;
    if (library == null || item == null || downloadTask != null) return;
    final owner = library.owner;
    try {
      if (await library.download(item) && !isClosed && library.owner == owner) {
        showAppFeedback('offlineSaved'.tr, 'offlineSavedMessage'.tr);
      }
    } on TeachingDownloadException catch (error) {
      if (!isClosed && library.owner == owner) {
        showAppFeedback('downloadFailed'.tr, error.messageKey.tr);
      }
    } catch (_) {
      if (!isClosed && library.owner == owner) {
        showAppFeedback('downloadFailed'.tr, 'offlineDownloadRetry'.tr);
      }
    }
  }

  String formatDuration(Duration duration) {
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  void onClose() {
    if (stopOnClose && sermon != null) unawaited(stop());
    super.onClose();
  }
}
