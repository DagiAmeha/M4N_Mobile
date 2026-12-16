import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/theme/sanctuary.dart';
import '../../../core/theme/typography.dart';
import '../../../core/theme/sanctuary_icons.dart';
import '../../../widgets/detail_routes.dart';
import '../../../widgets/image_story_card.dart';
import '../../../widgets/sanctuary_components.dart';
import '../../sermon/controllers/sermons_controller.dart';
import '../../sermon/views/downloads_view.dart';
import '../controllers/sermon_details_controller.dart';
import '../../../data/services/entitlement_service.dart';
import '../../subscriptions/views/plans_sheet.dart';

class SermonDetailsView extends StatelessWidget {
  const SermonDetailsView({super.key, this.detail});
  final SermonDetailsController? detail;
  @override
  Widget build(BuildContext context) {
    final c = detail ?? Get.find<SermonDetailsController>();
    final s = c.sermon;
    final t = Sanctuary.of(context);
    if (s == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Teaching')),
        body: Center(child: Text('offlineAudioUnavailable'.tr)),
      );
    }
    final list = Get.isRegistered<SermonsController>()
        ? Get.find<SermonsController>()
        : null;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: "Back",
          icon: const Icon(QuietIcons.caretLeft),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: const Text('Teaching'),
      ),
      body: Column(
        children: [
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * .42,
              ),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (c.downloads == null)
                      cover(s.imageUrl, radius: 0)
                    else
                      Obx(() {
                        final thumbnail = c.saved?.thumbnail;
                        if (thumbnail == null) {
                          return cover(s.imageUrl, radius: 0);
                        }
                        return Image.memory(
                          thumbnail,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              cover(s.imageUrl, radius: 0),
                        );
                      }),
                    Center(
                      child: Obx(() {
                        final playing = c.isPlaying;
                        final preparing = c.isPreparing;
                        return IconButton.filled(
                          tooltip:
                              (playing ? 'teachingPause' : 'teachingPlay').tr,
                          onPressed: preparing
                              ? null
                              : () => c.togglePlay(context),
                          icon: preparing
                              ? const SizedBox.square(
                                  dimension: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Icon(
                                  playing
                                      ? QuietIcons.pauseFill
                                      : QuietIcons.playFill,
                                ),
                        );
                      }),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 80),
              children: [
                Row(
                  children: [
                    Expanded(child: Text(s.title, style: t.heading(s.title))),
                    const SizedBox(width: 8),
                    FavoriteButton(s),
                  ],
                ),
                Text(
                  '${s.pastorName} · ${s.formattedDate}',
                  style: t.caption(s.pastorName),
                ),
                if (s.description.isNotEmpty)
                  AppParagraph(s.description, style: t.body(s.description)),
                Obx(() {
                  final member = useEntitlement().active;
                  final saved = c.saved;
                  final task = c.downloadTask;
                  final end = c.duration.inMilliseconds / 1000;
                  return saved == null &&
                          !c.fromDownloads &&
                          s.isPremium &&
                          !s.isFreePreview &&
                          !member
                      ? FilledButton(
                          onPressed: () =>
                              showPlansSheet(context, source: 'teaching'),
                          child: Text('unlockAll'.tr),
                        )
                      : Column(
                          children: [
                            Slider(
                              value: (c.position.inMilliseconds / 1000)
                                  .clamp(0, end)
                                  .toDouble(),
                              max: end,
                              onChanged: end > 0 ? c.seek : null,
                            ),
                            Text(
                              '${c.formatDuration(c.position)} / ${c.formatDuration(c.duration)}',
                            ),
                            Wrap(
                              alignment: WrapAlignment.center,
                              children: [
                                TextButton(
                                  onPressed: c.playback.changeSpeed,
                                  child: Text(
                                    'Speed ${c.playback.speed.value}×',
                                  ),
                                ),
                                if (c.isCurrent)
                                  TextButton(
                                    onPressed: c.stop,
                                    child: Text('teachingStopPlayback'.tr),
                                  ),
                                if (c.downloads != null &&
                                    (saved != null ||
                                        !c.fromDownloads &&
                                            !s.comingSoon &&
                                            s.audioAvailable != false))
                                  if (task != null)
                                    OutlinedButton.icon(
                                      onPressed: task.removing
                                          ? null
                                          : task.cancel,
                                      icon: const Icon(QuietIcons.x),
                                      label: Text(
                                        (task.removing
                                                ? 'offlineRemoving'
                                                : 'offlineCancel')
                                            .tr,
                                      ),
                                    )
                                  else if (saved != null &&
                                      saved.license.permitsPlaybackAt(
                                        DateTime.now().toUtc(),
                                      ))
                                    if (c.fromDownloads)
                                      Chip(
                                        avatar: const Icon(
                                          QuietIcons.check,
                                          size: 16,
                                        ),
                                        label: Text('offlineSaved'.tr),
                                      )
                                    else
                                      OutlinedButton.icon(
                                        onPressed: () =>
                                            DownloadsView.open(context),
                                        icon: const Icon(QuietIcons.check),
                                        label: Text('offlineSaved'.tr),
                                      )
                                  else
                                    OutlinedButton.icon(
                                      onPressed: c.downloadAudio,
                                      icon: const Icon(
                                        QuietIcons.downloadSimple,
                                      ),
                                      label: Text(
                                        (saved == null
                                                ? 'offlineDownload'
                                                : 'offlineRenew')
                                            .tr,
                                      ),
                                    ),
                              ],
                            ),
                            if (task != null)
                              Obx(
                                () => LinearProgressIndicator(
                                  value: task.progress.value,
                                ),
                              ),
                          ],
                        );
                }),
                if (list != null && s.seriesId.isNotEmpty)
                  Obx(() {
                    useEntitlement().value.value;
                    final related = list.sermons
                        .where((a) => a.seriesId == s.seriesId && a.id != s.id)
                        .toList();
                    if (related.isEmpty) return const SizedBox.shrink();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 20),
                        const SectionHeader('More from this series'),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 300,
                          child: ListView.separated(
                            primary: false,
                            scrollDirection: Axis.horizontal,
                            itemCount: related.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 12),
                            itemBuilder: (context, index) {
                              final teaching = related[index];
                              return TeachingStoryCard(
                                teaching: teaching,
                                onTap: () =>
                                    openTeaching(context, list, teaching),
                              );
                            },
                          ),
                        ),
                      ],
                    );
                  }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
