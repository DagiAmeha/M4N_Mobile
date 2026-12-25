import 'dart:io';
import 'dart:ui' as ui;
import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:church_app/app/core/branding.dart';
import 'package:church_app/app/data/services/auth_service.dart';
import 'package:church_app/app/modules/auth/controllers/auth_controller.dart';
import 'package:church_app/app/modules/auth/views/auth_page.dart';
import 'package:church_app/app/modules/auth/views/sign_in_view.dart';
import 'package:church_app/app/widgets/startup_splash.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'bundled_fonts.dart';

class _Session extends AuthService {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _Auth extends AuthController {
  List<String>? login, registration;
  @override
  Future<void> signIn(String email, String password) async =>
      login = [email, password];
  @override
  Future<void> signUp(
    String name,
    String email,
    String password,
    String confirmation,
    String phone,
  ) async {
    registration = [name, email, password, confirmation, phone];
  }
}

class _Routes extends NavigatorObserver {
  int pushes = 0;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => pushes++;
}

Future<void> _tap(WidgetTester tester, String text) async {
  final finder = find.text(text);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, int index, String value) async {
  final field = find.byType(TextField).at(index);
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
}

void main() {
  setUp(() {
    Get.testMode = true;
    Get.put<AuthService>(_Session());
    Get.put<AuthController>(_Auth());
  });
  tearDown(Get.reset);

  testWidgets(
    'auth tabs preserve drafts and route while calling the existing actions',
    (tester) async {
      final routes = _Routes();
      final auth = Get.find<AuthController>() as _Auth;
      await tester.pumpWidget(
        GetMaterialApp(navigatorObservers: [routes], home: const SignInView()),
      );
      await tester.pumpAndSettle();
      final initialPushes = routes.pushes;
      final initialRoute = Get.currentRoute;
      expect(find.byType(AppBar), findsNothing);
      final email = tester.widget<TextField>(find.byType(TextField).first);
      expect(email.keyboardType, TextInputType.emailAddress);
      expect(email.autofillHints, contains(AutofillHints.email));

      await _enter(tester, 0, 'login@example.org');
      await _enter(tester, 1, 'login-password');
      await _tap(tester, 'REGISTER');
      expect(find.text('FULL NAME'), findsOneWidget);
      for (final entry in [
        'Member',
        'new@example.org',
        '912345678',
        'new-password',
        'new-password',
      ].indexed) {
        await _enter(tester, entry.$1, entry.$2);
      }
      await _tap(tester, 'LOG IN');
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        'login@example.org',
      );
      await _tap(tester, 'Sign in');
      expect(auth.login, ['login@example.org', 'login-password']);
      await _tap(tester, 'REGISTER');
      expect(
        tester.widget<TextField>(find.byType(TextField).at(1)).controller!.text,
        'new@example.org',
      );
      await _tap(tester, 'Create account');
      expect(auth.registration, [
        'Member',
        'new@example.org',
        'new-password',
        'new-password',
        '912345678',
      ]);
      expect(Get.currentRoute, initialRoute);
      expect(routes.pushes, initialPushes);
      auth.isLoading.value = true;
      await tester.pump();
      final tab = tester.widget<TextButton>(
        find
            .ancestor(
              of: find.text('LOG IN'),
              matching: find.byType(TextButton),
            )
            .first,
      );
      expect(tab.onPressed, isNull);
      auth.isLoading.value = false;
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'auth and splash layouts support phone, desktop, and large text',
    (tester) async {
      final originalShadowSetting = debugDisableShadows;
      debugDisableShadows = false;
      addTearDown(() => debugDisableShadows = originalShadowSetting);
      await loadBundledFonts(tester);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(
        tester.binding.platformDispatcher.clearTextScaleFactorTestValue,
      );
      for (final size in [
        const Size(390, 844),
        const Size(320, 568),
        const Size(1440, 1000),
      ]) {
        tester.view.physicalSize = size;
        tester.binding.platformDispatcher.textScaleFactorTestValue =
            size.width == 320 ? 1.5 : 1;
        final boundary = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: GetMaterialApp(
              debugShowCheckedModeBanner: false,
              theme: const Sanctuary(false).theme,
              home: const AuthPage(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          Theme.of(tester.element(find.byType(Scaffold))).brightness,
          Brightness.dark,
        );
        expect(tester.takeException(), isNull);
        if (const bool.fromEnvironment('CAPTURE_AUTH')) {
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
              'build/design-review/auth-refined-${size.width.toInt()}.png',
            ).writeAsBytesSync(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
        await _tap(tester, 'REGISTER');
        await tester.ensureVisible(find.text('Create account'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
      tester.view.physicalSize = const Size(390, 844);
      final splashBoundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(key: splashBoundary, child: const StartupSplash()),
      );
      await tester.runAsync(
        () => precacheImage(
          const AssetImage(AppBrand.launchLogo),
          tester.element(find.byType(StartupSplash)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Navigator), findsNothing);
      expect(find.byType(Image), findsOneWidget);
      expect(tester.takeException(), isNull);
      if (const bool.fromEnvironment('CAPTURE_AUTH')) {
        await tester.runAsync(() async {
          final image =
              await (splashBoundary.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File(
            'build/design-review/splash-refined.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      debugDisableShadows = originalShadowSetting;
    },
  );
}
