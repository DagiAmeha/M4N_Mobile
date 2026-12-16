import 'package:church_app/app/core/theme/sanctuary_icons.dart';
import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/auth_controller.dart';
import '../widgets/sign_in_support_actions.dart';

class SignInView extends GetView<AuthController> {
  SignInView({super.key});

  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();

  Color get goldText => ThemeProvider.colors.primary;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Scaffold(
      backgroundColor: ThemeProvider.colors.background,
      appBar: AppBar(
        backgroundColor: ThemeProvider.colors.background,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: 24.0),
        child: AutofillGroup(
          child: Column(
            children: [
              // --- HERO SECTION (Logo from Donation View) ---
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
                      "WELCOME BACK",
                      style: ThemeProvider.colors.overline().copyWith(
                        color: ThemeProvider.colors.secondary,
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(height: 50),

              _inputLabel("Email Address"),
              TextField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                textCapitalization: TextCapitalization.none,
                autocorrect: false,
                enableSuggestions: true,
                autofillHints: const [
                  AutofillHints.email,
                  AutofillHints.username,
                ],
                textInputAction: TextInputAction.next,
                decoration: _inputDecoration(
                  "Enter your email",
                  QuietIcons.envelope,
                ),
              ),

              SizedBox(height: 20),

              _inputLabel("Password"),
              TextField(
                controller: passCtrl,
                obscureText: true,
                autofillHints: const [AutofillHints.password],
                textInputAction: TextInputAction.done,
                decoration: _inputDecoration(
                  "Enter your password",
                  QuietIcons.lock,
                ),
              ),

              SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: SignInSupportActions(emailController: emailCtrl),
              ),
              SizedBox(height: 16),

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
                        : () =>
                              controller.signIn(emailCtrl.text, passCtrl.text),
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
                            "Sign in",
                            style: ThemeProvider.colors.label().copyWith(
                              color: ThemeProvider.colors.onPrimary,
                            ),
                          ),
                  ),
                ),
              ),

              SizedBox(height: 24),
              TextButton(
                onPressed: () => Get.toNamed('/sign-up'),
                child: Text(
                  "New member? Create an account",
                  style: ThemeProvider.colors.label().copyWith(color: goldText),
                ),
              ),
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

  InputDecoration _inputDecoration(String hint, IconData icon) =>
      InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon, color: ThemeProvider.colors.secondary, size: 20),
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
