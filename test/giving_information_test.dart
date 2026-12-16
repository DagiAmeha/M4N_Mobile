import 'package:church_app/app/core/i18n/premium_strings.dart';
import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:church_app/app/modules/donations/open_giving.dart';
import 'package:church_app/app/modules/home/widgets/home_hero.dart';
import 'package:church_app/app/widgets/website_purchase_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'bundled_fonts.dart';

void main() {
  testWidgets(
    'Give opens a readable information sheet without opening the website',
    (tester) async {
      await loadBundledFonts(tester);
      Get.testMode = true;
      addTearDown(Get.reset);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      tester.binding.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(
        tester.binding.platformDispatcher.clearTextScaleFactorTestValue,
      );
      const channel = MethodChannel('plugins.flutter.io/url_launcher');
      final launches = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        launches.add(call);
        return true;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );

      for (final dark in [false, true]) {
        await tester.pumpWidget(
          GetMaterialApp(
            translations: PremiumStrings(),
            locale: const Locale('en', 'US'),
            theme: Sanctuary(dark).theme,
            home: Scaffold(
              body: Builder(
                builder: (context) => HomeHero(
                  openMenu: () {},
                  give: () => openGivingPage(context: context),
                  watch: () {},
                  isLive: false,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.getCenter(find.byTooltip('Give')).dx,
          lessThan(tester.getCenter(find.byTooltip('Change appearance')).dx),
        );
        await tester.tap(find.byTooltip('Give'));
        await tester.pumpAndSettle();
        expect(find.byType(GivingInformationSheet), findsOneWidget);
        final information = find.text(
          'To support Mission For Nation, visit mfni.church/portal in a browser. Donations do not unlock app content.',
          findRichText: true,
        );
        await tester.ensureVisible(information);
        await tester.tap(information);
        await tester.pump();
        expect(launches, isEmpty);
        expect(find.byType(WebsitePurchaseNotice), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.text('Close'));
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
        expect(find.byType(GivingInformationSheet), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    },
  );
}
