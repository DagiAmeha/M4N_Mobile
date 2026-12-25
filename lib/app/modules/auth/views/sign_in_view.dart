import 'package:flutter/material.dart';
import 'auth_page.dart';

class SignInView extends StatelessWidget {
  const SignInView({super.key});

  @override
  Widget build(BuildContext context) => const AuthPage(register: false);
}
