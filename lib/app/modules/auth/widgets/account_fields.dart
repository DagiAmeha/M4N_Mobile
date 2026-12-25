import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:church_app/app/core/theme/sanctuary_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AccountFieldLabel extends StatelessWidget {
  const AccountFieldLabel(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Sanctuary.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        label,
        style: theme.overline(label).copyWith(color: theme.secondary),
      ),
    );
  }
}

class AccountTextField extends StatelessWidget {
  const AccountTextField({
    super.key,
    required this.controller,
    required this.hint,
    required this.icon,
    this.prefixIcon,
    this.suffixIcon,
    this.keyboardType,
    this.inputFormatters,
    this.textInputAction,
    this.onSubmitted,
    this.obscureText = false,
    this.autofillHints,
    this.enabled = true,
  });

  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final bool obscureText;
  final Iterable<String>? autofillHints;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Sanctuary.of(context);
    final passwordField =
        autofillHints?.any(
          (hint) =>
              hint == AutofillHints.password ||
              hint == AutofillHints.newPassword,
        ) ??
        false;
    return TextField(
      controller: controller,
      enabled: enabled,
      autofillHints: autofillHints,
      autocorrect: !passwordField && keyboardType != TextInputType.emailAddress,
      enableSuggestions: !passwordField,
      textCapitalization: TextCapitalization.none,
      obscureText: obscureText,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
      style: theme.body(),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: theme.body(hint).copyWith(color: theme.secondary),
        prefixIcon: prefixIcon ?? Icon(icon, color: theme.secondary, size: 20),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: theme.input,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: theme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: theme.primary, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          vertical: 16,
          horizontal: 12,
        ),
      ),
    );
  }
}

class EthiopianPhonePrefix extends StatelessWidget {
  const EthiopianPhonePrefix({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Sanctuary.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 48,
            child: Icon(
              QuietIcons.deviceMobile,
              color: theme.secondary,
              size: 20,
            ),
          ),
          Text('+251', style: theme.body('+251').copyWith(color: theme.text)),
        ],
      ),
    );
  }
}
