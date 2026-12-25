import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/theme/sanctuary.dart';
import '../../../core/utils/payment_return.dart';
import '../../../core/utils/website_checkout.dart';
import '../../../data/services/auth_service.dart';
import '../../../routes/app_routes.dart';
import '../../../widgets/return_to_app_button.dart';

/// Public handoff only: account information and payment details stay behind login.
class PaymentReturnView extends StatelessWidget {
  const PaymentReturnView({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Sanctuary.of(context);
    final result = PaymentCheckoutResult.fromParameters(Get.parameters);
    final signedIn =
        Get.isRegistered<AuthService>() &&
        Get.find<AuthService>().isLoggedIn.value;
    final destination = result?.route ?? Routes.PAYMENT_HISTORY;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 520),
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: colors.outline),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.open_in_new, size: 40, color: colors.goldText),
                  const SizedBox(height: 20),
                  Text(
                    'RETURN TO MISSION FOR NATION',
                    textAlign: TextAlign.center,
                    style: colors.heading(),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Open the app to check your payment and continue where you left off.',
                    textAlign: TextAlign.center,
                    style: colors.body(),
                  ),
                  const SizedBox(height: 24),
                  if (result != null)
                    ReturnToAppButton(
                      type: result.type,
                      reference: result.reference,
                      status: result.status,
                    ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Get.offAllNamed(
                      signedIn ? destination : signInRouteFor(destination),
                    ),
                    child: const Text('Continue on website'),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'If the app does not open, switch to Mission For Nation and refresh your library or payment history.',
                    textAlign: TextAlign.center,
                    style: colors.caption(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
