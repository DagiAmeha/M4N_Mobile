import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:church_app/app/modules/store/views/payment_result_view.dart';
import 'package:church_app/app/core/utils/payment_return.dart';
import 'package:church_app/app/data/services/payment_checkout_service.dart';

class _Checkout extends Fake implements PaymentCheckoutService {
  _Checkout(this.status);
  final String status;
  @override
  Future<PaymentCheckoutResult?> verify(String type, String reference) async =>
      PaymentCheckoutResult(type: type, reference: reference, status: status);
}

void main() {
  tearDown(() => Get.reset());
  for (final entry in {
    'success': 'Payment completed',
    'failed': 'Payment not confirmed',
    'pending': 'Awaiting confirmation',
  }.entries) {
    testWidgets('shows ${entry.key} and a sign-in path without a session', (
      tester,
    ) async {
      Get.put<PaymentCheckoutService>(_Checkout(entry.key));
      await tester.pumpWidget(
        GetMaterialApp(
          theme: Sanctuary(false).theme,
          initialRoute:
              '/payment-result?status=${entry.key}&type=book&reference=book-ref',
          getPages: [
            GetPage(
              name: '/payment-result',
              page: () => const PaymentResultView(),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
      expect(find.text('Sign in to my account'), findsOneWidget);
      expect(
        find.text('Return to app'),
        kIsWeb ? findsOneWidget : findsNothing,
      );
      if (entry.key == 'success') {
        expect(
          find.textContaining(
            kIsWeb
                ? 'Open My Library in the mobile app'
                : 'Your book is ready in My Library',
          ),
          findsOneWidget,
        );
      }
      expect(tester.takeException(), isNull);
    });
  }
}
