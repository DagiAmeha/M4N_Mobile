import 'package:get/get.dart';
import '../../../data/models/payment_history_model.dart';
import '../../../data/services/profile_repository.dart';

class PaymentHistoryController extends GetxController {
  final repository = Get.find<ProfileRepository>();

  var isLoading = true.obs;
  var purchases = <BookPurchase>[].obs;
  var donations = <DonationHistory>[].obs;
  final subscriptions = <SubscriptionPayment>[].obs;

  @override
  void onInit() {
    super.onInit();
    fetchHistory();
  }

  final error = RxnString();
  Future<void> fetchHistory() async {
    error.value = null;
    isLoading(true);
    try {
      final history = await repository.getPaymentHistory();
      if (history == null) throw StateError('History unavailable');
      {
        final sortedPurchases = List<BookPurchase>.from(history.purchases)
          ..sort((a, b) => b.date.compareTo(a.date));
        final sortedDonations = List<DonationHistory>.from(history.donations)
          ..sort((a, b) => b.date.compareTo(a.date));

        purchases.assignAll(sortedPurchases);
        donations.assignAll(sortedDonations);
        subscriptions.assignAll(
          List<SubscriptionPayment>.of(history.subscriptions)
            ..sort((a, b) => b.date.compareTo(a.date)),
        );
      }
    } catch (_) {
      error.value = 'Unable to load payment history.';
    } finally {
      isLoading(false);
    }
  }
}
