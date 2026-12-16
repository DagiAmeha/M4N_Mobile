import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class SignInSupportActions extends StatelessWidget {
  const SignInSupportActions({super.key, required this.emailController});

  final TextEditingController emailController;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () => showDialog<void>(
        context: context,
        builder: (_) =>
            _PasswordResetDialog(email: emailController.text.trim()),
      ),
      child: const Text('Forgot password?'),
    );
  }
}

class _PasswordResetDialog extends StatefulWidget {
  const _PasswordResetDialog({required this.email});

  final String email;

  @override
  State<_PasswordResetDialog> createState() => _PasswordResetDialogState();
}

class _PasswordResetDialogState extends State<_PasswordResetDialog> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email);
  bool _sending = false;
  bool _sent = false;
  String? _error;

  Future<void> _send() async {
    if (_sending || _form.currentState?.validate() != true) return;
    setState(() {
      _sending = true;
      _error = null;
    });

    String? message;
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(
        email: _email.text.trim(),
      );
    } on FirebaseAuthException catch (error) {
      message = switch (error.code) {
        'user-not-found' => null,
        'invalid-email' => 'Enter a valid email address.',
        'too-many-requests' => 'Too many requests. Try again later.',
        'network-request-failed' => 'Check your connection and try again.',
        _ => 'Couldn’t send the reset email. Try again.',
      };
    } catch (_) {
      message = 'Couldn’t send the reset email. Try again.';
    }

    if (!mounted) return;
    setState(() {
      _sending = false;
      _sent = message == null;
      _error = message;
    });
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(_sent ? 'Check your email' : 'Reset password'),
      content: _sent
          ? const Text(
              'If an account uses this email, you’ll receive a reset link. '
              'Check your inbox and spam folder.',
            )
          : Form(
              key: _form,
              child: TextFormField(
                controller: _email,
                enabled: !_sending,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _send(),
                decoration: InputDecoration(
                  labelText: 'Email address',
                  errorText: _error,
                  errorMaxLines: 2,
                ),
                validator: (value) => GetUtils.isEmail(value?.trim() ?? '')
                    ? null
                    : 'Enter a valid email address.',
              ),
            ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(_sent ? 'Done' : 'Cancel'),
        ),
        if (!_sent)
          FilledButton(
            onPressed: _sending ? null : _send,
            child: Text(_sending ? 'Sending…' : 'Send reset link'),
          ),
      ],
    );
  }
}
