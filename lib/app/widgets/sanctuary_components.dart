import 'sanctuary_motion.dart';
import 'package:flutter/material.dart';
import '../core/theme/sanctuary.dart';
import '../core/theme/typography.dart';
import '../core/theme/sanctuary_icons.dart';
import '../data/models/sermon_model.dart';
import 'lock_overlay.dart';

class ScreenScaffold extends StatelessWidget {
  const ScreenScaffold(
    this.title, {
    super.key,
    required this.children,
    this.refresh,
    this.actions,
    this.root = false,
  });
  final String title;
  final List<Widget> children;
  final Future<void> Function()? refresh;
  final List<Widget>? actions;
  final bool root;
  @override
  Widget build(BuildContext context) {
    final t = Sanctuary.of(context);
    final gutter = ((MediaQuery.sizeOf(context).width - 840) / 2).clamp(
      20.0,
      double.infinity,
    );
    final list = CustomScrollView(
      primary: true,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverAppBar(
          pinned: true,
          expandedHeight: root ? 94 : null,
          automaticallyImplyLeading: false,
          leading: root
              ? null
              : IconButton(
                  tooltip: "Back",
                  icon: const Icon(QuietIcons.caretLeft),
                  onPressed: () => Navigator.maybePop(context),
                ),
          title: root ? null : Text(title),
          actions: actions,
          flexibleSpace: root
              ? FlexibleSpaceBar(
                  titlePadding: const EdgeInsetsDirectional.only(
                    start: 20,
                    bottom: 12,
                  ),
                  expandedTitleScale: 1.15,
                  title: Text(title, style: t.heading(title)),
                )
              : null,
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(gutter, 12, gutter, 80),
          sliver: SliverList.list(
            children: [
              for (final entry in children.asMap().entries)
                FirstEntrance(index: entry.key, child: entry.value),
            ],
          ),
        ),
      ],
    );
    return Scaffold(
      body: refresh == null
          ? list
          : RefreshIndicator(onRefresh: refresh!, child: list),
    );
  }
}

class SurfaceCard extends StatelessWidget {
  const SurfaceCard(this.child, {super.key, this.padding = 16, this.onTap});
  final Widget child;
  final double padding;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final t = Sanctuary.of(context);
    final r = BorderRadius.circular(24);
    final card = DecoratedBox(
      decoration: BoxDecoration(borderRadius: r, boxShadow: t.shadows),
      child: Material(
        color: t.card,
        shape: RoundedRectangleBorder(borderRadius: r, side: BorderSide.none),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: EdgeInsets.all(padding), child: child),
        ),
      ),
    );
    return onTap == null ? card : PressScale(child: card);
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.onAll});
  final String title;
  final VoidCallback? onAll;
  @override
  Widget build(BuildContext context) {
    final t = Sanctuary.of(context);
    return Row(
      children: [
        Expanded(child: Text(title, style: t.title(title))),
        if (onAll != null)
          TextButton.icon(
            onPressed: onAll,
            label: const Text('See all'),
            icon: const Icon(QuietIcons.caretRight, size: 16),
            iconAlignment: IconAlignment.end,
          ),
      ],
    );
  }
}

class StateView extends StatelessWidget {
  const StateView({
    super.key,
    required this.loading,
    required this.error,
    required this.empty,
    required this.content,
    required this.retry,
    required this.title,
    this.action = 'Refresh',
    this.onEmpty,
    this.hint = 'Pull down to refresh.',
    this.hintTextAlign = TextAlign.start,
    this.hintAlignment = AlignmentDirectional.topStart,
    this.skeletonHeight = 72,
    this.horizontal = false,
  });
  final bool loading, empty, horizontal;
  final String? error;
  final Widget content;
  final VoidCallback retry;
  final String title, hint, action;
  final TextAlign hintTextAlign;
  final AlignmentGeometry hintAlignment;
  final VoidCallback? onEmpty;
  final double skeletonHeight;
  @override
  Widget build(BuildContext context) {
    final t = Sanctuary.of(context);
    if (loading) {
      final blocks = List.generate(
        2,
        (_) => Container(
          height: skeletonHeight,
          margin: const EdgeInsets.only(right: 12, bottom: 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [t.input, t.dock, t.input]),
            borderRadius: BorderRadius.circular(24),
          ),
        ),
      );
      return Semantics(
        label: 'Loading',
        child: SkeletonShimmer(
          child: horizontal
              ? SizedBox(
                  height: skeletonHeight + 12,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: blocks
                        .map((b) => SizedBox(width: 252, child: b))
                        .toList(),
                  ),
                )
              : Column(children: blocks),
        ),
      );
    }
    if (error == null && !empty) return content;
    return SurfaceCard(
      Column(
        children: [
          Icon(
            error == null ? QuietIcons.bookOpen : QuietIcons.warning,
            color: t.primary,
          ),
          Text(
            error == null ? title : 'Couldn’t load this section',
            style: t.subtitle(title),
          ),
          AppParagraph(
            error ?? hint,
            style: t.bodySmall(error ?? hint),
            textAlign: hintTextAlign,
            alignment: hintAlignment,
          ),
          TextButton(
            onPressed: error == null ? onEmpty ?? retry : retry,
            child: Text(error == null ? action : 'Try again'),
          ),
        ],
      ),
    );
  }
}

Widget cover(
  String url, {
  String asset = 'assets/images/testimony_placeholder.jpg',
  double radius = 12,
}) {
  Widget fallback() => Image.asset(
    asset,
    fit: BoxFit.cover,
    width: double.infinity,
    height: double.infinity,
  );
  return ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: url.isEmpty
        ? fallback()
        : Image.network(
            url,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            errorBuilder: (_, __, ___) => fallback(),
          ),
  );
}

class TeachingImage extends StatelessWidget {
  const TeachingImage(this.item, {super.key, this.play = false});
  final SermonModel item;
  final bool play;
  @override
  Widget build(BuildContext context) {
    final t = Sanctuary.of(context);
    final access = contentAccess(item);
    return Stack(
      fit: StackFit.expand,
      children: [
        access == ContentAccess.soon
            ? Opacity(
                opacity: .55,
                child: ColorFiltered(
                  colorFilter: const ColorFilter.matrix([
                    .21,
                    .72,
                    .07,
                    0,
                    0,
                    .21,
                    .72,
                    .07,
                    0,
                    0,
                    .21,
                    .72,
                    .07,
                    0,
                    0,
                    0,
                    0,
                    0,
                    1,
                    0,
                  ]),
                  child: cover(item.imageUrl),
                ),
              )
            : cover(item.imageUrl),
        LockOverlay(title: item.title, state: access, small: true),
        if (play && access != ContentAccess.locked)
          Positioned(
            bottom: 8,
            left: 8,
            child: CircleAvatar(
              radius: 18,
              backgroundColor: t.scrim,
              child: const Icon(
                QuietIcons.playFill,
                color: Sanctuary.onImage,
                size: 20,
              ),
            ),
          ),
        if (item.duration.isNotEmpty)
          Positioned(
            right: 6,
            bottom: 6,
            child: ColoredBox(
              color: t.scrim,
              child: Text(
                item.duration,
                style: t
                    .caption(item.duration)
                    .copyWith(color: Sanctuary.onImage),
              ),
            ),
          ),
      ],
    );
  }
}

class ContentRow extends StatelessWidget {
  const ContentRow(this.item, this.open, {super.key, this.trailing});
  final SermonModel item;
  final VoidCallback open;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) {
    final t = Sanctuary.of(context);
    final access = contentAccess(item);
    return SurfaceCard(
      padding: 8,
      onTap: access == ContentAccess.soon ? null : open,
      Row(
        children: [
          SizedBox(width: 96, height: 64, child: TeachingImage(item)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: t.subtitle(item.title),
                ),
                Text(item.pastorName, style: t.caption(item.pastorName)),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}
