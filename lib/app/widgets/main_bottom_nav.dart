import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../data/models/sermon_model.dart';
import '../routes/app_routes.dart';
import '../core/theme/sanctuary.dart';
import '../core/theme/sanctuary_icons.dart';

const tabRoutes = [
  Routes.HOME,
  Routes.SERMONS,
  Routes.STORE,
  Routes.EVENTS,
  Routes.PROFILE,
];
const tabLabels = ['Home', 'Teachings', 'Books', 'Events', 'Profile'];

class TabScope extends InheritedWidget {
  const TabScope({
    super.key,
    required this.select,
    required this.openTeaching,
    required super.child,
  });
  final ValueChanged<String> select;
  final void Function(SermonModel teaching, {required bool fromDownloads})
  openTeaching;
  static TabScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TabScope>();
  static void go(BuildContext context, String route) {
    final scope = of(context);
    if (scope != null && tabRoutes.contains(route)) {
      scope.select(route);
    } else {
      Get.toNamed(route);
    }
  }

  @override
  bool updateShouldNotify(TabScope old) =>
      old.select != select || old.openTeaching != openTeaching;
}

class MainBottomNav extends StatelessWidget {
  const MainBottomNav({
    super.key,
    required this.activeRoute,
    this.onNavigate,
    this.badges = const {},
  });
  final String activeRoute;
  final ValueChanged<String>? onNavigate;
  final Map<String, int> badges;
  @override
  Widget build(BuildContext context) {
    final t = Sanctuary.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.dock,
        border: Border(top: BorderSide(color: t.outline)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: List.generate(5, (i) {
              final selected = activeRoute == tabRoutes[i],
                  count = badges[tabRoutes[i]] ?? 0;
              final icon = (selected ? QuietIcons.tabFill : QuietIcons.tabs)[i];
              return Expanded(
                child: Semantics(
                  selected: selected,
                  button: true,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      (onNavigate ?? (r) => TabScope.go(context, r))(
                        tabRoutes[i],
                      );
                    },
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedContainer(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 200),
                          curve: Curves.easeOut,
                          width: 56,
                          height: 30,
                          decoration: BoxDecoration(
                            color: Sanctuary.clear,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Center(
                            child: Badge(
                              isLabelVisible: count > 0,
                              label: Text('$count'),
                              child: Icon(
                                icon,
                                color: selected ? t.goldText : t.secondary,
                                size: 24,
                              ),
                            ),
                          ),
                        ),
                        Text(
                          tabLabels[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t
                              .caption(tabLabels[i])
                              .copyWith(
                                color: selected ? t.goldText : t.secondary,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  static void backOrHome() {
    if (Get.key.currentState?.canPop() == true) {
      Get.back();
    } else {
      Get.offAllNamed(Routes.HOME);
    }
  }
}
