import 'package:church_app/app/core/utils/website_checkout.dart';
import 'package:church_app/app/data/services/payment_checkout_service.dart';
import 'package:church_app/app/modules/store/views/payment_return_view.dart';
import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  tearDown(Get.reset);
  test(
    'a signed-out browser gets a public handoff while account pages require sign-in',
    () {
      const result =
          '/payment-result?type=book&reference=returned-ref&status=success';
      final web = Uri.parse(signedOutRouteFor(result, isWeb: true));
      expect(web.path, '/payment-return');
      expect(web.queryParameters, Uri.parse(result).queryParameters);
      final native = Uri.parse(signedOutRouteFor(result, isWeb: false));
      expect(native.path, '/sign-in');
      final next = Uri.parse(native.queryParameters['next']!);
      expect(next.path, '/payment-result');
      expect(next.queryParameters, Uri.parse(result).queryParameters);
      expect(
        Uri.parse(signedOutRouteFor('/payment-history', isWeb: true)).path,
        '/sign-in',
      );
      expect(
        Uri.parse(signedOutRouteFor('/profile', isWeb: true)).path,
        '/sign-in',
      );
      expect(
        signedOutRouteFor('https://untrusted.test', isWeb: true),
        '/sign-in',
      );
      expect(
        Uri.parse(
          signedOutRouteFor('/payment-result?status=success', isWeb: true),
        ).path,
        '/sign-in',
      );
    },
  );
  for (final type in ['book', 'donation']) {
    test('$type checkout is restricted to the website', () async {
      Uri? opened;
      LaunchMode? mode;
      final service = PaymentCheckoutService(
        launcher: (url, launchMode) async {
          opened = url;
          mode = launchMode;
          return true;
        },
      );
      final url = Uri.https('checkout.chapa.co', '/session-for-$type');
      if (kIsWeb) {
        await service.open(url, type: type);
        expect(opened, url);
        expect(mode, LaunchMode.platformDefault);
      } else {
        await expectLater(service.open(url, type: type), throwsStateError);
        expect(opened, isNull);
        expect(mode, isNull);
      }
    });
  }

  test(
    'browser launch failures and unsafe checkout URLs are reported',
    () async {
      var launches = 0;
      final service = PaymentCheckoutService(
        launcher: (_, _) async {
          launches++;
          return false;
        },
      );
      await expectLater(
        service.open(Uri.parse('https://checkout.chapa.co/pay'), type: 'book'),
        throwsStateError,
      );
      await expectLater(
        service.open(Uri.parse('javascript:alert(1)'), type: 'book'),
        throwsStateError,
      );
      await expectLater(
        service.open(
          Uri.parse('https://user:pass@checkout.chapa.co/pay'),
          type: 'book',
        ),
        throwsStateError,
      );
      expect(launches, kIsWeb ? 1 : 0);
    },
  );

  test(
    'Android return explicitly targets this app and preserves a safe result',
    () {
      final link = browserPaymentAppLink(
        'donation',
        reference: 'don-ref',
        status: 'pending',
        platform: TargetPlatform.android,
      );
      expect(link.scheme, 'intent');
      expect(link.host, 'app');
      expect(link.path, '/payment-complete');
      expect(link.fragment, contains('scheme=mfni;package=church.mfni.app;'));
      expect(link.queryParameters, {
        'type': 'donation',
        'reference': 'don-ref',
        'status': 'pending',
      });
      final fallback = RegExp(
        r'S.browser_fallback_url=([^;]+)',
      ).firstMatch(link.fragment)!.group(1)!;
      final fallbackUrl = Uri.parse(Uri.decodeComponent(fallback));
      expect(fallbackUrl.origin, Uri.parse(websitePortalUrl).origin);
      expect(Uri.parse(fallbackUrl.fragment).path, '/payment-return');
      final native = browserPaymentAppLink(
        'book',
        reference: 'ref-1',
        status: 'failed',
        platform: TargetPlatform.iOS,
      );
      expect(native.scheme, 'mfni');
      expect(native.path, '/payment-complete');
      expect(
        paymentSignInDestination(
          Uri(path: native.path, query: native.query).toString(),
        ),
        isNotNull,
      );
    },
  );

  testWidgets(
    'the public handoff reveals no result, reference, or account data',
    (tester) async {
      Get.testMode = true;
      await tester.pumpWidget(
        GetMaterialApp(
          theme: const Sanctuary(false).theme,
          initialRoute:
              '/payment-return?type=donation&reference=private-reference&status=success',
          getPages: [
            GetPage(
              name: '/payment-return',
              page: () => const PaymentReturnView(),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Return to app'), findsOneWidget);
      expect(find.text('Continue on website'), findsOneWidget);
      expect(find.text('Payment completed'), findsNothing);
      expect(find.textContaining('private-reference'), findsNothing);
      expect(find.text('Sign in to my account'), findsNothing);
    },
  );
}
