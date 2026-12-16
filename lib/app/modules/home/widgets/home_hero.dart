import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/sanctuary.dart';
import '../../../core/theme/sanctuary_icons.dart';
import '../../../core/theme/typography.dart';

const dailyVerses = [
  (
    text: 'Instead of your shame you will receive a double portion',
    keyword: 'double portion',
    reference: 'Isaiah 61:7',
  ),
  (
    text: 'The Lord is my shepherd; I shall not want.',
    keyword: 'my shepherd',
    reference: 'Psalm 23:1',
  ),
  (
    text: 'They that wait upon the Lord shall renew their strength.',
    keyword: 'renew their strength',
    reference: 'Isaiah 40:31',
  ),
  (
    text:
        'My grace is sufficient for thee: for my strength is made perfect in weakness.',
    keyword: 'My grace',
    reference: '2 Corinthians 12:9',
  ),
  (
    text: 'Be still, and know that I am God.',
    keyword: 'Be still',
    reference: 'Psalm 46:10',
  ),
  (
    text: 'With God all things are possible.',
    keyword: 'all things are possible',
    reference: 'Matthew 19:26',
  ),
  (
    text: 'The joy of the Lord is your strength.',
    keyword: 'joy of the Lord',
    reference: 'Nehemiah 8:10',
  ),
];

class HomeHero extends StatelessWidget {
  const HomeHero({
    super.key,
    required this.openMenu,
    this.give,
    required this.watch,
    required this.isLive,
  });
  final VoidCallback openMenu, watch;
  final VoidCallback? give;
  final bool isLive;
  @override
  Widget build(BuildContext context) {
    final t = Sanctuary.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: t.overlays.copyWith(
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
        child: SizedBox(
          height: (MediaQuery.sizeOf(context).height * .62).clamp(480.0, 600.0),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/images/home_cover.png',
                fit: BoxFit.cover,
                alignment: Alignment.center,
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: Sanctuary.photoOverlay(hero: true),
                ),
              ),
              Positioned(
                top: MediaQuery.paddingOf(context).top + 16,
                left: 20,
                right: 20,
                child: Row(
                  children: [
                    HeroGlass(
                      child: IconButton(
                        tooltip: 'Open menu',
                        onPressed: openMenu,
                        icon: const Icon(
                          QuietIcons.list,
                          size: 22,
                          color: Sanctuary.onImage,
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (give != null) ...[
                      IconButton.filled(
                        tooltip: 'Give',
                        onPressed: give,
                        style: IconButton.styleFrom(
                          minimumSize: const Size.square(48),
                          backgroundColor: t.gold,
                          foregroundColor: t.onGold,
                          side: BorderSide(color: t.goldLight, width: 1.5),
                          shape: const CircleBorder(),
                        ),
                        icon: const Icon(QuietIcons.handHeart, size: 26),
                      ),
                      const SizedBox(width: 8),
                    ],
                    HeroGlass(
                      child: IconButton(
                        tooltip: 'Change appearance',
                        onPressed: () => ThemeProvider.instance.select(
                          t.dark ? ThemeMode.light : ThemeMode.dark,
                        ),
                        icon: AnimatedRotation(
                          turns: t.dark ? .5 : 0,
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 250),
                          child: Icon(
                            t.dark ? QuietIcons.sun : QuietIcons.moon,
                            color: Sanctuary.onImage,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 20,
                right: 20,
                bottom: 28,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'WELCOME TO',
                                style: t.overline().copyWith(
                                  color: t.goldLight,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Mission For Nation',
                                style: t
                                    .display('Mission For Nation')
                                    .copyWith(color: Sanctuary.onImage),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        _LiveButton(live: isLive, onTap: watch),
                      ],
                    ),
                    const SizedBox(height: 20),
                    const DailyVerse(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HeroGlass extends StatelessWidget {
  const HeroGlass({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => ClipOval(
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
      child: SizedBox(
        width: 44,
        height: 44,
        child: ColoredBox(
          color: Sanctuary.shadow.withValues(alpha: .35),
          child: child,
        ),
      ),
    ),
  );
}

class _LiveButton extends StatelessWidget {
  const _LiveButton({required this.live, required this.onTap});

  final bool live;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Sanctuary.of(context);
    final foreground = live ? colors.onGold : Sanctuary.onImage;
    return Semantics(
      label: live
          ? 'Watch live broadcast'
          : 'Live offline. View service information',
      button: true,
      child: Opacity(
        opacity: live ? 1 : .6,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(40),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Material(
              color: live
                  ? colors.gold
                  : Sanctuary.onImage.withValues(alpha: .16),
              shape: StadiumBorder(
                side: BorderSide(
                  color: live
                      ? colors.gold
                      : Sanctuary.onImage.withValues(alpha: .24),
                ),
              ),
              child: InkWell(
                onTap: onTap,
                child: SizedBox(
                  height: 40,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (live)
                          Icon(
                            QuietIcons.broadcast,
                            color: foreground,
                            size: 20,
                          )
                        else
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Sanctuary.offline,
                            ),
                            child: SizedBox.square(dimension: 8),
                          ),
                        const SizedBox(width: 8),
                        Text(
                          'LIVE',
                          style: colors
                              .overline('LIVE')
                              .copyWith(color: foreground),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DailyVerse extends StatefulWidget {
  const DailyVerse({super.key});
  @override
  State<DailyVerse> createState() => _DailyVerseState();
}

class _DailyVerseState extends State<DailyVerse>
    with
        SingleTickerProviderStateMixin,
        WidgetsBindingObserver,
        AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  late final intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  DateTime day = DateTime.now();
  Timer? midnight;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    schedule();
  }

  void schedule() {
    midnight?.cancel();
    final now = DateTime.now();
    midnight = Timer(
      DateTime(now.year, now.month, now.day + 1).difference(now),
      refresh,
    );
  }

  void refresh() {
    if (mounted) setState(() => day = DateTime.now());
    schedule();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      intro.value = 1;
    } else {
      intro.forward();
    }
  }

  @override
  void dispose() {
    midnight?.cancel();
    intro.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final t = Sanctuary.of(context), verse = dailyVerses[day.weekday - 1];
    final parts = verse.text.split(verse.keyword);
    return AnimatedBuilder(
      animation: intro,
      builder: (context, _) {
        final line = const Interval(
          0,
          .357,
          curve: Curves.easeOut,
        ).transform(intro.value);
        final body = const Interval(
          .214,
          .643,
          curve: Curves.easeOut,
        ).transform(intro.value);
        final ref = const Interval(
          .643,
          1,
          curve: Curves.easeOut,
        ).transform(intro.value);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 2,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: 32 * line,
                  height: 2,
                  color: t.goldLight,
                ),
              ),
            ),
            const SizedBox(height: 12),
            AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 400),
              child: Column(
                key: ValueKey(verse.reference),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Opacity(
                    opacity: body,
                    child: Transform.translate(
                      offset: Offset(0, 12 * (1 - body)),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: AppParagraph.maxWidth(
                            context,
                            verse.text,
                            AppTextRole.quote.fontSize,
                          ),
                        ),
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: parts.first),
                              TextSpan(
                                text: verse.keyword,
                                style: TextStyle(color: t.goldLight),
                              ),
                              TextSpan(text: parts.last),
                            ],
                          ),
                          style: t
                              .quote(verse.text)
                              .copyWith(
                                color: Sanctuary.onImage.withValues(alpha: .92),
                              ),
                          textAlign: TextAlign.start,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Opacity(
                    opacity: ref,
                    child: Text(
                      '— ${verse.reference}',
                      style: t
                          .caption(verse.reference)
                          .copyWith(color: t.goldLight),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
