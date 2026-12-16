import '../../../widgets/sanctuary_components.dart';
import 'package:church_app/app/core/theme/sanctuary_icons.dart';
import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:church_app/app/core/theme/typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../../../routes/app_routes.dart';
import '../../../data/services/auth_service.dart';
import '../controllers/subscriptions_controller.dart';
import 'plans_sheet.dart';

class WebSubscriptionView extends GetView<SubscriptionsController> {
  const WebSubscriptionView({super.key, this.initialPlanId});

  final String? initialPlanId;

  @override
  Widget build(BuildContext context) {
    final planId = initialPlanId;
    if (planId != null) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: PlansSheet(
                source: 'mobile_website_checkout',
                initialPlanId: planId,
                onClose: () => Get.offNamed(
                  Routes.SUBSCRIPTIONS,
                  preventDuplicates: false,
                ),
              ),
            ),
          ),
        ),
      );
    }
    Theme.of(context);
    final double width = context.width;
    final bool isSmallScreen = width < 900;

    return Scaffold(
      backgroundColor: ThemeProvider.colors.background,
      drawer: isSmallScreen ? Drawer(child: _buildSidebar(context)) : null,
      body: Row(
        children: [
          if (!isSmallScreen) _buildSidebar(context),
          Expanded(
            child: Column(
              children: [
                _buildWebHeader(context, isSmallScreen),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.all(40),
                      child: Obx(() {
                        if (controller.isLoading.value ||
                            controller.error.value != null ||
                            kIsWeb &&
                                !controller.isAlreadyPremium.value &&
                                controller.plans.isEmpty) {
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

                        if (controller.isAlreadyPremium.value) {
                          return _buildManageSubscriptionPanel();
                        }

                        return Column(
                          children: [
                            Text(
                              "Choose your plan",
                              style: ThemeProvider.colors.display(),
                            ),
                            SizedBox(height: 10),
                            Text(
                              "Unlock unlimited access to all archived sermons and teachings",
                              style: ThemeProvider.colors.body().copyWith(
                                color: ThemeProvider.colors.secondary,
                              ),
                            ),
                            SizedBox(height: 60),
                            if (controller.plans.isEmpty)
                              Text(
                                'No active plans found.',
                                style: ThemeProvider.colors.bodySmall(),
                              )
                            else
                              Wrap(
                                spacing: 30,
                                runSpacing: 30,
                                alignment: WrapAlignment.center,
                                children: controller.plans
                                    .map((plan) => _buildWebPlanCard(plan))
                                    .toList(),
                              ),
                          ],
                        );
                      }),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildManageSubscriptionPanel() {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: 760),
      child: Container(
        padding: EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: ThemeProvider.colors.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: ThemeProvider.colors.primary.withValues(alpha: 0.35),
          ),
        ),
        child: Column(
          children: [
            Icon(
              QuietIcons.medalFill,
              color: ThemeProvider.colors.primary,
              size: 56,
            ),
            SizedBox(height: 16),
            Text(
              'You are a premium member!',
              style: ThemeProvider.colors.display(),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 10),
            Text(
              'onePayment'.tr,
              style: ThemeProvider.colors
                  .body('onePayment'.tr)
                  .copyWith(color: ThemeProvider.colors.secondary),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: OutlinedButton(
                onPressed: controller.isLoading.value
                    ? null
                    : () => showPlansSheet(
                        Get.context!,
                        source: 'subscription_route',
                      ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: ThemeProvider.colors.primary),
                  foregroundColor: ThemeProvider.colors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text('extend'.tr),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWebHeader(BuildContext context, bool isSmallScreen) {
    final authService = Get.find<AuthService>();

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 40, vertical: 20),
      child: Row(
        children: [
          if (isSmallScreen)
            Builder(
              builder: (context) => IconButton(
                icon: Icon(QuietIcons.list, color: ThemeProvider.colors.text),
                onPressed: () => Scaffold.of(context).openDrawer(),
              ),
            ),
          Expanded(
            child: Text(
              'Premium membership',
              style: ThemeProvider.colors.heading(),
            ),
          ),
          Obx(() {
            final loggedIn = authService.isLoggedIn.value;

            if (!isSmallScreen) {
              return Row(
                children: [
                  if (!loggedIn)
                    TextButton(
                      onPressed: () => Get.toNamed(Routes.SIGN_UP),
                      child: Text(
                        'Register',
                        style: ThemeProvider.colors.label(),
                      ),
                    ),
                  SizedBox(width: 20),
                  ElevatedButton(
                    onPressed: () {
                      if (loggedIn) {
                        Get.toNamed(Routes.PROFILE);
                      } else {
                        Get.toNamed(Routes.SIGN_IN);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: loggedIn
                          ? ThemeProvider.colors.primary
                          : ThemeProvider.colors.primary,
                    ),
                    child: Text(
                      loggedIn ? 'Profile' : 'Login',
                      style: ThemeProvider.colors.label(),
                    ),
                  ),
                ],
              );
            }

            return IconButton(
              icon: Icon(
                loggedIn ? QuietIcons.user : QuietIcons.signIn,
                color: ThemeProvider.colors.text,
              ),
              onPressed: () {
                loggedIn
                    ? Get.toNamed(Routes.PROFILE)
                    : Get.toNamed(Routes.SIGN_IN);
              },
            );
          }),
        ],
      ),
    );
  }

  Widget _buildSidebar(BuildContext context) {
    return Container(
      width: 250,
      color: ThemeProvider.colors.card,
      child: Column(
        children: [
          SizedBox(height: 50),
          Image.asset('assets/images/MissionForNation.png', height: 80),
          SizedBox(height: 10),
          Text(
            'Mission For Nation',
            style: ThemeProvider.colors.label().copyWith(
              color: ThemeProvider.colors.primary,
            ),
          ),
          SizedBox(height: 50),
          _sidebarItem(
            QuietIcons.houseFill,
            'Home',
            false,
            () => _goToWebRoute(Routes.HOME),
          ),
          _sidebarItem(
            QuietIcons.medalFill,
            'Manage Subscription',
            true,
            () {},
          ),
        ],
      ),
    );
  }

  void _goToWebRoute(String route) {
    if (Get.currentRoute == route) return;
    Get.offNamed(route);
  }

  Widget _sidebarItem(
    IconData icon,
    String label,
    bool isActive,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          children: [
            Icon(
              icon,
              color: isActive
                  ? ThemeProvider.colors.text
                  : ThemeProvider.colors.secondary,
              size: 20,
            ),
            SizedBox(width: 20),
            Text(
              label,
              style: ThemeProvider.colors
                  .label(label)
                  .copyWith(
                    color: isActive
                        ? ThemeProvider.colors.text
                        : ThemeProvider.colors.secondary,
                  ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWebPlanCard(dynamic plan) {
    return Container(
      width: 350,
      padding: EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: ThemeProvider.colors.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: ThemeProvider.colors.primary.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          Text(plan.name, style: ThemeProvider.colors.subtitle(plan.name)),
          SizedBox(height: 20),
          Text(
            "${plan.price} ETB",
            style: ThemeProvider.colors
                .subtitle("${plan.price} ETB")
                .copyWith(color: ThemeProvider.colors.primary),
          ),
          Text(
            "/ ${plan.durationDays} days",
            style: ThemeProvider.colors.bodySmall(),
          ),
          Divider(height: 60, color: ThemeProvider.colors.secondary),
          AppParagraph(
            plan.description,
            style: ThemeProvider.colors.bodySmall(plan.description),
          ),
          SizedBox(height: 40),
          SizedBox(
            width: double.infinity,
            height: 55,
            child: ElevatedButton(
              onPressed: () => controller.subscribe(plan),
              style: ElevatedButton.styleFrom(
                backgroundColor: ThemeProvider.colors.gold,
                foregroundColor: ThemeProvider.colors.onPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text("Subscribe now"),
            ),
          ),
        ],
      ),
    );
  }
}
