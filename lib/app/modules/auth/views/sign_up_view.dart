import 'package:church_app/app/core/theme/sanctuary_icons.dart';
import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../controllers/auth_controller.dart';
import '../widgets/account_fields.dart';
import '../widgets/privacy_policy_link.dart';

class SignUpView extends GetView<AuthController> {
  SignUpView({super.key});

  final userCtrl = TextEditingController();
  final emailCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  final confirmPassCtrl = TextEditingController();
  final obscurePassword = true.obs;
  final obscureConfirmPassword = true.obs;

  Color get goldText => ThemeProvider.colors.primary;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Scaffold(
      backgroundColor: ThemeProvider.colors.background,
      appBar: AppBar(
        backgroundColor: ThemeProvider.colors.background,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            QuietIcons.caretLeft,
            color: ThemeProvider.colors.text,
            size: 20,
          ),
          onPressed: () => Get.back(),
        ),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: 24.0),
        child: AutofillGroup(
          child: Column(
            children: [
              Center(
                child: Column(
                  children: [
                    Image.asset(
                      'assets/images/MissionForNation.png',
                      height: 100,
                    ),
                    SizedBox(height: 12),
                    Text(
                      "Mission For Nation",
                      style: ThemeProvider.colors
                          .heading("Mission For Nation")
                          .copyWith(color: goldText),
                    ),
                    Text(
                      "Create your account",
                      style: ThemeProvider.colors.subtitle().copyWith(
                        color: ThemeProvider.colors.secondary,
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(height: 50),

              _inputLabel("Full Name"),
              TextField(
                controller: userCtrl,
                decoration: _inputDecoration(
                  "Enter your name",
                  QuietIcons.user,
                ),
              ),

              SizedBox(height: 20),

              _inputLabel("Email Address"),
              TextField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                textCapitalization: TextCapitalization.none,
                autocorrect: false,
                enableSuggestions: true,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                decoration: _inputDecoration(
                  "Enter your email",
                  QuietIcons.envelope,
                ),
              ),

              SizedBox(height: 20),

              _inputLabel("Phone Number"),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(9),
                ],
                decoration: _inputDecoration(
                  "9xxxxxxxx",
                  QuietIcons.deviceMobile,
                  prefixIcon: const EthiopianPhonePrefix(),
                ),
              ),

              SizedBox(height: 20),

              _inputLabel("Password"),
              Obx(
                () => TextField(
                  controller: passCtrl,
                  obscureText: obscurePassword.value,
                  decoration: _inputDecoration(
                    "At least 6 characters",
                    QuietIcons.lock,
                    suffixIcon: IconButton(
                      tooltip: obscurePassword.value
                          ? 'Show password'
                          : 'Hide password',
                      onPressed: obscurePassword.toggle,
                      icon: Icon(
                        obscurePassword.value
                            ? QuietIcons.eye
                            : QuietIcons.eyeSlash,
                      ),
                    ),
                  ),
                ),
              ),

              SizedBox(height: 20),

              _inputLabel("Confirm Password"),
              Obx(
                () => TextField(
                  controller: confirmPassCtrl,
                  obscureText: obscureConfirmPassword.value,
                  decoration: _inputDecoration(
                    "Re-enter your password",
                    QuietIcons.lock,
                    suffixIcon: IconButton(
                      tooltip: obscureConfirmPassword.value
                          ? 'Show password'
                          : 'Hide password',
                      onPressed: obscureConfirmPassword.toggle,
                      icon: Icon(
                        obscureConfirmPassword.value
                            ? QuietIcons.eye
                            : QuietIcons.eyeSlash,
                      ),
                    ),
                  ),
                ),
              ),

              SizedBox(height: 40),

              Obx(
                () => Container(
                  width: double.infinity,
                  height: 55,
                  decoration: BoxDecoration(
                    boxShadow: ThemeProvider.colors.shadows,
                  ),
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ThemeProvider.colors.gold,
                      disabledBackgroundColor: ThemeProvider.colors.gold,
                      disabledForegroundColor: ThemeProvider.colors.onGold,
                      foregroundColor: ThemeProvider.colors.onGold,
                      shape: const StadiumBorder(),
                    ),
                    onPressed: controller.isLoading.value
                        ? null
                        : () => controller.signUp(
                            userCtrl.text,
                            emailCtrl.text,
                            passCtrl.text,
                            confirmPassCtrl.text,
                            phoneCtrl.text,
                          ),
                    child: controller.isLoading.value
                        ? SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              color: ThemeProvider.colors.card,
                              strokeWidth: 2,
                            ),
                          )
                        : Text(
                            "Create account",
                            style: ThemeProvider.colors.label().copyWith(
                              color: ThemeProvider.colors.onPrimary,
                            ),
                          ),
                  ),
                ),
              ),
              const PrivacyPolicyLink(),
              SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  Widget _inputLabel(String text) => Padding(
    padding: EdgeInsets.only(bottom: 8.0, left: 4),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text(text, style: ThemeProvider.colors.label(text)),
    ),
  );

  InputDecoration _inputDecoration(
    String hint,
    IconData icon, {
    Widget? suffixIcon,
    Widget? prefixIcon,
  }) => InputDecoration(
    hintText: hint,
    prefixIcon:
        prefixIcon ??
        Icon(icon, color: ThemeProvider.colors.secondary, size: 20),
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: ThemeProvider.colors.input,
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: ThemeProvider.colors.input),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: goldText, width: 1.5),
    ),
  );
}
