import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../core/theme/sanctuary.dart';
import '../../../core/theme/sanctuary_icons.dart';
import '../../../widgets/brand_background.dart';
import '../controllers/auth_controller.dart';
import '../widgets/account_fields.dart';
import '../widgets/auth_brand_header.dart';
import '../widgets/privacy_policy_link.dart';
import '../widgets/sign_in_support_actions.dart';

/// The existing sign-in/sign-up routes choose the initial tab. Switching tabs
/// only replaces the form and keeps the current route, header, and drafts.
class AuthPage extends StatefulWidget {
  const AuthPage({super.key, this.register = false});
  final bool register;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _auth = Get.find<AuthController>();
  late bool _register = widget.register;
  final _loginEmail = TextEditingController();
  final _loginPassword = TextEditingController();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _hideLogin = true, _hidePassword = true, _hideConfirmation = true;

  @override
  void dispose() {
    for (final controller in [
      _loginEmail,
      _loginPassword,
      _name,
      _email,
      _phone,
      _password,
      _confirmation,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _submit() {
    if (_auth.isLoading.value) return;
    if (_register) {
      _auth.signUp(
        _name.text,
        _email.text,
        _password.text,
        _confirmation.text,
        _phone.text,
      );
    } else {
      _auth.signIn(_loginEmail.text, _loginPassword.text);
    }
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: const Sanctuary(true).theme,
    child: Builder(
      builder: (context) {
        final colors = Sanctuary.of(context);
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: colors.overlays.copyWith(
            systemNavigationBarColor: const Color(0xff120d05),
          ),
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: BrandBackground(
              child: SafeArea(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final wide = box.maxWidth > 900;
                    final padding = box.maxWidth < 360 ? 16.0 : 24.0;
                    final header = Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AuthBrandHeader(portraitSize: wide ? 164 : 128),
                        if (wide) ...[
                          const SizedBox(height: 40),
                          Text(
                            '“Go therefore and make disciples of all nations”\n— Matthew 28:19',
                            textAlign: TextAlign.center,
                            style: colors.quote().copyWith(
                              color: colors.secondary,
                            ),
                          ),
                        ],
                      ],
                    );
                    return SingleChildScrollView(
                      padding: EdgeInsets.all(padding),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: math.max(0, box.maxHeight - padding * 2),
                        ),
                        child: Align(
                          alignment: wide
                              ? Alignment.center
                              : Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1160),
                            child: wide
                                ? Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.all(32),
                                          child: header,
                                        ),
                                      ),
                                      const SizedBox(width: 56),
                                      Expanded(child: _form(context)),
                                    ],
                                  )
                                : Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const SizedBox(height: 16),
                                      header,
                                      const SizedBox(height: 32),
                                      ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxWidth: 530,
                                        ),
                                        child: _form(context),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _form(BuildContext context) {
    final colors = Sanctuary.of(context);
    return Container(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 360 ? 20 : 28),
      decoration: BoxDecoration(
        color: const Color(0xf0241c10),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.gold.withValues(alpha: .24)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 36,
            offset: Offset(0, 16),
          ),
        ],
      ),
      child: Obx(() {
        final busy = _auth.isLoading.value;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _tab(context, 'LOG IN', false, busy),
                const SizedBox(width: 12),
                _tab(context, 'REGISTER', true, busy),
              ],
            ),
            const SizedBox(height: 28),
            AutofillGroup(
              child: KeyedSubtree(
                key: ValueKey(_register ? 'registration-form' : 'login-form'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _fields(context, busy),
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _tab(BuildContext context, String text, bool registration, bool busy) {
    final selected = _register == registration;
    final colors = Sanctuary.of(context);
    return Expanded(
      child: Semantics(
        selected: selected,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: selected
                ? colors.gold.withValues(alpha: .08)
                : Colors.transparent,
            border: Border(
              bottom: BorderSide(
                color: selected ? colors.gold : colors.outline,
                width: 2,
              ),
            ),
          ),
          child: TextButton(
            onPressed: busy
                ? null
                : () {
                    FocusScope.of(context).unfocus();
                    setState(() => _register = registration);
                  },
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 52),
              foregroundColor: selected ? colors.goldLight : colors.secondary,
              textStyle: colors.label().copyWith(
                fontWeight: FontWeight.w600,
                letterSpacing: 1,
              ),
            ),
            child: Text(text),
          ),
        ),
      ),
    );
  }

  List<Widget> _fields(BuildContext context, bool busy) {
    final colors = Sanctuary.of(context);
    Widget visibility(bool hidden, VoidCallback toggle, String name) =>
        IconButton(
          tooltip: hidden ? 'Show $name' : 'Hide $name',
          onPressed: busy ? null : toggle,
          icon: Icon(
            hidden ? QuietIcons.eye : QuietIcons.eyeSlash,
            color: colors.secondary,
          ),
        );
    return [
      if (_register) ...[
        const AccountFieldLabel('FULL NAME'),
        AccountTextField(
          controller: _name,
          hint: 'Enter your name',
          icon: QuietIcons.user,
          autofillHints: const [AutofillHints.name],
          textInputAction: TextInputAction.next,
          enabled: !busy,
        ),
        const SizedBox(height: 20),
      ],
      const AccountFieldLabel('EMAIL ADDRESS'),
      AccountTextField(
        controller: _register ? _email : _loginEmail,
        hint: 'yourname@example.com',
        icon: QuietIcons.envelope,
        keyboardType: TextInputType.emailAddress,
        autofillHints: _register
            ? const [AutofillHints.email]
            : const [AutofillHints.username, AutofillHints.email],
        textInputAction: TextInputAction.next,
        enabled: !busy,
      ),
      const SizedBox(height: 20),
      if (_register) ...[
        const AccountFieldLabel('PHONE NUMBER'),
        AccountTextField(
          controller: _phone,
          hint: '9xxxxxxxx',
          icon: QuietIcons.deviceMobile,
          prefixIcon: const EthiopianPhonePrefix(),
          keyboardType: TextInputType.phone,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(9),
          ],
          autofillHints: const [AutofillHints.telephoneNumberNational],
          textInputAction: TextInputAction.next,
          enabled: !busy,
        ),
        const SizedBox(height: 20),
      ],
      const AccountFieldLabel('PASSWORD'),
      AccountTextField(
        controller: _register ? _password : _loginPassword,
        hint: _register ? 'At least 6 characters' : 'Enter your password',
        icon: QuietIcons.lock,
        obscureText: _register ? _hidePassword : _hideLogin,
        suffixIcon: visibility(
          _register ? _hidePassword : _hideLogin,
          () => setState(() {
            if (_register) {
              _hidePassword = !_hidePassword;
            } else {
              _hideLogin = !_hideLogin;
            }
          }),
          'password',
        ),
        autofillHints: [
          _register ? AutofillHints.newPassword : AutofillHints.password,
        ],
        textInputAction: _register
            ? TextInputAction.next
            : TextInputAction.done,
        onSubmitted: _register ? null : (_) => _submit(),
        enabled: !busy,
      ),
      if (_register) ...[
        const SizedBox(height: 20),
        const AccountFieldLabel('CONFIRM PASSWORD'),
        AccountTextField(
          controller: _confirmation,
          hint: 'Re-enter your password',
          icon: QuietIcons.lock,
          obscureText: _hideConfirmation,
          suffixIcon: visibility(
            _hideConfirmation,
            () => setState(() => _hideConfirmation = !_hideConfirmation),
            'confirmation password',
          ),
          autofillHints: const [AutofillHints.newPassword],
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          enabled: !busy,
        ),
      ] else ...[
        const SizedBox(height: 4),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: SignInSupportActions(emailController: _loginEmail),
        ),
      ],
      const SizedBox(height: 24),
      FilledButton(
        onPressed: busy ? null : _submit,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: busy
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(_register ? 'Create account' : 'Sign in'),
        ),
      ),
      if (_register) ...[
        const SizedBox(height: 12),
        const Center(child: PrivacyPolicyLink()),
      ],
    ];
  }
}
