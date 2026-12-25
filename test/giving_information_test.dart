import 'package:church_app/app/core/i18n/premium_strings.dart';
import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:church_app/app/modules/donations/open_giving.dart';
import 'package:church_app/app/modules/home/widgets/home_hero.dart';
import 'package:church_app/app/routes/app_routes.dart';
import 'package:church_app/app/widgets/website_purchase_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'bundled_fonts.dart';
import 'copy_website.dart';

void main() {
  testWidgets(
    'Give opens a readable information sheet and only copies the website',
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
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = call.arguments['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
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
        copied = null;
        await tester.pumpWidget(
          GetMaterialApp(
            translations: PremiumStrings(),
            locale: const Locale('en', 'US'),
            theme: Sanctuary(dark).theme,
            getPages: [
              GetPage(
                name: Routes.DONATIONS,
                page: () => const Scaffold(body: Text('Donation amount')),
              ),
            ],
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
        expect(find.text('Donation amount'), findsNothing);
        expect(find.byType(WebsitePurchaseNotice), findsOneWidget);
        expect(find.byType(BottomSheet), findsOneWidget);
        expect(copied, isNull);
        await tapWebsiteAddress(tester);
        expect(copied, 'mfni.church/portal');
        expect(find.text('Copied').hitTestable(), findsOneWidget);
        expect(launches, isEmpty);
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(seconds: 2));
        Get.back();
        await tester.pumpAndSettle();
        expect(find.text('Donation amount'), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    },
  );
}
