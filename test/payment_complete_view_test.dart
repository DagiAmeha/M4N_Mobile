import 'package:church_app/app/core/utils/website_checkout.dart';
import 'package:church_app/app/core/utils/payment_return.dart';
import 'package:church_app/app/data/services/payment_checkout_service.dart';
import 'package:church_app/app/data/services/auth_service.dart';
import 'package:church_app/app/routes/app_pages.dart';
import 'package:church_app/app/routes/app_routes.dart';
import 'package:church_app/app/widgets/startup_splash.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class _Session extends AuthService {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _Verifier extends Fake implements PaymentCheckoutService {
  final references = <String>[];
  @override
  Future<PaymentCheckoutResult?> verify(String type, String reference) async {
    references.add(reference);
    return PaymentCheckoutResult(
      type: type,
      reference: reference,
      status: 'failed',
    );
  }
}

void main() {
  for (final coldStart in [true, false]) {
    testWidgets(
      'payment app link handles ${coldStart ? 'cold start' : 'resume'}',
      (tester) async {
        Get.testMode = true;
        addTearDown(Get.reset);
        final session = Get.put<AuthService>(_Session());
        session.isLoggedIn.value = coldStart;
        final uri = paymentAppLink(
          'book',
        ).replace(queryParameters: {'type': 'book', 'status': 'success'});
        if (coldStart) {
          tester.platformDispatcher.defaultRouteNameTestValue = uri.toString();
          addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
          await tester.pumpWidget(const StartupSplash());
          await tester.pump();
        }
        await tester.pumpWidget(
          GetMaterialApp(
            initialRoute: Routes.HOME,
            getPages: [
              AppPages.routes.singleWhere(
                (page) => page.name == Routes.PAYMENT_COMPLETE,
              ),
              GetPage(
                name: Routes.HOME,
                page: () => const Scaffold(body: Text('Home')),
              ),
              GetPage(
                name: Routes.STORE,
                page: () => Scaffold(
                  body: Text('Library ${Get.parameters['library']}'),
                ),
              ),
              GetPage(
                name: Routes.SIGN_IN,
                page: () => const Scaffold(body: Text('Sign in')),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();
        if (coldStart) {
          expect(find.text('Library 1'), findsOneWidget);
        } else {
          await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
            SystemChannels.navigation.name,
            SystemChannels.navigation.codec.encodeMethodCall(
              MethodCall('pushRouteInformation', {'location': uri.toString()}),
            ),
            (_) {},
          );
          await tester.pumpAndSettle();
          expect(find.text('Sign in'), findsOneWidget);
          expect(session.postSignInRoute, '/store?library=1');
          expect(find.text('Library 1'), findsNothing);
        }
      },
    );
  }

  for (final coldStart in [true, false]) {
    testWidgets(
      'old browser app link ${coldStart ? 'cold-starts' : 'resumes'} into the library without payment verification',
      (tester) async {
        Get.testMode = true;
        addTearDown(Get.reset);
        final session = Get.put<AuthService>(_Session());
        session.isLoggedIn.value = true;
        final verifier =
            Get.put<PaymentCheckoutService>(_Verifier()) as _Verifier;
        final link = paymentAppSchemeLink(
          'book',
          reference: 'returned-ref',
          status: 'success',
        );
        if (coldStart) {
          tester.platformDispatcher.defaultRouteNameTestValue = link.toString();
          addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
        }
        await tester.pumpWidget(
          GetMaterialApp(
            initialRoute: Routes.HOME,
            getPages: [
              AppPages.routes.singleWhere(
                (page) => page.name == Routes.PAYMENT_COMPLETE,
              ),
              AppPages.routes.singleWhere(
                (page) => page.name == Routes.PAYMENT_RESULT,
              ),
              GetPage(
                name: Routes.HOME,
                page: () => const Scaffold(body: Text('Home')),
              ),
              GetPage(
                name: Routes.STORE,
                page: () => const Scaffold(body: Text('My library')),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();
        if (!coldStart) {
          await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
            SystemChannels.navigation.name,
            SystemChannels.navigation.codec.encodeMethodCall(
              MethodCall('pushRouteInformation', {'location': link.toString()}),
            ),
            (_) {},
          );
          await tester.pumpAndSettle();
        }
        expect(verifier.references, isEmpty);
        expect(find.text('Payment not confirmed'), findsNothing);
        expect(find.text('Payment completed'), findsNothing);
        expect(find.text('My library'), findsOneWidget);
      },
    );
  }
}
