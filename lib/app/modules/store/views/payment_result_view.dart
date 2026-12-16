import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:url_launcher/link.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/sanctuary.dart';
import '../../../core/theme/typography.dart';
import '../../../core/utils/website_checkout.dart';
import '../../../data/api_constants.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/entitlement_service.dart';
import '../../../routes/app_routes.dart';

class PaymentResultView extends StatefulWidget {
  const PaymentResultView({super.key});

  @override
  State<PaymentResultView> createState() => _PaymentResultViewState();
}

class _PaymentResultViewState extends State<PaymentResultView> {
  bool _refreshing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refreshAccess();
  }

  Future<void> _refreshAccess() async {
    if (!Get.isRegistered<EntitlementService>()) return;
    setState(() => _refreshing = true);
    try {
      await Get.find<EntitlementService>().refresh();
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _checkPayment() async {
    final reference = Get.parameters['reference'];
    final type = Get.parameters['type'];
    if (reference == null ||
        reference.isEmpty ||
        !['book', 'subscription', 'donation'].contains(type)) {
      await _refreshAccess();
      return;
    }
    final base = ApiConstants.baseUrl.replaceFirst(RegExp(r'/+$'), '');
    final path = type == 'donation'
        ? '/donations/verify/'
        : '/payments/$type/verify/';
    try {
      final opened = await launchUrl(
        Uri.parse('$base$path${Uri.encodeComponent(reference)}'),
        webOnlyWindowName: '_self',
      );
      if (!opened) throw StateError('Could not open verification');
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Unable to check right now. Please check your account history.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Sanctuary.of(context);
    final status = Get.parameters['status'];
    final success = status == 'success';
    final failed = status == 'failed';
    final type = Get.parameters['type'];
    final canOpenApp =
        kIsWeb &&
        success &&
        const ['book', 'subscription', 'donation'].contains(type);
    final openBookInApp = canOpenApp && type == 'book';
    final signedIn =
        Get.isRegistered<AuthService>() &&
        Get.find<AuthService>().isLoggedIn.value;
    final title = success
        ? 'Payment completed'
        : failed
        ? 'Payment not confirmed'
        : 'Awaiting confirmation';
    final message = success
        ? switch (type) {
            'book' =>
              'Open My Library in the mobile app using the account you paid with. You can read your book there and download it for offline reading.',
            'subscription' =>
              'Your membership is available on the website and in the mobile app. Use the same account on both.',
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
        : type == 'subscription'
        ? 'View my membership'
        : 'View payment history';
    return Scaffold(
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
                    'Mission For Nation',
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
                  if (openBookInApp)
                    Link(
                      uri: paymentAppLink('book'),
                      builder: (context, followLink) => SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: followLink,
                          child: const Text('Open in app'),
                        ),
                      ),
                    ),
                  if (openBookInApp)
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
                  if (canOpenApp && !openBookInApp)
                    Link(
                      uri: paymentAppLink(type!),
                      builder: (context, followLink) => OutlinedButton(
                        onPressed: followLink,
                        child: const Text('Open in app'),
                      ),
                    ),
                  if (!success)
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
    );
  }
}
