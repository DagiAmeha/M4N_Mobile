import 'package:flutter/material.dart';
import 'auth_page.dart';

class WebSignInView extends StatelessWidget {
  const WebSignInView({super.key});

  @override
  Widget build(BuildContext context) => const AuthPage(register: false);
}
