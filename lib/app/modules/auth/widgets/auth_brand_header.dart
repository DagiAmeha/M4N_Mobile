import 'package:flutter/material.dart';
import '../../../core/branding.dart';
import '../../../core/theme/sanctuary.dart';

class AuthBrandHeader extends StatelessWidget {
  const AuthBrandHeader({super.key, this.portraitSize = 128});

  final double portraitSize;

  @override
  Widget build(BuildContext context) {
    final t = Sanctuary.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: portraitSize,
                height: portraitSize,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: t.gold, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: t.gold.withValues(alpha: .12),
                      blurRadius: 40,
                      spreadRadius: 4,
                    ),
                  ],
                ),
                child: ClipOval(
                  child: Image.asset(
                    AppBrand.portrait,
                    fit: BoxFit.cover,
                    semanticLabel: AppBrand.leader,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                AppBrand.leader,
                textAlign: TextAlign.center,
                style: t
                    .heading(AppBrand.leader)
                    .copyWith(fontSize: 26, height: 1.25, color: t.goldText),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Text(
                  AppBrand.ministry,
                  textAlign: TextAlign.center,
                  style: t.subtitle().copyWith(
                    color: Colors.white,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
