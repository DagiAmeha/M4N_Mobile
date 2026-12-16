import 'package:church_app/app/core/theme/sanctuary_icons.dart';
import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/auth_controller.dart';
import '../../../routes/app_routes.dart';
import '../widgets/account_fields.dart';
import '../widgets/sign_in_support_actions.dart';

class WebSignInView extends StatefulWidget {
  const WebSignInView({super.key});

  @override
  State<WebSignInView> createState() => _WebSignInViewState();
}

class _WebSignInViewState extends State<WebSignInView> {
  final controller = Get.find<AuthController>();
  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  bool _obscurePassword = true;

  void _submit() {
    if (!controller.isLoading.value) {
      controller.signIn(emailCtrl.text, passCtrl.text);
    }
  }

  @override
  void dispose() {
    emailCtrl.dispose();
    passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Scaffold(
      backgroundColor: ThemeProvider.colors.background, // Deep black background
      body: LayoutBuilder(
        builder: (context, constraints) {
          bool isWide = constraints.maxWidth > 900;
          return Row(
            children: [
              // --- LEFT SIDE: BRAND IDENTITY (Hidden on mobile web) ---
              if (isWide)
                Expanded(
                  flex: 1,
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
                        Spacer(),
                        // Logo
                        Image.asset(
                          'assets/images/MissionForNation.png',
                          height: 180,
                        ),
                        SizedBox(height: 30),
                        Text(
                          "Mission For Nation",
                          style: ThemeProvider.colors.display().copyWith(
                            color: ThemeProvider.colors.primary,
                          ),
                        ),
                        Text(
                          "MINISTRY",
                          style: ThemeProvider.colors.overline().copyWith(
                            color: ThemeProvider.colors.secondary,
                          ),
                        ),
                        Spacer(),
                        Text(
                          "\"Go therefore and make disciples of all nations\"\n— Matthew 28:19",
                          textAlign: TextAlign.center,
                          style: ThemeProvider.colors.quote().copyWith(
                            color: ThemeProvider.colors.secondary,
                          ),
                        ),
                        SizedBox(height: 40),
                      ],
                    ),
                  ),
                ),

              // --- RIGHT SIDE: LOGIN FORM ---
              Expanded(
                flex: 1,
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: 530),
                    child: SingleChildScrollView(
                      padding: EdgeInsets.all(40),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Welcome back",
                            style: ThemeProvider.colors.display(),
                          ),
                          SizedBox(height: 8),
                          Text(
                            "Sign in to your account portal",
                            style: ThemeProvider.colors.bodySmall(),
                          ),
                          SizedBox(height: 40),

                          const AccountFieldLabel("EMAIL ADDRESS"),
                          AccountTextField(
                            controller: emailCtrl,
                            hint: "yourname@example.com",
                            icon: QuietIcons.envelope,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                          ),
                          SizedBox(height: 18),

                          const AccountFieldLabel("PASSWORD"),
                          AccountTextField(
                            controller: passCtrl,
                            hint: "Enter your password",
                            icon: QuietIcons.lock,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _submit(),
                            suffixIcon: IconButton(
                              tooltip: _obscurePassword
                                  ? 'Show password'
                                  : 'Hide password',
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                              icon: Icon(
                                _obscurePassword
                                    ? QuietIcons.eye
                                    : QuietIcons.eyeSlash,
                                color: ThemeProvider.colors.secondary,
                              ),
                            ),
                          ),

                          SizedBox(height: 8),
                          SignInSupportActions(emailController: emailCtrl),
                          SizedBox(height: 16),

                          Obx(
                            () => SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: ElevatedButton(
                                onPressed: controller.isLoading.value
                                    ? null
                                    : _submit,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor:
                                      ThemeProvider.colors.gold, // Gold button
                                  disabledBackgroundColor:
                                      ThemeProvider.colors.gold,
                                  disabledForegroundColor:
                                      ThemeProvider.colors.onPrimary,
                                  foregroundColor:
                                      ThemeProvider.colors.onPrimary,
                                  shape: const StadiumBorder(),
                                  elevation: 0,
                                  shadowColor: Sanctuary.clear,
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
                                    : Text("Sign in"),
                              ),
                            ),
                          ),

                          SizedBox(height: 30),
                          Center(
                            child: TextButton(
                              onPressed: () => Get.toNamed(Routes.SIGN_UP),
                              child: Text(
                                "Create a new account",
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
}
