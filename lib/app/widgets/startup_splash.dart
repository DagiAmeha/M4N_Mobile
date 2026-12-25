import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/branding.dart';
import 'brand_background.dart';

/// A presentation-only first frame while the existing startup work runs.
/// No Navigator is created here, so launch links remain for the main app.
class StartupSplash extends StatelessWidget {
  const StartupSplash({super.key});

  @override
  Widget build(BuildContext context) => MediaQuery.fromView(
    view: View.of(context),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: const Color(0xff120d05),
        ),
        child: BrandBackground(
          child: Center(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final size = (constraints.maxWidth * .7).clamp(160.0, 300.0);
                return DecoratedBox(
                  decoration: BoxDecoration(
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xffffd966).withValues(alpha: .16),
                        blurRadius: 72,
                        spreadRadius: 12,
                      ),
                    ],
                  ),
                  child: Image.asset(
                    AppBrand.launchLogo,
                    width: size,
                    height: size,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                    semanticLabel: 'Seven Spirits — Life of the Throne',
                  ),
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}
