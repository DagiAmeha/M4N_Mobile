import 'package:church_app/app/core/theme/sanctuary_icons.dart';
import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:church_app/app/core/theme/typography.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../routes/app_routes.dart';
import '../controllers/auth_controller.dart';

class VerifyEmailView extends GetView<AuthController> {
  const VerifyEmailView({super.key});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Scaffold(
      backgroundColor: ThemeProvider.colors.background,
      appBar: AppBar(
        backgroundColor: ThemeProvider.colors.background,
        elevation: 0,
        title: Text('Verify email', style: ThemeProvider.colors.heading()),
        centerTitle: true,
      ),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: 24),
                    Icon(
                      QuietIcons.envelopeOpen,
                      size: 80,
                      color: ThemeProvider.colors.primary,
                    ),
                    SizedBox(height: 24),
                    Text(
                      'Check your inbox',
                      textAlign: TextAlign.center,
                      style: ThemeProvider.colors.heading(),
                    ),
                    SizedBox(height: 12),
                    AppParagraph(
                      'We sent a verification link to your email. Open the link, then come back and tap "I verified my email".',
                      style: ThemeProvider.colors.body().copyWith(
                        color: ThemeProvider.colors.secondary,
                      ),
                    ),
                    SizedBox(height: 10),
                    AppParagraph(
                      'If you cannot find it, check your spam folder.',
                      style: ThemeProvider.colors.bodySmall(),
                    ),
                    Spacer(),
                    Obx(
                      () => SizedBox(
                        height: 52,
                        child: ElevatedButton(
                          onPressed: controller.isLoading.value
                              ? null
                              : controller.verifyEmailAndContinue,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: ThemeProvider.colors.gold,
                            foregroundColor: ThemeProvider.colors.onGold,
                            shape: const StadiumBorder(),
                          ),
                          child: controller.isLoading.value
                              ? SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: ThemeProvider.colors.card,
                                  ),
                                )
                              : Text('I verified my email'),
                        ),
                      ),
                    ),
                    SizedBox(height: 12),
                    SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        onPressed: controller.sendVerificationEmail,
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: ThemeProvider.colors.primary),
                          shape: const StadiumBorder(),
                        ),
                        child: Text('Resend verification email'),
                      ),
                    ),
                    SizedBox(height: 12),
                    TextButton(
                      onPressed: controller.signOutToLogin,
                      child: Text('Back to sign in'),
                    ),
                    SizedBox(height: 6),
                    TextButton(
                      onPressed: () => Get.offAllNamed(Routes.SIGN_IN),
                      child: Text('Use a different account'),
                    ),
                    TextButton(
                      onPressed: () => Get.toNamed(Routes.deleteAccount),
                      child: const Text('Delete account'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
