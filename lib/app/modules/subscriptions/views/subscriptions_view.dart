import '../../../widgets/sanctuary_components.dart';
import 'package:church_app/app/core/theme/sanctuary_icons.dart';
import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:church_app/app/core/theme/typography.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/utils/website_checkout.dart';
import '../controllers/subscriptions_controller.dart';
import 'plans_sheet.dart';
import '../../../widgets/website_purchase_notice.dart';

class SubscriptionsView extends GetView<SubscriptionsController> {
  const SubscriptionsView({super.key});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Scaffold(
      backgroundColor: ThemeProvider.colors.input,
      appBar: AppBar(
        title: Text('Premium access', style: ThemeProvider.colors.heading()),
        backgroundColor: ThemeProvider.colors.background,
        elevation: 0,
        iconTheme: IconThemeData(color: ThemeProvider.colors.text),
      ),
      body: Obx(() {
        if (controller.isLoading.value || controller.error.value != null) {
          return Center(
            child: StateView(
              loading: controller.isLoading.value,
              error: controller.error.value,
              empty: true,
              content: const SizedBox.shrink(),
              retry: controller.checkCurrentStatus,
              title: 'No plans available',
              hint: 'Refresh to check for available plans.',
            ),
          );
        }

        // 🛡️ THE PROTECTION UI: If already premium, show Dashboard
        if (controller.isAlreadyPremium.value) {
          return _buildManageDashboard(context);
        }

        return _buildMobileAccessPanel(context);
      }),
    );
  }

  Widget _buildMobileAccessPanel(BuildContext context) {
    return ListView(
      padding: EdgeInsets.all(24),
      children: [
        Container(
          padding: EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: ThemeProvider.colors.input,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            children: [
              Icon(
                QuietIcons.sealCheck,
                size: 56,
                color: ThemeProvider.colors.primary,
              ),
              SizedBox(height: 16),
              Text(
                'Premium access',
                style: ThemeProvider.colors.heading(),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 12),
              const WebsitePurchaseNotice.membership(),
            ],
          ),
        ),
        SizedBox(height: 20),
        FilledButton(
          onPressed: () =>
              showPlansSheet(context, source: 'subscription_route'),
          child: Text('viewMembershipPlans'.tr),
        ),
        ListTile(
          leading: Icon(
            QuietIcons.arrowsClockwise,
            color: ThemeProvider.colors.primary,
          ),
          title: Text('Access follows your account'),
          subtitle: Text(
            'Refresh this page after signing in on another device.',
          ),
        ),
      ],
    );
  }

  // 🔥 NEW: The Dashboard for Premium Users
  Widget _buildManageDashboard(BuildContext context) {
    return Padding(
      padding: EdgeInsets.all(24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            QuietIcons.shieldCheck,
            size: 80,
            color: ThemeProvider.colors.primary,
          ),
          SizedBox(height: 20),
          Text(
            "You are a premium member!",
            style: ThemeProvider.colors.heading(),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 10),
          AppParagraph(
            "You have full access to all archived sermons and exclusive teachings.",
            style: ThemeProvider.colors.body().copyWith(
              color: ThemeProvider.colors.secondary,
            ),
          ),
          const SizedBox(height: 50),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton(
              onPressed: () =>
                  showPlansSheet(context, source: 'subscription_route'),
              style: OutlinedButton.styleFrom(
                foregroundColor: ThemeProvider.colors.primary,
                side: BorderSide(color: ThemeProvider.colors.primary),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                (nativeWebsiteCheckoutEnabled
                        ? 'extend'
                        : 'viewMembershipPlans')
                    .tr,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
