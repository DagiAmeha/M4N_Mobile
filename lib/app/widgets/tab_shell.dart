import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../data/models/sermon_model.dart';
import '../data/services/teaching_playback_service.dart';
import '../modules/home/view/home_view.dart';
import '../modules/sermon/views/sermons_view.dart';
import '../modules/store/views/store_view.dart';
import '../modules/events/views/events_view.dart';
import '../modules/profile/controllers/views/profile_view.dart';
import '../modules/testimonies/controllers/testimonies_controller.dart';
import '../routes/app_routes.dart';
import 'detail_routes.dart';
import 'main_bottom_nav.dart';
import 'teaching_mini_player.dart';

final sanctuaryRoutes = RouteObserver<ModalRoute<void>>();

class TabShell extends StatefulWidget {
  const TabShell({
    super.key,
    this.initial = 0,
    this.showLibrary = false,
    this.initialTeaching,
  });
  final int initial;
  final bool showLibrary;
  final SermonModel? initialTeaching;
  @override
  State<TabShell> createState() => _TabShellState();
}

class _TabShellState extends State<TabShell> with RouteAware {
  late int selected = widget.initial;
  late final visited = <int>{selected};
  final keys = List.generate(5, (_) => GlobalKey<NavigatorState>());
  final scroll = List.generate(5, (_) => ScrollController());
  final depth = List.filled(5, false);
  final topRoutes = List<Route<dynamic>?>.filled(5, null);
  late final observers = List.generate(
    5,
    (i) => _TabObserver((top) => changed(i, top)),
  );
  int _teachingNavigation = 0;
  late final pages = [
    const HomeView(),
    const SermonsView(),
    StoreView(showLibrary: widget.showLibrary),
    const EventsView(),
    const ProfileView(),
  ];
  ModalRoute<void>? route;

  @override
  void initState() {
    super.initState();
    final teaching = widget.initialTeaching;
    if (teaching != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) openTeaching(teaching, fromDownloads: false);
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = ModalRoute.of<void>(context);
    if (next != null && route != next) {
      sanctuaryRoutes.unsubscribe(this);
      route = next;
      sanctuaryRoutes.subscribe(this, next);
    }
  }

  void refreshHome() {
    if (selected == 0 && Get.isRegistered<TestimoniesController>()) {
      Get.find<TestimoniesController>().fetchTestimonies();
    }
  }

  @override
  void didPopNext() => refreshHome();
  void select(String route) {
    final i = tabRoutes.indexOf(route);
    if (i < 0) return;
    if (i == selected) {
      final nav = keys[i].currentState;
      if (nav?.canPop() == true) {
        nav!.popUntil((r) => r.isFirst);
      } else if (scroll[i].hasClients) {
        scroll[i].animateTo(
          0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
      return;
    }
    setState(() {
      selected = i;
      visited.add(i);
    });
    refreshHome();
  }

  void openTeaching(SermonModel teaching, {required bool fromDownloads}) {
    useTeachingPlayback().selectTeaching(teaching.id);
    final tab = tabRoutes.indexOf(Routes.SERMONS);
    final request = ++_teachingNavigation;
    if (selected != tab) {
      setState(() {
        visited.add(tab);
        selected = tab;
      });
    }

    void show() {
      if (!mounted || request != _teachingNavigation || selected != tab) return;
      final nav = keys[tab].currentState;
      if (nav == null) return;
      final top = topRoutes[tab];
      if (top is TeachingDetailRoute &&
          top.teaching.id == teaching.id &&
          top.fromDownloads == fromDownloads) {
        return;
      }
      final next = TeachingDetailRoute(teaching, fromDownloads: fromDownloads);
      if (top is TeachingDetailRoute) {
        nav.pushReplacement<void, void>(next);
      } else {
        nav.push(next);
      }
    }

    if (keys[tab].currentState == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => show());
    } else {
      show();
    }
  }

  void changed(int i, Route<dynamic> top) {
    topRoutes[i] = top;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final more = keys[i].currentState?.canPop() ?? false;
      final returnedHome = i == 0 && depth[i] && !more;
      setState(() => depth[i] = more);
      if (returnedHome) refreshHome();
    });
  }

  @override
  void dispose() {
    sanctuaryRoutes.unsubscribe(this);
    for (final c in scroll) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TabScope(
    select: select,
    openTeaching: openTeaching,
    child: PopScope(
      canPop: selected == 0 && !depth[selected],
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        if (depth[selected]) {
          keys[selected].currentState?.maybePop();
        } else {
          select(tabRoutes.first);
        }
      },
      child: Scaffold(
        body: IndexedStack(
          index: selected,
          children: List.generate(
            5,
            (i) => visited.contains(i)
                ? TickerMode(
                    enabled:
                        selected == i &&
                        (ModalRoute.isCurrentOf(context) ?? true),
                    child: Navigator(
                      key: keys[i],
                      observers: [observers[i]],
                      onGenerateRoute: (_) => MaterialPageRoute(
                        builder: (_) => PrimaryScrollController(
                          controller: scroll[i],
                          child: pages[i],
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (Get.isRegistered<TeachingPlaybackService>())
              TeachingMiniPlayer(
                playback: Get.find<TeachingPlaybackService>(),
                visibleTeachingId: switch (topRoutes[selected]) {
                  TeachingDetailRoute(:final teaching) => teaching.id,
                  _ => null,
                },
                onOpen: (item) => openTeaching(
                  item.teaching,
                  fromDownloads: item.fromDownloads,
                ),
              ),
            MainBottomNav(
              activeRoute: tabRoutes[selected],
              onNavigate: select,
            ),
          ],
        ),
      ),
    ),
  );
}

class _TabObserver extends NavigatorObserver {
  _TabObserver(this.changed);
  final ValueChanged<Route<dynamic>> changed;
  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) =>
      changed(topRoute);
}
