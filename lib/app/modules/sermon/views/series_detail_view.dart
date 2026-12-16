import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/theme/sanctuary.dart';
import '../../../core/theme/sanctuary_icons.dart';
import '../../../core/theme/typography.dart';
import '../../../data/models/sermon_model.dart';
import '../../../data/services/entitlement_service.dart';
import '../../../widgets/detail_routes.dart';
import '../../../widgets/sanctuary_components.dart';
import '../../../widgets/lock_overlay.dart';
import '../../subscriptions/views/plans_sheet.dart';
import '../controllers/sermons_controller.dart';

class SeriesDetailView extends StatefulWidget {
  const SeriesDetailView({
    super.key,
    required this.title,
    required this.parts,
    required this.controller,
    this.description = '',
    this.openingScripture = '',
  });
  final String title;
  final List<SermonModel> parts;
  final SermonsController controller;
  final String description, openingScripture;
  @override
  State<SeriesDetailView> createState() => _SeriesDetailViewState();
}

class _SeriesDetailViewState extends State<SeriesDetailView> {
  bool expanded = false;

  String _totalDuration(List<SermonModel> parts) {
    var seconds = 0;
    for (final part in parts) {
      final label = part.duration.trim().toLowerCase();
      final clock = RegExp(r'^(\d+):(\d+)(?::(\d+))?$').firstMatch(label);
      if (clock != null) {
        seconds += clock.group(3) == null
            ? int.parse(clock.group(1)!) * 60 + int.parse(clock.group(2)!)
            : int.parse(clock.group(1)!) * 3600 +
                  int.parse(clock.group(2)!) * 60 +
                  int.parse(clock.group(3)!);
        continue;
      }
      final minutes = RegExp(
        r'^(\d+)\s*(min|mins|minutes?)$',
      ).firstMatch(label);
      if (minutes != null) seconds += int.parse(minutes.group(1)!) * 60;
    }
    if (seconds == 0) return '';
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    return hours == 0
        ? 'durationMinutes'.trParams({'minutes': '$minutes'})
        : 'durationHoursMinutes'.trParams({
            'hours': '$hours',
            'minutes': '$minutes',
          });
  }

  @override
  Widget build(BuildContext context) {
    final t = Sanctuary.of(context);
    final parts = [...widget.parts]
      ..sort((a, b) => a.rawDate.compareTo(b.rawDate));
    final first = parts.first;
    final description = widget.description.isNotEmpty
        ? widget.description
        : first.description;
    final totalDuration = _totalDuration(parts);
    return Obx(() {
      useEntitlement().value.value;
      final firstPlayable = parts.firstWhereOrNull((part) {
        final access = contentAccess(part);
        return access == ContentAccess.free || access == ContentAccess.unlocked;
      });
      final locked =
          firstPlayable == null &&
          parts.any((part) => contentAccess(part) == ContentAccess.locked);
      void start() {
        if (locked) {
          showPlansSheet(context, source: 'series');
          return;
        }
        if (firstPlayable != null) {
          openTeaching(context, widget.controller, firstPlayable);
        }
      }

      return Scaffold(
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            SizedBox(
              height: MediaQuery.sizeOf(context).height * .48,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(28),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    cover(widget.controller.seriesCoverFor(first), radius: 0),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: Sanctuary.photoOverlay(hero: true),
                      ),
                    ),
                    Positioned(
                      top: MediaQuery.paddingOf(context).top + 8,
                      left: 16,
                      child: _heroButton(
                        context,
                        QuietIcons.caretLeft,
                        () => Navigator.pop(context),
                      ),
                    ),
                    Positioned(
                      left: 20,
                      right: 20,
                      bottom: 20,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'teachings'.tr.toUpperCase(),
                            style: t
                                .overline('teachings'.tr)
                                .copyWith(color: t.goldLight),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            widget.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: t
                                .heading(widget.title)
                                .copyWith(color: Colors.white),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${'partsCount'.trParams({'count': '${parts.length}'})}${totalDuration.isEmpty ? '' : ' · $totalDuration'}',
                            style: t
                                .caption('partsCount'.tr)
                                .copyWith(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: start,
                          icon: Icon(
                            locked
                                ? QuietIcons.lockSimple
                                : QuietIcons.playFill,
                          ),
                          label: Text(
                            (locked ? 'unlockAll' : 'startWatching').tr,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 52,
                        height: 52,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: t.outline),
                          ),
                          child: FavoriteButton(first),
                        ),
                      ),
                    ],
                  ),
                  if (locked)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text('premiumCaption'.tr, style: t.caption()),
                    ),
                  if (description.isNotEmpty ||
                      widget.openingScripture.isNotEmpty) ...[
                    const SizedBox(height: 28),
                    Text('aboutSeries'.tr, style: t.title('aboutSeries'.tr)),
                    const SizedBox(height: 10),
                    if (widget.openingScripture.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.only(left: 14),
                        decoration: BoxDecoration(
                          border: Border(
                            left: BorderSide(color: t.gold, width: 3),
                          ),
                        ),
                        child: AppParagraph(
                          widget.openingScripture,
                          style: t.quote(widget.openingScripture),
                        ),
                      ),
                    if (description.isNotEmpty) const SizedBox(height: 12),
                    if (description.isNotEmpty)
                      AppParagraph(
                        description,
                        maxLines: expanded ? null : 6,
                        overflow: expanded ? null : TextOverflow.ellipsis,
                        style: t.body(description).copyWith(color: t.secondary),
                      ),
                    if (description.isNotEmpty && !expanded)
                      TextButton(
                        onPressed: () => setState(() => expanded = true),
                        child: Text('readMore'.tr),
                      ),
                  ],
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Text('parts'.tr, style: t.title('parts'.tr)),
                      const SizedBox(width: 8),
                      Text('${parts.length}', style: t.caption()),
                    ],
                  ),
                  const SizedBox(height: 12),
                  for (final part in parts)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: t.card,
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: contentAccess(part) == ContentAccess.soon
                              ? null
                              : () {
                                  if (contentAccess(part) ==
                                      ContentAccess.locked) {
                                    showPlansSheet(context, source: 'part');
                                  } else {
                                    openTeaching(
                                      context,
                                      widget.controller,
                                      part,
                                    );
                                  }
                                },
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 20,
                                  backgroundColor:
                                      contentAccess(part) ==
                                          ContentAccess.locked
                                      ? t.input
                                      : t.gold.withValues(alpha: .15),
                                  child: Icon(
                                    contentAccess(part) == ContentAccess.locked
                                        ? QuietIcons.lockSimple
                                        : QuietIcons.playFill,
                                    size: 18,
                                    color:
                                        contentAccess(part) ==
                                            ContentAccess.locked
                                        ? t.secondary
                                        : t.goldText,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        part.title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: t.subtitle(part.title),
                                      ),
                                      Text(part.duration, style: t.caption()),
                                    ],
                                  ),
                                ),
                                Icon(QuietIcons.caretRight, color: t.secondary),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _heroButton(BuildContext context, IconData icon, VoidCallback tap) =>
      Material(
        color: Colors.black.withValues(alpha: .4),
        shape: const CircleBorder(),
        child: IconButton(
          onPressed: tap,
          icon: Icon(icon, color: Colors.white),
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        ),
      );
}
