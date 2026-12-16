import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/theme/sanctuary.dart';
import '../core/theme/sanctuary_icons.dart';
import '../data/services/teaching_playback_service.dart';
import 'sanctuary_components.dart';

class TeachingMiniPlayer extends StatelessWidget {
  const TeachingMiniPlayer({
    super.key,
    required this.playback,
    required this.visibleTeachingId,
    required this.onOpen,
  });

  final TeachingPlaybackService playback;
  final String? visibleTeachingId;
  final ValueChanged<TeachingPlaybackItem> onOpen;

  @override
  Widget build(BuildContext context) => Obx(() {
    final active = playback.current.value;
    if (active == null || active.teaching.id == visibleTeachingId) {
      return const SizedBox.shrink();
    }
    final t = Sanctuary.of(context);
    final teaching = active.teaching;
    final playing = playback.playing.value;
    final preparing = playback.preparing.value;
    final thumbnail = playback.downloads?.entry(teaching.id)?.thumbnail;
    final status =
        (preparing
                ? 'teachingLoadingAudio'
                : playing
                ? 'teachingNowPlaying'
                : 'teachingPaused')
            .tr;
    final playPause = (playing ? 'teachingPause' : 'teachingPlay').tr;

    return Material(
      color: t.dock,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: t.outline)),
        ),
        child: SafeArea(
          top: false,
          bottom: false,
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () {
                    final item = playback.current.value;
                    if (item != null) onOpen(item);
                  },
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 4, 8),
                    child: Row(
                      children: [
                        SizedBox.square(
                          dimension: 40,
                          child: thumbnail == null
                              ? cover(teaching.imageUrl, radius: 8)
                              : ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.memory(
                                    thumbnail,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) =>
                                        cover(teaching.imageUrl, radius: 8),
                                  ),
                                ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                teaching.title,
                                style: t.subtitle(teaching.title),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                status,
                                style: t.caption(status),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: preparing ? status : playPause,
                onPressed: preparing ? null : playback.toggle,
                color: t.goldText,
                icon: preparing
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        playing ? QuietIcons.pauseFill : QuietIcons.playFill,
                      ),
              ),
              IconButton(
                tooltip: 'teachingStopPlayback'.tr,
                onPressed: playback.stop,
                icon: const Icon(QuietIcons.x),
              ),
            ],
          ),
        ),
      ),
    );
  });
}
