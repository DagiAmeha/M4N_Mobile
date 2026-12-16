import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/utils/website_checkout.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/donations_repository.dart';
import '../../../routes/app_routes.dart';

class DonationController extends GetxController {
  final _repository = Get.find<DonationsRepository>();
  final _auth = Get.find<AuthService>();

  final amountController = TextEditingController();
  final messageController = TextEditingController();
  final selectedAmount = RxnInt();
  final isLoading = false.obs;
  final error = RxnString();

  // Keep the draft in this browser tab while the donor signs in.
  static ({String amount, String note, int? preset})? _draft;

  @override
  void onInit() {
    super.onInit();
    if (_draft case final draft?) {
      _draft = null;
      amountController.text = draft.amount;
      messageController.text = draft.note;
      selectedAmount.value = draft.preset;
    }
  }

  void selectAmount(int amount) {
    selectedAmount.value = amount;
    amountController.text = '$amount';
    error.value = null;
  }

  void editAmount(String _) {
    selectedAmount.value = null;
    error.value = null;
  }

  Future<void> startDonation() async {
    if (!kIsWeb || isLoading.value) return;
    final input = amountController.text.trim();
    final amount = double.tryParse(input);
    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(input) ||
        amount == null ||
        amount < 1 ||
        amount * 100 > 9007199254740991) {
      error.value = 'Enter at least 1 ETB with up to two decimal places.';
      return;
    }

    final note = messageController.text.trim();
    final uid = _auth.signedInUserId;
    if (uid == null) {
      _draft = (amount: input, note: note, preset: selectedAmount.value);
      Get.offNamed(signInRouteFor(Routes.DONATIONS));
      return;
    }

    error.value = null;
    isLoading.value = true;
    try {
      final checkout = await _repository.initializeDonation(
        uid: uid,
        amount: amount,
        message: note,
      );
      if (isClosed || _auth.signedInUserId != uid) return;
      if (await launchUrl(checkout, webOnlyWindowName: '_self')) return;
      if (!isClosed) error.value = 'Couldn’t open payment checkout. Try again.';
    } on DonationCheckoutException catch (failure) {
      if (!isClosed) error.value = failure.message;
    } catch (_) {
      if (!isClosed) error.value = 'Couldn’t start checkout. Try again.';
    } finally {
      if (!isClosed) isLoading.value = false;
    }
  }

  @override
  void onClose() {
    amountController.dispose();
    messageController.dispose();
    super.onClose();
  }
}
