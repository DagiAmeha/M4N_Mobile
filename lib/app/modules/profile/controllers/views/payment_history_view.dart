import 'package:church_app/app/core/theme/sanctuary_icons.dart';
import '../../../../widgets/sanctuary_components.dart';
import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../../data/models/payment_history_model.dart';
import '../payment_history_controller.dart';

class PaymentHistoryView extends GetView<PaymentHistoryController> {
  const PaymentHistoryView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => ScreenScaffold(
        'Payment history',
        refresh: controller.fetchHistory,
        children: [
          StateView(
            loading: controller.isLoading.value,
            error: controller.error.value,
            empty:
                controller.purchases.isEmpty &&
                controller.donations.isEmpty &&
                controller.subscriptions.isEmpty,
            retry: controller.fetchHistory,
            title: 'No transactions yet',
            hint:
                'Completed book purchases, gifts, and subscriptions will appear here.',
            hintTextAlign: TextAlign.center,
            hintAlignment: Alignment.topCenter,
            content: Column(
              children: [
                if (controller.purchases.isNotEmpty)
                  _sectionHeader('Book purchases'),
                ...controller.purchases.map(_buildPurchaseCard),
                if (controller.donations.isNotEmpty)
                  _sectionHeader('Ministry gifts'),
                ...controller.donations.map(_buildDonationCard),
                if (controller.subscriptions.isNotEmpty)
                  _sectionHeader('Subscriptions'),
                ...controller.subscriptions.map(_buildSubscriptionCard),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title) => Padding(
    padding: EdgeInsets.only(bottom: 12),
    child: Text(
      title,
      style: ThemeProvider.colors
          .title(title)
          .copyWith(color: ThemeProvider.colors.secondary),
    ),
  );

  Widget _buildPurchaseCard(BookPurchase purchase) {
    return _baseCard(
      title: purchase.bookTitle,
      subtitle: _paymentDate(purchase.date, purchase.status),
      trailing: "${purchase.amount} ETB",
      icon: QuietIcons.bookOpen,
      color: ThemeProvider.colors.primary,
    );
  }

  Widget _buildDonationCard(DonationHistory donation) {
    return _baseCard(
      title: "Ministry donation",
      subtitle: DateFormat('MMM dd, yyyy').format(donation.date),
      trailing: "${donation.amount} ${donation.currency}",
      icon: QuietIcons.heartFill,
      color: ThemeProvider.colors.primary,
    );
  }

  Widget _buildSubscriptionCard(SubscriptionPayment payment) => _baseCard(
    title: payment.planName,
    subtitle: _paymentDate(payment.date, payment.status),
    trailing: '${payment.amount} ${payment.currency}',
    icon: QuietIcons.medal,
    color: ThemeProvider.colors.primary,
  );

  String _paymentDate(DateTime date, String? status) {
    final formatted = DateFormat('MMM dd, yyyy').format(date);
    return status == 'duplicate'
        ? '$formatted · ${'paymentNeedsReview'.tr}'
        : formatted;
  }

  Widget _baseCard({
    required String title,
    required String subtitle,
    required String trailing,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      margin: EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ThemeProvider.colors.card,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: ThemeProvider.colors.text.withValues(alpha: 0.03),
            blurRadius: 10,
          ),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.1),
            child: Icon(icon, color: color, size: 20),
          ),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: ThemeProvider.colors.subtitle(title)),
                Text(subtitle, style: ThemeProvider.colors.caption(subtitle)),
              ],
            ),
          ),
          Text(
            trailing,
            style: ThemeProvider.colors
                .label(trailing)
                .copyWith(color: ThemeProvider.colors.primary),
          ),
        ],
      ),
    );
  }
}
