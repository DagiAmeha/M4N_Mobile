import 'package:church_app/app/core/theme/sanctuary_icons.dart';
import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../routes/app_routes.dart';
import '../controllers/auth_controller.dart';
import '../widgets/account_fields.dart';
import '../widgets/privacy_policy_link.dart';

class WebSignUpView extends GetView<AuthController> {
  WebSignUpView({super.key});

  final userCtrl = TextEditingController();
  final emailCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  final confirmPassCtrl = TextEditingController();
  final obscurePassword = true.obs;
  final obscureConfirmPassword = true.obs;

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
              if (isWide) Expanded(child: _BrandPanel()),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Container(
                      constraints: BoxConstraints(maxWidth: 530),
                      padding: EdgeInsets.all(40),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Create account',
                            style: ThemeProvider.colors.display(),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Join Mission For Nation Ministry',
                            style: ThemeProvider.colors.bodySmall(),
                          ),
                          SizedBox(height: 36),
                          const AccountFieldLabel('USERNAME'),
                          AccountTextField(
                            controller: userCtrl,
                            hint: 'e.g. John Doe',
                            icon: QuietIcons.user,
                            textInputAction: TextInputAction.next,
                          ),
                          SizedBox(height: 18),
                          const AccountFieldLabel('EMAIL ADDRESS'),
                          AccountTextField(
                            controller: emailCtrl,
                            hint: 'yourname@example.com',
                            icon: QuietIcons.envelope,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                          ),
                          SizedBox(height: 18),
                          const AccountFieldLabel('PHONE NUMBER'),
                          AccountTextField(
                            controller: phoneCtrl,
                            hint: '9xxxxxxxx',
                            icon: QuietIcons.deviceMobile,
                            prefixIcon: const EthiopianPhonePrefix(),
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.next,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(9),
                            ],
                          ),
                          SizedBox(height: 18),
                          const AccountFieldLabel('PASSWORD'),
                          Obx(
                            () => AccountTextField(
                              controller: passCtrl,
                              hint: 'At least 6 characters',
                              icon: QuietIcons.lock,
                              obscureText: obscurePassword.value,
                              textInputAction: TextInputAction.next,
                              suffixIcon: _visibilityButton(
                                obscurePassword,
                                'password',
                              ),
                            ),
                          ),
                          SizedBox(height: 18),
                          const AccountFieldLabel('CONFIRM PASSWORD'),
                          Obx(
                            () => AccountTextField(
                              controller: confirmPassCtrl,
                              hint: 'Re-enter your password',
                              icon: QuietIcons.lock,
                              obscureText: obscureConfirmPassword.value,
                              textInputAction: TextInputAction.done,
                              suffixIcon: _visibilityButton(
                                obscureConfirmPassword,
                                'confirmed password',
                              ),
                            ),
                          ),
                          SizedBox(height: 32),
                          Obx(
                            () => SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: ElevatedButton(
                                onPressed: controller.isLoading.value
                                    ? null
                                    : _submit,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: ThemeProvider.colors.gold,
                                  disabledBackgroundColor:
                                      ThemeProvider.colors.gold,
                                  disabledForegroundColor:
                                      ThemeProvider.colors.text,
                                  foregroundColor:
                                      ThemeProvider.colors.onPrimary,
                                  shape: const StadiumBorder(),
                                ),
                                child: controller.isLoading.value
                                    ? SizedBox(
                                        height: 20,
                                        width: 20,
                                        child: CircularProgressIndicator(
                                          color: ThemeProvider.colors.text,
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Text('Create account'),
                              ),
                            ),
                          ),
                          const PrivacyPolicyLink(),
                          SizedBox(height: 22),
                          Center(
                            child: TextButton(
                              onPressed: () => Get.toNamed(Routes.SIGN_IN),
                              child: Text(
                                'Already have an account? Sign in',
                                style: ThemeProvider.colors.label().copyWith(
                                  color: ThemeProvider.colors.primary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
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

  void _submit() {
    controller.signUp(
      userCtrl.text,
      emailCtrl.text,
      passCtrl.text,
      confirmPassCtrl.text,
      phoneCtrl.text,
    );
  }

  Widget _visibilityButton(RxBool obscured, String fieldName) => IconButton(
    tooltip: obscured.value ? 'Show $fieldName' : 'Hide $fieldName',
    onPressed: obscured.toggle,
    icon: Icon(
      obscured.value ? QuietIcons.eye : QuietIcons.eyeSlash,
      color: ThemeProvider.colors.secondary,
    ),
  );
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          colors: [ThemeProvider.colors.card, ThemeProvider.colors.background],
          radius: 0.8,
        ),
      ),
      child: Column(
        children: [
          Spacer(),
          Image.asset('assets/images/MissionForNation.png', height: 180),
          SizedBox(height: 30),
          Text(
            'Mission For Nation',
            style: ThemeProvider.colors.display().copyWith(
              color: ThemeProvider.colors.primary,
            ),
          ),
          Text(
            'MINISTRY',
            style: ThemeProvider.colors.overline().copyWith(
              color: ThemeProvider.colors.secondary,
            ),
          ),
          Spacer(),
          Text(
            '"Go therefore and make disciples of all nations"\n— Matthew 28:19',
            textAlign: TextAlign.center,
            style: ThemeProvider.colors.quote().copyWith(
              color: ThemeProvider.colors.secondary,
            ),
          ),
          SizedBox(height: 40),
        ],
      ),
    );
  }
}
