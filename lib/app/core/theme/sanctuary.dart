import 'sanctuary_icons.dart';
import 'typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_storage/get_storage.dart';

class ThemeProvider extends ValueNotifier<ThemeMode> {
  ThemeProvider._() : super(ThemeMode.dark);
  static final instance = ThemeProvider._();
  void restore() {
    value = ThemeMode.values.firstWhere(
      (m) => m.name == GetStorage().read('appearance'),
      orElse: () => ThemeMode.dark,
    );
  }

  void select(ThemeMode mode) {
    value = mode;
    GetStorage().write('appearance', mode.name);
  }

  static Sanctuary get colors {
    final mode = instance.value;
    return Sanctuary(
      mode == ThemeMode.dark ||
          mode == ThemeMode.system &&
              WidgetsBinding.instance.platformDispatcher.platformBrightness ==
                  Brightness.dark,
    );
  }
}

class Sanctuary {
  const Sanctuary(this.dark, {this.ethiopic = false});
  final bool dark;
  final bool ethiopic;
  static Sanctuary of(BuildContext context) => Sanctuary(
    Theme.of(context).brightness == Brightness.dark,
    ethiopic: AppTextRole.usesEthiopic(Localizations.maybeLocaleOf(context)),
  );
  static const clear = Colors.transparent;
  static const onImage = Colors.white;
  Color get background =>
      dark ? const Color(0xff100d08) : const Color(0xfffbf8f2);
  Color get card => dark ? const Color(0xff201a12) : Colors.white;
  Color get input => dark ? const Color(0xff2a2319) : const Color(0xfff3ede0);
  Color get dock => card;
  Color get outline => dark ? const Color(0x33ffd966) : const Color(0xffe8dfcc);
  Color get text => dark ? const Color(0xfff4f1ea) : const Color(0xff1f1b14);
  Color get secondary =>
      dark ? const Color(0xffc5bbaa) : const Color(0xff5e5648);
  Color get tertiary =>
      dark ? const Color(0xffa99b85) : const Color(0xff6b6252);
  Color get gold => const Color(0xffffd966);
  Color get onGold => const Color(0xff120d05);
  Color get goldText => dark ? gold : const Color(0xff7a5600);
  Color get goldLight => const Color(0xffffe8a6);
  static const primaryGradient = LinearGradient(
    colors: [Color(0xffffd966), Color(0xff996515)],
  );
  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xff120d05), Color(0xff4a320b)],
  );

  Widget _buttonBackground(
    BuildContext context,
    Set<WidgetState> states,
    Widget? child,
  ) {
    final button = context.widget;
    final explicitColor = button is ButtonStyleButton
        ? button.style?.backgroundColor?.resolve(states)
        : null;
    if (states.contains(WidgetState.disabled) ||
        explicitColor != null &&
            explicitColor != gold &&
            explicitColor != clear) {
      return child ?? const SizedBox.shrink();
    }
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: primaryGradient,
        borderRadius: BorderRadius.all(Radius.circular(1000)),
      ),
      child: child,
    );
  }

  // Compatibility aliases keep every existing screen on the same palette.
  Color get primary => goldText;
  Color get onPrimary => onGold;
  Color get container => input;
  Color get onContainer => goldText;
  Color get accent => gold;
  Color get onAccent => onGold;
  Color get scrim => const Color(0x99000000);
  static const shadow = Colors.black;
  static const live = Color(0xffff4d4f);
  static const offline = Color(0xffb5aea0);
  static const storyGradient = [Color(0xff3a2a08), Color(0xff14100a)];
  static LinearGradient photoOverlay({bool hero = false, bool story = false}) =>
      LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: hero
            ? const [0, .3, .6, 1]
            : story
            ? const [0, 1]
            : const [0, .4, 1],
        colors:
            (hero
                    ? [.40, .05, .45, .88]
                    : story
                    ? [.25, .92]
                    : [.10, .15, .88])
                .map((a) => shadow.withValues(alpha: a))
                .toList(),
      );
  List<BoxShadow> get shadows => const [];
  TextStyle _type(AppTextRole role, String sample, [Color? color]) =>
      role.style(sample: sample, ethiopic: ethiopic, color: color ?? text);

  TextStyle display([String sample = '']) => _type(AppTextRole.display, sample);
  TextStyle heading([String sample = '']) =>
      _type(AppTextRole.headline, sample);
  TextStyle title([String sample = '']) => _type(AppTextRole.title, sample);
  TextStyle subtitle([String sample = '']) =>
      _type(AppTextRole.subtitle, sample);
  TextStyle body([String sample = '']) => _type(AppTextRole.body, sample);
  TextStyle bodySmall([String sample = '']) =>
      _type(AppTextRole.bodySmall, sample, secondary);
  TextStyle label([String sample = '']) => _type(AppTextRole.label, sample);
  TextStyle caption([String sample = '']) =>
      _type(AppTextRole.caption, sample, secondary);
  TextStyle overline([String sample = '']) =>
      _type(AppTextRole.overline, sample, primary);
  TextStyle quote([String sample = '']) => _type(AppTextRole.quote, sample);

  TextTheme get textTheme => TextTheme(
    displayLarge: display(),
    displayMedium: display(),
    displaySmall: display(),
    headlineLarge: heading(),
    headlineMedium: heading(),
    headlineSmall: heading(),
    titleLarge: title(),
    titleMedium: subtitle(),
    titleSmall: subtitle(),
    bodyLarge: body(),
    bodyMedium: body(),
    bodySmall: bodySmall(),
    labelLarge: label(),
    labelMedium: label(),
    labelSmall: caption(),
  );

  SystemUiOverlayStyle get overlays =>
      (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
        statusBarColor: clear,
        systemNavigationBarColor: dock,
        systemNavigationBarIconBrightness: dark
            ? Brightness.light
            : Brightness.dark,
      );
  ThemeData get theme {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: primary,
          brightness: dark ? Brightness.dark : Brightness.light,
        ).copyWith(
          primary: gold,
          onPrimary: onPrimary,
          primaryContainer: container,
          onPrimaryContainer: onContainer,
          secondary: gold,
          onSecondary: onPrimary,
          surface: card,
          onSurface: text,
          onSurfaceVariant: secondary,
          outline: outline,
          surfaceContainerHighest: input,
          surfaceContainerLow: card,
        );
    const shape = StadiumBorder();
    final labelStyle = AppTextRole.label.style(ethiopic: ethiopic);
    final captionStyle = AppTextRole.caption.style(ethiopic: ethiopic);
    return ThemeData(
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (_) => const Icon(QuietIcons.caretLeft),
      ),
      useMaterial3: true,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: dock,
        indicatorColor: container,
      ),
      iconTheme: IconThemeData(color: text, size: 24),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: primary),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: goldText,
          textStyle: labelStyle,
        ),
      ),
      drawerTheme: DrawerThemeData(backgroundColor: card),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: input,
          borderRadius: BorderRadius.circular(12),
        ),
        textStyle: caption().copyWith(color: text),
      ),
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      canvasColor: background,
      fontFamily: AppTextRole.sansFamily,
      fontFamilyFallback: const [AppTextRole.sansFallback],
      dividerColor: outline,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: text,
        surfaceTintColor: clear,
        systemOverlayStyle: overlays,
        titleTextStyle: heading(),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: dock,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(backgroundColor: dock),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: dock,
        contentTextStyle: body(),
      ),
      cardTheme: CardThemeData(
        color: card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        elevation: 0,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: input,
        labelStyle: labelStyle,
        floatingLabelStyle: labelStyle,
        helperStyle: captionStyle,
        errorStyle: captionStyle,
        counterStyle: captionStyle,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: gold,
          foregroundColor: onGold,
          shape: shape,
          minimumSize: const Size(48, 52),
          textStyle: labelStyle,
        ).copyWith(backgroundBuilder: _buttonBackground),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: gold,
          foregroundColor: onPrimary,
          shape: shape,
          elevation: 0,
          minimumSize: const Size(48, 52),
          textStyle: labelStyle,
        ).copyWith(backgroundBuilder: _buttonBackground),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: text,
          shape: shape,
          side: BorderSide(color: outline),
          minimumSize: const Size(48, 52),
          textStyle: labelStyle,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: input,
          foregroundColor: text,
          selectedBackgroundColor: gold,
          selectedForegroundColor: onGold,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: input,
        selectedColor: gold,
        secondarySelectedColor: gold,
        labelStyle: label(),
        secondaryLabelStyle: label().copyWith(color: onGold),
        side: BorderSide.none,
        shape: const StadiumBorder(),
        showCheckmark: false,
      ),
    );
  }
}
