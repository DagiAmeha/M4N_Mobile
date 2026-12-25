import 'package:get/get.dart';
import 'package:flutter/foundation.dart';
import '../controllers/donation_controller.dart';
import '../../../data/services/donations_repository.dart';

class DonationBinding extends Bindings {
  @override
  void dependencies() {
    if (!kIsWeb) return;
    Get.lazyPut<DonationsRepository>(() => DonationsRepository());
    Get.lazyPut<DonationController>(() => DonationController());
  }
}
