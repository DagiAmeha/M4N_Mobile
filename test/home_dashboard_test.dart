import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:church_app/app/data/models/event_model.dart';
import 'package:church_app/app/data/models/sermon_model.dart';
import 'package:church_app/app/data/models/testimony_model.dart';
import 'package:church_app/app/modules/home/widgets/home_dashboard.dart';
import 'package:church_app/app/routes/app_routes.dart';
import 'package:church_app/app/widgets/sanctuary_components.dart';
import 'package:church_app/app/widgets/main_bottom_nav.dart';

import 'bundled_fonts.dart';

final sermons = List.generate(
  3,
  (i) => SermonModel(
    id: '$i',
    title: [
      'A life rooted in faith',
      'Grace for the journey',
      'Walking in purpose',
    ][i],
    pastorName: 'Mission For Nation',
    rawDate: '2026-11-17',
    imageUrl: '',
    slug: 'teaching-$i',
    isPremium: i == 1,
  ),
);
final events = List.generate(
  3,
  (i) => EventModel(
    id: '$i',
    title: ['Sunday worship', 'A night of prayer', 'Community gathering'][i],
    description: 'Together in faith',
    date: ['Sunday', 'Friday', 'Saturday'][i],
    time: '10:00 AM',
    location: 'Addis Ababa',
    imageUrl: '',
    regCount: 12,
    capacity: 100,
  ),
);
final testimonies = [
  TestimonyModel(
    id: '1',
    title: 'A renewed hope',
    content:
        'Through prayer and the encouragement of this community, I found strength for a new season. I am grateful for every person who walked with me.',
    verse: 'Psalm 23:1',
    images: [],
    postedBy: 'Community member',
  ),
  TestimonyModel(
    id: '2',
    title: 'እግዚአብሔር መልካም ነው',
    content: 'እግዚአብሔር መልካም ነው።',
    verse: '',
    images: [],
    postedBy: 'የቤተክርስቲያን አባል',
  ),
];

void main() {
  testWidgets('Home lays out in both themes through 150% text scale', (
    tester,
  ) async {
    await loadBundledFonts(tester);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(
      tester.binding.platformDispatcher.clearTextScaleFactorTestValue,
    );
    for (final (size, scale) in [
      (const Size(390, 844), 1.0),
      (const Size(1440, 1000), 1.0),
      (const Size(320, 568), 1.5),
      (const Size(390, 844), 1.5),
    ]) {
      tester.view.physicalSize = size;
      tester.binding.platformDispatcher.textScaleFactorTestValue = scale;
      for (final dark in [false, true]) {
        final boundary = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            theme: Sanctuary(dark).theme,
            home: RepaintBoundary(
              key: boundary,
              child: Scaffold(
                body: HomeDashboard(
                  sermons: sermons,
                  events: events,
                  testimonies: testimonies,
                  onSermon: (_) {},
                  onEvent: (_) {},
                  onRoute: (_) {},
                  onNotifications: () {},
                  onWatchLive: () {},
                ),
                bottomNavigationBar: const MainBottomNav(
                  activeRoute: Routes.HOME,
                ),
              ),
            ),
          ),
        );
        await tester.runAsync(() async {
          final context = tester.element(find.byType(HomeDashboard));
          await Future.wait([
            precacheImage(
              const AssetImage('assets/images/zelalem.jpg'),
              context,
            ),
            precacheImage(
              const AssetImage('assets/images/testimony_placeholder.jpg'),
              context,
            ),
          ]);
        });
        await tester.pump(const Duration(seconds: 2));
        expect(tester.takeException(), isNull);
        expect(find.text('MISSION FOR NATION'), findsOneWidget);
        expect(find.text('APOSTLE DR. ZELALEM GETACHEW'), findsOneWidget);
        expect(find.text('LIVE'), findsOneWidget);
        if (scale == 1.5) {
          final scroll = tester
              .state<ScrollableState>(find.byType(Scrollable).first)
              .position;
          for (
            double offset = 300;
            offset < scroll.maxScrollExtent;
            offset += 300
          ) {
            scroll.jumpTo(offset);
            await tester.pump();
            expect(tester.takeException(), isNull);
          }
          scroll.jumpTo(scroll.maxScrollExtent);
          await tester.pump();
          expect(tester.takeException(), isNull);
        }
        if (scale == 1.0 && const bool.fromEnvironment('CAPTURE_HOME')) {
          await tester.runAsync(() async {
            final image =
                await (boundary.currentContext!.findRenderObject()!
                        as RenderRepaintBoundary)
                    .toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            final dir = Directory('build/design-review')
              ..createSync(recursive: true);
            File(
              '${dir.path}/home-${size.width.toInt()}-${dark ? 'dark' : 'light'}.png',
            ).writeAsBytesSync(bytes!.buffer.asUint8List());
            image.dispose();
          });
          final scroll = tester
              .state<ScrollableState>(find.byType(Scrollable).first)
              .position;
          scroll.jumpTo(size.width < 500 ? 950 : 1050);
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull);
          await tester.runAsync(() async {
            final image =
                await (boundary.currentContext!.findRenderObject()!
                        as RenderRepaintBoundary)
                    .toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            File(
              'build/design-review/rails-${size.width.toInt()}-${dark ? 'dark' : 'light'}.png',
            ).writeAsBytesSync(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
        await tester.pumpWidget(const SizedBox());
      }
    }
  });
  Future<void> show(
    WidgetTester tester, {
    bool loading = false,
    String? error,
    ValueChanged<String>? route,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: const Sanctuary(true).theme,
        home: HomeDashboard(
          sermons: sermons,
          events: events,
          testimonies: loading || error != null ? [] : testimonies,
          onSermon: (_) {},
          onEvent: (_) {},
          onRoute: route ?? (_) {},
          onNotifications: () {},
          onWatchLive: () {},
          feedLoading: loading,
          feedError: error,
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('Teachings See all opens its root route', (tester) async {
    String? route;
    await show(tester, route: (r) => route = r);
    final header = find.widgetWithText(SectionHeader, 'Teachings');
    await tester.ensureVisible(header);
    await tester.tap(
      find.descendant(of: header, matching: find.text('See all')),
    );
    expect(route, Routes.SERMONS);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('Home social links are centered and wrap on narrow screens', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final width in [320.0, 390.0, 1000.0]) {
      tester.view.physicalSize = Size(width, 844);
      await show(tester);
      await tester.scrollUntilVisible(
        find.byTooltip('Website'),
        350,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byTooltip('TikTok'));
      await tester.pump();
      final first = tester.getRect(find.byTooltip('Website'));
      final last = tester.getRect(find.byTooltip('TikTok'));
      if (width == 320) {
        expect(last.top, greaterThan(first.top));
        expect(last.center.dx, closeTo(width / 2, 1));
      } else {
        expect((first.left + last.right) / 2, closeTo(width / 2, 1));
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
  testWidgets('Home shows shared testimonies in dark appearance', (
    tester,
  ) async {
    await show(tester);
    await tester.scrollUntilVisible(
      find.text('Community member'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Community member'), findsOneWidget);
    expect(find.text('No testimonies yet'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('A failed testimony feed has a retry action', (tester) async {
    await show(tester, error: 'Could not reach the testimonies feed.');
    await tester.scrollUntilVisible(
      find.text('Try again'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('No testimonies yet'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('Loading takes precedence over an empty result', (tester) async {
    await show(tester, loading: true);
    await tester.scrollUntilVisible(
      find.text('Follow us'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('No testimonies yet'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
