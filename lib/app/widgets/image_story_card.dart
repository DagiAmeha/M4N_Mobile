import 'package:flutter/material.dart';
import '../core/theme/sanctuary.dart';
import '../core/theme/sanctuary_icons.dart';
import '../data/models/sermon_model.dart';
import 'sanctuary_motion.dart';
import 'sanctuary_components.dart';
import 'lock_overlay.dart';

/// The same image treatment for teachings, events and community stories.
class ImageStoryCard extends StatelessWidget {
  const ImageStoryCard({
    super.key,
    required this.image,
    required this.content,
    required this.onTap,
    this.chip,
    this.action,
    this.story = false,
    this.access = ContentAccess.free,
    this.title = '',
    this.smallLock = false,
  });
  final String image;
  final Widget content;
  final VoidCallback onTap;
  final Widget? chip, action;
  final bool story;
  final ContentAccess access;
  final String title;
  final bool smallLock;
  @override
  Widget build(BuildContext context) {
    final t = Sanctuary.of(context);
    Widget fallback() => DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: Sanctuary.storyGradient,
        ),
      ),
      child: Center(
        child: Icon(
          story ? QuietIcons.quotesFill : QuietIcons.bookOpen,
          size: 96,
          color: t.gold.withValues(alpha: .12),
        ),
      ),
    );
    return PressScale(
      child: Semantics(
        button: access != ContentAccess.soon,
        enabled: access != ContentAccess.soon,
        child: Material(
          color: t.card,
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: access == ContentAccess.soon ? null : onTap,
            child: SizedBox(
              width: 240,
              height: 300,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (story)
                    image.isEmpty
                        ? fallback()
                        : Image.network(
                            image,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => fallback(),
                          )
                  else
                    access == ContentAccess.soon
                        ? Opacity(opacity: .55, child: ColorFiltered(
                            colorFilter: const ColorFilter.matrix([
                              .21,.72,.07,0,0,.21,.72,.07,0,0,
                              .21,.72,.07,0,0,0,0,0,1,0,
                            ]), child: cover(image, radius: 0)))
                        : cover(image, radius: 0),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: Sanctuary.photoOverlay(story: story),
                    ),
                  ),
                  if (!story && title.isNotEmpty)
                    LockOverlay(title: title, state: access, small: smallLock),
                  if (chip != null) Positioned(left: 16, top: 16, child: chip!),
                  Positioned(
                    left: 16,
                    right: action == null ? 16 : 58,
                    bottom: 16,
                    child: content,
                  ),
                  if (action != null)
                    Positioned(right: 16, bottom: 16, child: action!),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class TeachingStoryCard extends StatelessWidget {
  const TeachingStoryCard({
    super.key,
    required this.teaching,
    required this.onTap,
    this.series,
  });

  final SermonModel teaching;
  final VoidCallback onTap;
  final String? series;

  @override
  Widget build(BuildContext context) {
    final t = Sanctuary.of(context);
    final access = contentAccess(teaching);
    final seriesName = series ?? teaching.series;
    final byline = '${teaching.pastorName} · ${teaching.formattedDate}';
    return ImageStoryCard(
      image: teaching.imageUrl,
      title: teaching.title,
      access: access,
      onTap: onTap,
      chip: teaching.duration.isEmpty
          ? null
          : Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Sanctuary.shadow.withValues(alpha: .45),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                teaching.duration,
                style: t
                    .caption(teaching.duration)
                    .copyWith(color: Sanctuary.onImage),
              ),
            ),
      action: access == ContentAccess.free || access == ContentAccess.unlocked
          ? CircleAvatar(
              radius: 18,
              backgroundColor: t.gold,
              child: Icon(QuietIcons.playFill, color: t.onGold, size: 18),
            )
          : null,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (seriesName.isNotEmpty) ...[
            Text(
              seriesName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.caption(seriesName).copyWith(color: t.goldLight),
            ),
            const SizedBox(height: 6),
          ],
          Text(
            teaching.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: t.title(teaching.title).copyWith(color: Sanctuary.onImage),
          ),
          const SizedBox(height: 8),
          Text(
            byline,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: t.caption(byline).copyWith(
              color: Sanctuary.onImage.withValues(alpha: .7),
            ),
          ),
        ],
      ),
    );
  }
}
