import 'package:church_app/app/data/models/sermon_model.dart';
import 'package:church_app/app/data/services/auth_service.dart';
import 'package:church_app/app/data/services/donations_repository.dart';
import 'package:church_app/app/data/services/payment_checkout_service.dart';
import 'package:church_app/app/modules/donations/controllers/donation_controller.dart';
import 'package:church_app/app/routes/app_pages.dart';
import 'package:church_app/app/routes/app_routes.dart';
import 'package:church_app/app/widgets/lock_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:church_app/app/modules/donations/views/donation_view.dart';

class _Session extends AuthService {
  @override
  // ignore: must_call_super
  void onInit() {}
  @override
  String? get signedInUserId => isLoggedIn.value ? 'donor-1' : null;
}

class _Donations extends DonationsRepository {
  @override
  // ignore: must_call_super
  void onInit() {}
  int requests = 0;
  String? owner;
  double? amount;
  @override
  Future<Uri> initializeDonation({
    required String uid,
    required double amount,
    required String message,
  }) async {
    requests++;
    owner = uid;
    this.amount = amount;
    return Uri.https('checkout.chapa.co', '/donation-checkout');
  }
}

class _Checkout extends Fake implements PaymentCheckoutService {
  Uri? url;
  String? type;
  @override
  Future<void> open(Uri url, {required String type}) async {
    this.url = url;
    this.type = type;
  }
}

void main() {
  setUp(() {
    Get.testMode = true;
  });
  tearDown(Get.reset);

  test('all account and content routes require sign-in', () {
    final auth = Get.put<AuthService>(_Session());
    for (final page in AppPages.routes.where(
      (page) => !const {
        Routes.SIGN_IN,
        Routes.SIGN_UP,
        Routes.VERIFY_EMAIL,
        Routes.deleteAccount,
        Routes.PAYMENT_RETURN,
      }.contains(page.name),
    )) {
      final guard = page.middlewares!.whereType<AuthGuard>().single;
      expect(
        guard.redirect(page.name)?.name,
        startsWith(Routes.SIGN_IN),
        reason: page.name,
      );
      auth.isLoggedIn.value = true;
      expect(guard.redirect(page.name), isNull);
      auth.isLoggedIn.value = false;
    }
  });

  testWidgets('a signed-out payment return keeps its result through sign-in', (
    tester,
  ) async {
    Get.put<AuthService>(_Session());
    final resultPage = AppPages.routes.singleWhere(
      (page) => page.name == Routes.PAYMENT_RESULT,
    );
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute:
            '/payment-result?type=book&reference=book-ref&status=pending',
        getPages: [
          resultPage,
          if (kIsWeb)
            AppPages.routes.singleWhere(
              (page) => page.name == Routes.PAYMENT_RETURN,
            ),
          GetPage(
            name: Routes.SIGN_IN,
            page: () => const Scaffold(body: Text('Sign in first')),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text(kIsWeb ? 'Return to Mission For Nation' : 'Sign in first'),
      findsOneWidget,
    );
    expect(find.text('Awaiting confirmation'), findsNothing);
    final next = Uri.parse(Get.find<AuthService>().postSignInRoute!);
    expect(next.path, Routes.PAYMENT_RESULT);
    expect(next.queryParameters['reference'], 'book-ref');
  });

  test(
    'teachings have no membership lock, and coming-soon stays unavailable',
    () {
      SermonModel teaching({bool soon = false}) => SermonModel(
        id: 'sermon-1',
        title: 'Teaching',
        pastorName: 'Pastor',
        rawDate: '',
        imageUrl: '',
        slug: '',
        isPremium: true,
        comingSoon: soon,
      );
      expect(contentAccess(teaching()), ContentAccess.free);
      expect(contentAccess(teaching(soon: true)), ContentAccess.soon);
    },
  );

  test('old native payment links return to the library or history', () {
    if (kIsWeb) return;
    final guard = MobilePaymentRouteGuard();
    expect(
      guard.redirect('/payment-complete?type=book')?.name,
      '${Routes.STORE}?library=1',
    );
    expect(
      guard.redirect('/payment-result?type=donation')?.name,
      Routes.PAYMENT_HISTORY,
    );
  });

  testWidgets(
    'native giving displays instructions and refuses checkout even when called directly',
    (tester) async {
      final auth = Get.put<AuthService>(_Session());
      auth.isLoggedIn.value = true;
      final donations =
          Get.put<DonationsRepository>(_Donations()) as _Donations;
      final checkout =
          Get.put<PaymentCheckoutService>(_Checkout()) as _Checkout;
      final controller = Get.put(DonationController());
      await tester.pumpWidget(
        GetMaterialApp(
          home: const DonationView(),
          getPages: [
            GetPage(
              name: Routes.PAYMENT_RESULT,
              page: () => const Scaffold(body: Text('Returned from Chapa')),
            ),
          ],
        ),
      );
      controller.amountController.text = '0';
      await controller.startDonation();
      expect(donations.requests, 0);
      controller.selectAmount(500);
      await controller.startDonation();
      await tester.pumpAndSettle();
      if (kIsWeb) {
        expect(donations.owner, 'donor-1');
        expect(donations.amount, 500);
        expect(donations.requests, 1);
        expect(checkout.type, 'donation');
      } else {
        expect(donations.requests, 0);
        expect(checkout.url, isNull);
        expect(find.text('Select gift amount'), findsNothing);
        expect(find.text('Give securely'), findsNothing);
      }
      expect(find.text('Returned from Chapa'), findsNothing);
      expect(
        find.text(
          'Donations support our ministry and do not unlock app content.',
        ),
        findsNothing,
      );
      expect(controller.isLoading.value, isFalse);
    },
  );
}
