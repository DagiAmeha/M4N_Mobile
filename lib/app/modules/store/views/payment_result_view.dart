import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/sanctuary.dart';
import '../../../core/theme/typography.dart';
import '../../../core/utils/website_checkout.dart';
import '../../../data/services/auth_service.dart';
import '../../../core/utils/payment_return.dart';
import '../../../data/services/payment_checkout_service.dart';
import '../../profile/controllers/payment_history_controller.dart';
import '../../profile/controllers/profile_controller.dart';
import '../controllers/store_controller.dart';
import '../../../routes/app_routes.dart';
import '../../../widgets/return_to_app_button.dart';
import '../../../core/branding.dart';

class PaymentResultView extends StatefulWidget {
  const PaymentResultView({super.key});

  @override
  State<PaymentResultView> createState() => _PaymentResultViewState();
}

class _PaymentResultViewState extends State<PaymentResultView> {
  bool _refreshing = false;
  String? _error;
  String? _checkedStatus;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb &&
        PaymentCheckoutResult.fromParameters(Get.parameters) != null) {
      _checkPayment();
    } else {
      _refreshAccess();
    }
  }

  Future<void> _refreshAccess() async {
    if (!mounted) return;
    setState(() => _refreshing = true);
    try {
      await Future.wait([
        if (Get.isRegistered<StoreController>())
          Get.find<StoreController>().fetchStoreData(),
        if (Get.isRegistered<ProfileController>())
          Get.find<ProfileController>().fetchProfileData(),
        if (Get.isRegistered<PaymentHistoryController>())
          Get.find<PaymentHistoryController>().fetchHistory(),
      ]);
    } catch (_) {
      if (mounted) {
        _error = 'Unable to refresh your account. Check payment history.';
      }
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _checkPayment() async {
    final reference = Get.parameters['reference'];
    final type = Get.parameters['type'];
    if (!validPaymentReference(reference) ||
        !['book', 'donation'].contains(type)) {
      await _refreshAccess();
      return;
    }
    if (_refreshing) return;
    setState(() {
      _refreshing = true;
      _error = null;
    });
    try {
      if (kIsWeb) {
        final opened = await launchUrl(
          paymentVerificationUri(type!, reference!),
          webOnlyWindowName: '_self',
        );
        if (!opened) throw StateError('Could not open verification');
      } else {
        final result = await usePaymentCheckout().verify(type!, reference!);
        if (!mounted) return;
        if (result == null) throw StateError('Verification unavailable');
        if (mounted) setState(() => _checkedStatus = result.status);
        await _refreshAccess();
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Unable to check right now. Please check your account history.',
        );
      }
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  void _returnToAccount() =>
      Get.offAllNamed(paymentAccountRoute(Get.parameters['type']));

  @override
  Widget build(BuildContext context) {
    final colors = Sanctuary.of(context);
    final nativeReturn =
        !kIsWeb && PaymentCheckoutResult.fromParameters(Get.parameters) != null;
    final status =
        _checkedStatus ?? (nativeReturn ? 'pending' : Get.parameters['status']);
    final validResult =
        const ['book', 'donation'].contains(Get.parameters['type']) &&
        const ['success', 'failed', 'pending'].contains(status) &&
        validPaymentReference(Get.parameters['reference']);
    final success = validResult && status == 'success';
    final failed = validResult && status == 'failed';
    final type = Get.parameters['type'];
    final canOpenApp = kIsWeb && validResult;
    final signedIn =
        Get.isRegistered<AuthService>() &&
        Get.find<AuthService>().isLoggedIn.value;
    final title = !validResult
        ? 'No payment selected'
        : success
        ? 'Payment completed'
        : failed
        ? 'Payment not confirmed'
        : 'Awaiting confirmation';
    final message = !validResult
        ? 'Open payment history to see your completed book purchases and donations.'
        : success
        ? switch (type) {
            'book' =>
              kIsWeb
                  ? 'Open My Library in the mobile app using the account you paid with. You can read your book there and download it for offline reading.'
                  : 'Your book is ready in My Library. You can read it there or download it for offline reading.',
            'donation' =>
              'Thank you for supporting our ministry. Your donation is in Payment history.',
            _ => 'Thank you. You can view the payment in your account history.',
          }
        : failed
        ? 'We could not confirm this payment. If money was deducted, check your history before trying again.'
        : 'Your payment has not been confirmed yet. Check your account in a moment and avoid paying again while it is pending.';
    final accountRoute = type == 'book' && kIsWeb
        ? Routes.PAYMENT_HISTORY
        : paymentAccountRoute(type);
    final destination = signedIn ? accountRoute : signInRouteFor(accountRoute);
    final accountLabel = !signedIn
        ? 'Sign in to my account'
        : type == 'book' && !kIsWeb
        ? 'Open my library'
        : 'View payment history';
    return PopScope(
      canPop: kIsWeb,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !kIsWeb) _returnToAccount();
      },
      child: Scaffold(
        backgroundColor: colors.background,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 520),
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: colors.card,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: colors.outline),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      AppBrand.ministry,
                      style: colors.label().copyWith(color: colors.secondary),
                    ),
                    const SizedBox(height: 28),
                    CircleAvatar(
                      radius: 36,
                      backgroundColor: colors.input,
                      child: Icon(
                        success
                            ? Icons.check_circle_outline
                            : failed
                            ? Icons.error_outline
                            : Icons.schedule,
                        size: 40,
                        color: colors.goldText,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: colors.display(title),
                    ),
                    const SizedBox(height: 16),
                    AppParagraph(
                      message,
                      style: colors
                          .body(message)
                          .copyWith(color: colors.secondary),
                    ),
                    const SizedBox(height: 28),
                    if (canOpenApp)
                      ReturnToAppButton(
                        type: type!,
                        reference: Get.parameters['reference']!,
                        status: status!,
                      ),
                    if (canOpenApp)
                      TextButton(
                        onPressed: () => Get.offAllNamed(destination),
                        child: Text(accountLabel),
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () => Get.offAllNamed(destination),
                          style: FilledButton.styleFrom(
                            backgroundColor: colors.gold,
                            foregroundColor: colors.onGold,
                            padding: const EdgeInsets.all(18),
                          ),
                          child: Text(accountLabel),
                        ),
                      ),
                    if (validResult && !success)
                      TextButton(
                        onPressed: _refreshing ? null : _checkPayment,
                        child: Text(
                          _refreshing
                              ? 'Refreshing account…'
                              : 'Check payment status',
                        ),
                      ),
                    if (_error != null)
                      AppParagraph(
                        _error!,
                        style: colors
                            .body(_error!)
                            .copyWith(color: colors.secondary),
                      ),
                    if (!canOpenApp)
                      TextButton(
                        onPressed: () => Get.offAllNamed(
                          signedIn ? Routes.HOME : Routes.SIGN_IN,
                        ),
                        child: const Text('Return home'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
