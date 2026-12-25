import 'dart:io';
import 'dart:ui' as ui;
import 'package:church_app/app/core/branding.dart';
import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:church_app/app/modules/auth/widgets/auth_brand_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'bundled_fonts.dart';

void main() {
  testWidgets('auth identity stays readable in both themes at 150% text size', (
    tester,
  ) async {
    await loadBundledFonts(tester);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    for (final dark in [false, true]) {
      for (final scale in [1.0, 1.5]) {
        tester.view.physicalSize = const Size(390, 600);
        final boundary = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            theme: Sanctuary(dark).theme,
            home: RepaintBoundary(
              key: boundary,
              child: Scaffold(
                body: MediaQuery(
                  data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                  child: const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: AuthBrandHeader(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.runAsync(
          () => precacheImage(
            const AssetImage(AppBrand.portrait),
            tester.element(find.byType(AuthBrandHeader)),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(AppBrand.leader), findsOneWidget);
        expect(find.text(AppBrand.ministry), findsOneWidget);
        expect(
          tester.widget<Text>(find.text(AppBrand.ministry)).style?.color,
          Colors.white,
        );
        expect(find.byType(ClipOval), findsOneWidget);
        expect(tester.takeException(), isNull);
        if (scale == 1 && const bool.fromEnvironment('CAPTURE_AUTH')) {
          await tester.runAsync(() async {
            final image =
                await (boundary.currentContext!.findRenderObject()!
                        as RenderRepaintBoundary)
                    .toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            Directory('build/design-review').createSync(recursive: true);
            File(
              'build/design-review/auth-header-${dark ? 'dark' : 'light'}.png',
            ).writeAsBytesSync(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
      }
    }
  });
}
