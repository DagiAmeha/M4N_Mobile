import 'package:flutter/material.dart';
import 'auth_page.dart';

class WebSignUpView extends StatelessWidget {
  const WebSignUpView({super.key});

  @override
  Widget build(BuildContext context) => const AuthPage(register: true);
}
