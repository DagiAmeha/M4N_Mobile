import 'package:flutter/material.dart';
import '../core/theme/sanctuary.dart';

/// Shared by authentication and the startup logo, without altering image bytes.
class BrandBackground extends StatelessWidget {
  const BrandBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(gradient: Sanctuary.brandGradient),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(-.35, -.6),
          radius: 1,
          colors: [Color(0x18ffd966), Colors.transparent],
          stops: [0, .8],
        ),
      ),
      child: child,
    ),
  );
}
