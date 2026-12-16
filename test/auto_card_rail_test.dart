import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:church_app/app/widgets/auto_card_rail.dart';

void main() {
  Future<ScrollPosition> show(
    WidgetTester tester, {
    bool reduced = false,
    bool active = true,
    int count = 5,
    int order = 0,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: TickerMode(
            enabled: active,
            child: Scaffold(
              body: ListView(
                children: [
                  AutoCardRail(
                    count: count,
                    order: order,
                    builder: (_, i) => Center(child: Text('Card $i')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(AutoCardRail),
            matching: find.byType(Scrollable),
          ),
        )
        .position;
  }

  testWidgets(
    'advances at four seconds and pauses for touch, then waits six seconds',
    (tester) async {
      final position = await show(tester);
      final start = position.pixels;
      await tester.pump(const Duration(milliseconds: 3999));
      expect(position.pixels, start);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 600));
      expect(position.pixels, start + 252);
      final touch = await tester.startGesture(
        tester.getCenter(find.byType(AutoCardRail)),
      );
      await tester.pump(const Duration(seconds: 8));
      expect(position.pixels, start + 252);
      await touch.up();
      await tester.pump(const Duration(milliseconds: 5999));
      expect(position.pixels, start + 252);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 600));
      expect(position.pixels, start + 504);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('reduced motion and inactive tabs never advance', (tester) async {
    for (final reduced in [true, false]) {
      final position = await show(tester, reduced: reduced, active: reduced);
      final start = position.pixels;
      await tester.pump(const Duration(seconds: 12));
      expect(position.pixels, start);
      await tester.pumpWidget(const SizedBox());
    }
  });
  testWidgets('foreground lifecycle and stagger control motion', (
    tester,
  ) async {
    final position = await show(tester, count: 3, order: 2);
    await tester.pump(const Duration(milliseconds: 6500));
    expect(position.pixels, 0);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 600));
    expect(position.pixels, 252);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 10));
    expect(position.pixels, 252);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 6600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(position.pixels, 504);
    await tester.pumpWidget(const SizedBox());
  });
}
