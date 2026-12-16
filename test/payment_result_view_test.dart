import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:church_app/app/modules/store/views/payment_result_view.dart';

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
      await tester.pumpWidget(
        GetMaterialApp(
          theme: Sanctuary(false).theme,
          initialRoute: '/payment-result?status=${entry.key}&type=book',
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
        find.text('Open in app'),
        kIsWeb && entry.key == 'success' ? findsOneWidget : findsNothing,
      );
      if (entry.key == 'success') {
        expect(
          find.textContaining('Open My Library in the mobile app'),
          findsOneWidget,
        );
      }
      expect(tester.takeException(), isNull);
    });
  }
}
