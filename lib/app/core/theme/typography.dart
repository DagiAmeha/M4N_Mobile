import 'package:flutter/material.dart';

enum AppTextRole {
  display(32, 38, FontWeight.w600, -0.5, serif: true),
  headline(24, 30, FontWeight.w600, -0.3, serif: true),
  title(20, 26, FontWeight.w600, -0.1, serif: true),
  subtitle(17, 24, FontWeight.w600, 0),
  body(16, 24, FontWeight.w400, 0),
  bodySmall(14, 20, FontWeight.w400, 0),
  label(14, 20, FontWeight.w500, 0.2),
  caption(12, 16, FontWeight.w400, 0.2),
  overline(12, 16, FontWeight.w600, 0.8),
  quote(16, 24, FontWeight.w400, 0, serif: true, italic: true);

  const AppTextRole(
    this.fontSize,
    this.lineHeight,
    this.weight,
    this.letterSpacing, {
    this.serif = false,
    this.italic = false,
  });

  static const serifFamily = 'Playfair Display';
  static const secondaryFamily = 'Lora';
  static const sansFamily = 'Inter';
  static const serifFallback = 'Noto Serif Ethiopic';
  static const sansFallback = 'Noto Sans Ethiopic';

  final double fontSize;
  final double lineHeight;
  final FontWeight weight;
  final double letterSpacing;
  final bool serif;
  final bool italic;

  static final _ethiopicScript = RegExp(
    r'[\u1200-\u139f\u2d80-\u2ddf\uab00-\uab2f\u{1e7e0}-\u{1e7ff}]',
    unicode: true,
  );

  static bool containsEthiopic(String text) => _ethiopicScript.hasMatch(text);

  static bool usesEthiopic(Locale? locale) =>
      locale?.scriptCode == 'Ethi' ||
      const {'am', 'gez', 'ti', 'tig'}.contains(locale?.languageCode);

  TextStyle style({String sample = '', bool ethiopic = false, Color? color}) {
    final usesEthiopicText = sample.isEmpty
        ? ethiopic
        : containsEthiopic(sample);
    final usesSerif = serif || this == subtitle;
    return TextStyle(
      fontFamily: this == display || this == headline
          ? serifFamily
          : serif || this == subtitle
          ? secondaryFamily
          : sansFamily,
      fontFamilyFallback: usesSerif
          ? const [serifFallback]
          : const [sansFallback],
      fontSize: fontSize,
      height: (lineHeight + (usesEthiopicText ? 2 : 0)) / fontSize,
      fontWeight: weight,
      fontStyle: italic ? FontStyle.italic : FontStyle.normal,
      letterSpacing: letterSpacing,
      color: color,
    );
  }
}

class AppParagraph extends StatelessWidget {
  const AppParagraph(
    this.text, {
    super.key,
    required this.style,
    this.maxLines,
    this.overflow,
    this.textAlign = TextAlign.start,
    this.alignment = AlignmentDirectional.topStart,
  });

  final String text;
  final TextStyle style;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign textAlign;
  final AlignmentGeometry alignment;

  static double maxWidth(BuildContext context, String text, double fontSize) {
    final scaledSize = MediaQuery.textScalerOf(context).scale(fontSize);
    // Approximate the measure of 65 characters using the active script.
    final averageCharacterWidth = AppTextRole.containsEthiopic(text)
        ? 0.65
        : 0.5;
    return 65 * averageCharacterWidth * scaledSize;
  }

  @override
  Widget build(BuildContext context) {
    final fontSize = style.fontSize ?? AppTextRole.body.fontSize;
    return Align(
      alignment: alignment,
      widthFactor: alignment == AlignmentDirectional.topStart ? 1 : null,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxWidth(context, text, fontSize),
        ),
        child: Text(
          text,
          style: style,
          textAlign: textAlign,
          maxLines: maxLines,
          overflow: overflow,
        ),
      ),
    );
  }
}
