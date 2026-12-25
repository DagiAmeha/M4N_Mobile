import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/sanctuary.dart';
import '../../../core/theme/sanctuary_icons.dart';
import '../../../widgets/sanctuary_components.dart';
import '../../../widgets/sanctuary_motion.dart';
import '../../../widgets/image_story_card.dart';
import '../../../widgets/event_story_card.dart';
import '../../../widgets/auto_card_rail.dart';
import '../../testimonies/views/testimonies_view.dart';
import '../../../data/models/event_model.dart';
import '../../../data/models/sermon_model.dart';
import '../../../data/models/testimony_model.dart';
import '../../../routes/app_routes.dart';
import '../../donations/open_giving.dart';
import 'home_hero.dart';
import '../../../core/branding.dart';

/// Presentation only: both platforms retain the same controllers and routes.
class HomeDashboard extends StatefulWidget {
  const HomeDashboard({
    super.key,
    required this.sermons,
    required this.events,
    required this.testimonies,
    required this.onSermon,
    required this.onEvent,
    required this.onRoute,
    required this.onNotifications,
    required this.onWatchLive,
    this.seriesFor,
    this.feedLoading = false,
    this.feedError,
    this.eventsError,
    this.sermonError,
    this.feedRetry,
    this.eventsRetry,
    this.sermonRetry,
    this.onRefresh,
    this.loading = false,
    this.sermonsLoading = false,
    this.isLive = false,
    this.unreadCount = 0,
  });
  final List<SermonModel> sermons;
  final List<EventModel> events;
  final List<TestimonyModel> testimonies;
  final ValueChanged<SermonModel> onSermon;
  final ValueChanged<EventModel> onEvent;
  final ValueChanged<String> onRoute;
  final VoidCallback onNotifications, onWatchLive;
  final bool loading, sermonsLoading, isLive, feedLoading;
  final String? feedError, eventsError, sermonError;
  final VoidCallback? feedRetry, eventsRetry, sermonRetry;
  final Future<void> Function()? onRefresh;
  final String Function(SermonModel)? seriesFor;
  final int unreadCount;
  @override
  State<HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<HomeDashboard> {
  final scaffold = GlobalKey<ScaffoldState>();
  void live() {
    if (widget.isLive) {
      widget.onWatchLive();
      return;
    }
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Join us for our next service',
              style: Sanctuary.of(ctx).heading(''),
            ),
            const SizedBox(height: 12),
            const Text(
              'We’re currently offline. The next service time hasn’t been announced here yet.',
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                widget.onRoute(Routes.EVENTS);
              },
              child: const Text('View upcoming events'),
            ),
          ],
        ),
      ),
    );
  }

  Widget section(
    String title,
    String route, {
    required bool loading,
    required String? error,
    required bool empty,
    required VoidCallback retry,
    required Widget content,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 36),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: SectionHeader(title, onAll: () => widget.onRoute(route)),
      ),
      const SizedBox(height: 12),
      if (!loading && error == null && !empty)
        content
      else
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: StateView(
            loading: loading,
            error: error,
            empty: empty,
            retry: retry,
            title: 'No ${title.toLowerCase()} yet',
            horizontal: true,
            skeletonHeight: 300,
            content: content,
          ),
        ),
    ],
  );
  @override
  Widget build(BuildContext context) {
    final t = Sanctuary.of(context), w = widget;
    final teaching = [...w.sermons]
      ..sort((a, b) => b.rawDate.compareTo(a.rawDate));
    final events = w.events;
    final stories = w.testimonies.take(8).toList();
    return Scaffold(
      key: scaffold,
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(AppBrand.leader, style: t.heading(AppBrand.leader)),
              const SizedBox(height: 8),
              Text(
                AppBrand.ministry,
                style: t.bodySmall().copyWith(color: t.goldText),
              ),
              const SizedBox(height: 24),
              for (final item in [
                (QuietIcons.house, 'Home', Routes.HOME),
                (QuietIcons.bookOpen, 'Teachings', Routes.SERMONS),
                (QuietIcons.books, 'Books', Routes.STORE),
                (QuietIcons.calendarBlank, 'Events', Routes.EVENTS),
                (QuietIcons.quotes, 'Testimonies', Routes.TESTIMONIES),
                (QuietIcons.userCircle, 'Profile', Routes.PROFILE),
                (QuietIcons.handHeart, 'Give', Routes.DONATIONS),
              ])
                ListTile(
                  leading: Icon(item.$1),
                  title: Text(item.$2),
                  onTap: () {
                    scaffold.currentState!.closeDrawer();
                    w.onRoute(item.$3);
                  },
                ),
              ListTile(
                leading: Badge(
                  isLabelVisible: w.unreadCount > 0,
                  label: Text('${w.unreadCount}'),
                  child: const Icon(QuietIcons.bell),
                ),
                title: const Text('Notifications'),
                onTap: () {
                  scaffold.currentState!.closeDrawer();
                  w.onNotifications();
                },
              ),
            ],
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: w.onRefresh ?? () async {},
        child: ListView(
          primary: true,
          padding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            HomeHero(
              openMenu: () => scaffold.currentState!.openDrawer(),
              give: () => openGivingPage(context: context),
              watch: live,
              isLive: w.isLive,
            ),
            section(
              'Teachings',
              Routes.SERMONS,
              loading: w.sermonsLoading,
              error: w.sermonError,
              empty: teaching.isEmpty,
              retry: w.sermonRetry ?? () => w.onRoute(Routes.SERMONS),
              content: AutoCardRail(
                count: teaching.length,
                builder: (context, i) {
                  final s = teaching[i];
                  return TeachingStoryCard(
                    teaching: s,
                    series: w.seriesFor?.call(s),
                    onTap: () => w.onSermon(s),
                  );
                },
              ),
            ),
            section(
              'Events',
              Routes.EVENTS,
              loading: w.loading && events.isEmpty,
              error: events.isEmpty ? w.eventsError : null,
              empty: events.isEmpty,
              retry: w.eventsRetry ?? () => w.onRoute(Routes.EVENTS),
              content: AutoCardRail(
                count: events.length,
                order: 1,
                builder: (context, i) => EventStoryCard(
                  event: events[i],
                  onTap: () => w.onEvent(events[i]),
                ),
              ),
            ),
            section(
              'Testimonies',
              Routes.TESTIMONIES,
              loading: w.feedLoading,
              error: w.feedError,
              empty: stories.isEmpty,
              retry: w.feedRetry ?? () => w.onRoute(Routes.TESTIMONIES),
              content: AutoCardRail(
                count: stories.length,
                order: 2,
                builder: (_, i) => TestimonyStoryCard(stories[i]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 36, 20, 88),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Follow us',
                    style: t.title('Follow us'),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  const _SocialLinks(),
                  const SizedBox(height: 24),
                  Text(
                    '© ${DateTime.now().year} ${AppBrand.ministry}',
                    textAlign: TextAlign.center,
                    style: t.caption().copyWith(color: t.tertiary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SocialLinks extends StatelessWidget {
  const _SocialLinks();
  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final link in [
        (QuietIcons.globe, 'Website', 'https://mfni.church'),
        (
          QuietIcons.facebookLogo,
          'Facebook',
          'https://www.facebook.com/missionfornations',
        ),
        (QuietIcons.telegramLogo, 'Telegram', 'https://t.me/apostleteaching'),
        (
          QuietIcons.instagramLogo,
          'Instagram',
          'https://www.instagram.com/apostle_zelalem/',
        ),
        (
          QuietIcons.youtubeLogo,
          'YouTube',
          'https://www.youtube.com/@7spirits_tv/',
        ),
        (
          QuietIcons.tiktokLogo,
          'TikTok',
          'https://www.tiktok.com/@apostle_zelalem',
        ),
      ])
        _SocialButton(icon: link.$1, label: link.$2, url: link.$3),
    ],
  );
}

class _SocialButton extends StatefulWidget {
  const _SocialButton({
    required this.icon,
    required this.label,
    required this.url,
  });
  final IconData icon;
  final String label, url;
  @override
  State<_SocialButton> createState() => _SocialButtonState();
}

class _SocialButtonState extends State<_SocialButton> {
  bool down = false;
  @override
  Widget build(BuildContext context) {
    final t = Sanctuary.of(context);
    return PressScale(
      factor: .95,
      child: Listener(
        onPointerDown: (_) => setState(() => down = true),
        onPointerUp: (_) => setState(() => down = false),
        onPointerCancel: (_) => setState(() => down = false),
        child: IconButton.filledTonal(
          tooltip: widget.label,
          style: IconButton.styleFrom(
            fixedSize: const Size(48, 48),
            backgroundColor: down ? t.gold : t.input,
            foregroundColor: down ? t.onGold : t.text,
          ),
          onPressed: () async {
            bool opened = false;
            try {
              opened = await launchUrl(
                Uri.parse(widget.url),
                mode: LaunchMode.externalApplication,
              );
            } catch (_) {}
            if (!opened && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Unable to open ${widget.label}. Please try again.',
                  ),
                ),
              );
            }
          },
          icon: Icon(widget.icon, size: 22),
        ),
      ),
    );
  }
}
