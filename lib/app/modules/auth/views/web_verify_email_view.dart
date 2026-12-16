import 'package:church_app/app/core/theme/sanctuary_icons.dart';
import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../routes/app_routes.dart';
import '../controllers/auth_controller.dart';

class WebVerifyEmailView extends GetView<AuthController> {
  const WebVerifyEmailView({super.key});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Scaffold(
      backgroundColor: ThemeProvider.colors.background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth > 900;
          return Row(
            children: [
              if (isWide)
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        colors: [
                          ThemeProvider.colors.card,
                          ThemeProvider.colors.background,
                        ],
                        center: Alignment.center,
                        radius: 0.8,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Image.asset(
                          'assets/images/MissionForNation.png',
                          height: 170,
                        ),
                        SizedBox(height: 24),
                        Text(
                          'Mission For Nation',
                          style: ThemeProvider.colors.display().copyWith(
                            color: ThemeProvider.colors.primary,
                          ),
                        ),
                        SizedBox(height: 12),
                        Text(
                          'Verify your email to continue',
                          style: ThemeProvider.colors.bodySmall(),
                        ),
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: Center(
                  child: Container(
                    width: 520,
                    padding: EdgeInsets.all(36),
                    decoration: BoxDecoration(
                      color: ThemeProvider.colors.card,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: ThemeProvider.colors.secondary),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Icon(
                          QuietIcons.envelopeOpen,
                          color: ThemeProvider.colors.primary,
                          size: 70,
                        ),
                        SizedBox(height: 18),
                        Text(
                          'Check your inbox',
                          textAlign: TextAlign.center,
                          style: ThemeProvider.colors.display(),
                        ),
                        SizedBox(height: 12),
                        Text(
                          'We sent a verification link to your email. Open the link, then click the button below.',
                          textAlign: TextAlign.center,
                          style: ThemeProvider.colors.body().copyWith(
                            color: ThemeProvider.colors.secondary,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'If you cannot find it, check your spam folder.',
                          textAlign: TextAlign.center,
                          style: ThemeProvider.colors.bodySmall(),
                        ),
                        SizedBox(height: 24),
                        Obx(
                          () => SizedBox(
                            height: 50,
                            child: ElevatedButton(
                              onPressed: controller.isLoading.value
                                  ? null
                                  : controller.verifyEmailAndContinue,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: ThemeProvider.colors.gold,
                                foregroundColor: ThemeProvider.colors.onPrimary,
                                shape: const StadiumBorder(),
                              ),
                              child: controller.isLoading.value
                                  ? SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: ThemeProvider.colors.text,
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
                              side: BorderSide(
                                color: ThemeProvider.colors.primary,
                              ),
                              foregroundColor: ThemeProvider.colors.primary,
                              shape: const StadiumBorder(),
                            ),
                            child: Text('Resend verification email'),
                          ),
                        ),
                        SizedBox(height: 8),
                        TextButton(
                          onPressed: controller.signOutToLogin,
                          child: Text(
                            'Back to sign in',
                            style: ThemeProvider.colors.label().copyWith(
                              color: ThemeProvider.colors.secondary,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => Get.offAllNamed(Routes.SIGN_IN),
                          child: Text(
                            'Use a different account',
                            style: ThemeProvider.colors.label().copyWith(
                              color: ThemeProvider.colors.secondary,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => Get.toNamed(Routes.deleteAccount),
                          child: const Text('Delete account'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
