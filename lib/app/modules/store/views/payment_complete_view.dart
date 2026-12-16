import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/utils/website_checkout.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/entitlement_service.dart';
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
      final destination =
          const ['book', 'subscription', 'donation'].contains(type)
          ? paymentAccountRoute(type)
          : Routes.HOME;
      if (!auth.isLoggedIn.value) {
        auth.postSignInRoute = paymentSignInDestination(destination);
        Get.offAllNamed(signInRouteFor(destination));
        return;
      }
      if (type == 'book' && Get.isRegistered<StoreController>()) {
        unawaited(Get.find<StoreController>().fetchStoreData());
      }
      if (type == 'subscription') {
        unawaited(Get.find<EntitlementService>().refresh());
      }
      Get.offAllNamed(destination);
    });
  }

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}
