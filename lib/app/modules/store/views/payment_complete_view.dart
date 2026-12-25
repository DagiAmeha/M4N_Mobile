import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/utils/website_checkout.dart';
import '../../../core/utils/payment_return.dart';
import '../../../data/services/auth_service.dart';
import '../../../routes/app_routes.dart';
import '../controllers/store_controller.dart';

class PaymentCompleteView extends StatefulWidget {
  const PaymentCompleteView({super.key, this.type});

  final String? type;

  @override
  State<PaymentCompleteView> createState() => _PaymentCompleteViewState();
}

class _PaymentCompleteViewState extends State<PaymentCompleteView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = Get.find<AuthService>();
      final type = widget.type;
      final result = PaymentCheckoutResult.fromParameters(Get.parameters);
      final destination =
          result?.route ??
          (const ['book', 'donation'].contains(type)
              ? paymentAccountRoute(type)
              : Routes.HOME);
      if (!auth.isLoggedIn.value) {
        auth.postSignInRoute = paymentSignInDestination(destination);
        Get.offAllNamed(signInRouteFor(destination));
        return;
      }
      if (type == 'book' && Get.isRegistered<StoreController>()) {
        unawaited(Get.find<StoreController>().fetchStoreData());
      }
      Get.offAllNamed(destination);
    });
  }

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}
