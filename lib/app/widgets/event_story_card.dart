import 'package:flutter/material.dart';

import '../core/theme/sanctuary.dart';
import '../core/theme/sanctuary_icons.dart';
import '../data/models/event_model.dart';
import 'image_story_card.dart';

class EventStoryCard extends StatelessWidget {
  const EventStoryCard({super.key, required this.event, required this.onTap});

  final EventModel event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Sanctuary.of(context);
    final dateChip = event.date.isEmpty
        ? null
        : Text(
            event.date,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: colors.label(event.date).copyWith(color: colors.onGold),
          );
    final secondary = Sanctuary.onImage.withValues(alpha: .85);
    return ImageStoryCard(
      image: event.imageUrl,
      onTap: onTap,
      chip: dateChip == null
          ? null
          : Container(
              constraints: const BoxConstraints(maxWidth: 160),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: colors.gold,
                borderRadius: BorderRadius.circular(14),
              ),
              child: dateChip,
            ),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            event.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: colors
                .subtitle(event.title)
                .copyWith(color: Sanctuary.onImage),
          ),
          const SizedBox(height: 8),
          for (final (icon, label) in [
            (QuietIcons.clock, event.time),
            (QuietIcons.mapPin, event.location),
          ])
            if (label.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: [
                    Icon(icon, size: 14, color: secondary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: colors.caption(label).copyWith(color: secondary),
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
