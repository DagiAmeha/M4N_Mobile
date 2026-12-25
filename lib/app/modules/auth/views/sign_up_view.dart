import 'package:flutter/material.dart';
import 'auth_page.dart';

class SignUpView extends StatelessWidget {
  const SignUpView({super.key});

  @override
  Widget build(BuildContext context) => const AuthPage(register: true);
}
