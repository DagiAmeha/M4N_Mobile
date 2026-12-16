// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:church_app/app/core/theme/typography.dart';
import 'package:church_app/app/data/services/auth_service.dart';
import 'package:church_app/app/modules/auth/controllers/auth_controller.dart';
import 'package:church_app/app/modules/auth/views/sign_in_view.dart';
import 'package:church_app/app/modules/auth/views/sign_up_view.dart';
import 'package:church_app/app/modules/auth/views/verify_email_view.dart';
import 'package:church_app/app/modules/auth/views/web_sign_in_view.dart';
import 'package:church_app/app/modules/auth/views/web_sign_up_view.dart';
import 'package:church_app/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'bundled_fonts.dart';

class _Session extends AuthService {
  @override
  // ignore: must_call_super
  void onInit() {}
}

void main() {
  testWidgets('startup failure has a recoverable error screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const InitErrorApp(error: 'test startup error'));

    expect(find.text('Startup error'), findsOneWidget);
    expect(
      find.text('Check the Firebase configuration for this build.'),
      findsOneWidget,
    );
  });

  test(
    'Ethiopic text selects the role fallback and adds two to line height',
    () {
      final theme = const Sanctuary(false);
      final latin = theme.heading('Teachings');
      final ethiopic = theme.heading('ትምህርቶች');
      final body = theme.body('እግዚአብሔር መልካም ነው።');
      expect(latin.fontFamily, 'Source Serif 4');
      expect(latin.height! * latin.fontSize!, closeTo(30, 0.001));
      expect(ethiopic.fontFamilyFallback, ['Noto Serif Ethiopic']);
      expect(ethiopic.height! * ethiopic.fontSize!, closeTo(32, 0.001));
      expect(body.fontFamilyFallback, ['Noto Sans Ethiopic']);
      expect(body.height! * body.fontSize!, closeTo(26, 0.001));
      expect(AppTextRole.quote.style().fontStyle, FontStyle.italic);
    },
  );

  testWidgets('the app clamps the system text scale to 100–150%', (
    tester,
  ) async {
    Get.testMode = true;
    addTearDown(Get.reset);
    addTearDown(
      tester.binding.platformDispatcher.clearTextScaleFactorTestValue,
    );
    Get.put<AuthService>(_Session());

    for (final (system, expected) in [(0.8, 1.0), (1.25, 1.25), (2.0, 1.5)]) {
      tester.binding.platformDispatcher.textScaleFactorTestValue = system;
      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();
      final context = tester.element(find.text('Sign in'));
      expect(MediaQuery.textScalerOf(context).scale(20), 20 * expected);
    }
  });

  testWidgets('account screens fit a compact viewport at 150%', (tester) async {
    await loadBundledFonts(tester);
    Get.testMode = true;
    addTearDown(Get.reset);
    Get.put<AuthService>(_Session());
    Get.put(AuthController());
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    tester.binding.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(
      tester.binding.platformDispatcher.clearTextScaleFactorTestValue,
    );

    for (final screen in [
      SignInView(),
      SignUpView(),
      const WebSignInView(),
      WebSignUpView(),
      const VerifyEmailView(),
    ]) {
      for (final dark in [false, true]) {
        final theme = Sanctuary(dark);
        await tester.pumpWidget(
          GetMaterialApp(theme: theme.theme, home: screen),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '${screen.runtimeType}');
        if (screen is SignUpView || screen is WebSignUpView) {
          final prefix = tester.widget<Text>(find.text('+251'));
          expect(prefix.style?.color, theme.text);
        }
        if (screen is SignInView || screen is WebSignInView) {
          expect(find.text('Forgot password?'), findsOneWidget);
          expect(find.text('Call'), findsNothing);
        }
        if (screen is VerifyEmailView) {
          final otherAccount = find.text('Use a different account');
          await tester.ensureVisible(otherAccount);
          await tester.pumpAndSettle();
          expect(otherAccount.hitTestable(), findsOneWidget);
        }
        await tester.pumpWidget(const SizedBox());
      }
    }
  });
}
