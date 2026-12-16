import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/theme/sanctuary.dart';
import '../../../data/services/auth_service.dart';
import '../../../routes/app_routes.dart';
import '../../../widgets/sanctuary_components.dart';
import '../widgets/privacy_policy_link.dart';
import '../widgets/sign_in_support_actions.dart';

class DeleteAccountView extends StatefulWidget {
  const DeleteAccountView({super.key});

  @override
  State<DeleteAccountView> createState() => _DeleteAccountViewState();
}

class _DeleteAccountViewState extends State<DeleteAccountView> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  late final AuthService _auth;
  late final TextEditingController _email;
  late final String? _signedInEmail;
  bool _working = false;
  bool _accepted = false;
  bool _localFilesCleared = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _auth = Get.find<AuthService>();
    _signedInEmail = _auth.accountEmail;
    _email = TextEditingController(text: _signedInEmail);
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_working || !_form.currentState!.validate()) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Permanently delete your account?'),
        content: Text('This will remove access for ${_email.text.trim()}.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _working = true;
      _error = null;
    });
    try {
      final cleared = await _auth.deleteAccount(
        _email.text.trim(),
        _password.text,
      );
      if (!mounted) return;
      _password.clear();
      setState(() {
        _accepted = true;
        _localFilesCleared = cleared;
      });
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      setState(
        () => _error = switch (error.code) {
          'network-request-failed' => 'Check your connection and try again.',
          'too-many-requests' => 'Too many attempts. Try again later.',
          _ => 'Couldn’t verify your account. Check your email and password.',
        },
      );
    } on AccountDeletionException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Couldn’t start account deletion. Try again.');
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Sanctuary.of(context);
    return PopScope(
      canPop: !_working && !_accepted,
      child: ScreenScaffold(
        'Delete account',
        children: [
          SurfaceCard(
            _accepted
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Deletion requested',
                        style: theme.heading('Deletion requested'),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Your account has been signed out. Mission For Nation will finish removing your sign-in and profile files.',
                      ),
                      if (!_localFilesCleared) ...[
                        const SizedBox(height: 12),
                        const Text(
                          'Some local data couldn’t be cleared. You can remove it by clearing the app’s storage on this device.',
                        ),
                      ],
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: () => Get.offAllNamed(Routes.SIGN_IN),
                        child: const Text('Back to sign in'),
                      ),
                    ],
                  )
                : Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'This removes your Mission For Nation account, profile, and access to purchased books and teachings. '
                          'It also removes your event registrations and notifications. Limited payment records may be kept for accounting and disputes.',
                        ),
                        const SizedBox(height: 20),
                        TextFormField(
                          controller: _email,
                          enabled: !_working,
                          readOnly: _signedInEmail != null,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                          decoration: const InputDecoration(
                            labelText: 'Account email',
                          ),
                          validator: (value) =>
                              GetUtils.isEmail(value?.trim() ?? '')
                              ? null
                              : 'Enter the email for your account.',
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _password,
                          enabled: !_working,
                          obscureText: true,
                          autofillHints: const [AutofillHints.password],
                          decoration: const InputDecoration(
                            labelText: 'Password',
                          ),
                          validator: (value) => value == null || value.isEmpty
                              ? 'Enter your password to confirm.'
                              : null,
                        ),
                        if (!_working)
                          SignInSupportActions(emailController: _email),
                        if (_error != null)
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              _error!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ),
                        const SizedBox(height: 14),
                        FilledButton(
                          onPressed: _working ? null : _submit,
                          child: Text(
                            _working ? 'Submitting…' : 'Delete my account',
                          ),
                        ),
                        if (!_working)
                          TextButton(
                            onPressed: () {
                              if (Navigator.canPop(context)) {
                                Navigator.pop(context);
                              } else {
                                Get.offAllNamed(Routes.SIGN_IN);
                              }
                            },
                            child: const Text('Cancel'),
                          ),
                        const PrivacyPolicyLink(),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
