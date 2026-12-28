import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _themeModePrefKey = 'padaro_theme_mode';

/// App-wide light/dark/system theme preference controlled from Profile.
final ValueNotifier<ThemeMode> padaroThemeMode = ValueNotifier<ThemeMode>(
  ThemeMode.system,
);

/// Loads the persisted [ThemeMode] preference on app startup.
Future<void> loadPadaroThemeMode() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_themeModePrefKey);
    padaroThemeMode.value = switch (saved) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  } catch (_) {
    // Ignore when platform channels are unavailable (e.g. headless tests).
  }
}

/// Updates and persists the app-wide [ThemeMode] preference.
Future<void> setPadaroThemeMode(ThemeMode mode) async {
  padaroThemeMode.value = mode;
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeModePrefKey, mode.name);
  } catch (_) {
    // Ignore when platform channels are unavailable (e.g. headless tests).
  }
}

/// Primary body and UI font family bundled offline in `assets/fonts/`.
const padaroBodyFontFamily = 'Inter';

/// Display and heading font family bundled offline in `assets/fonts/`.
const padaroDisplayFontFamily = 'PlusJakartaSans';

/// Fallback chain ensuring `₱` (U+20B1) and Latin glyphs render cleanly.
const padaroFontFallback = <String>['Inter', 'Roboto', 'Noto Sans'];

/// Shared typography helpers for numeric alignment and font fallbacks.
abstract final class PadaroTextStyles {
  /// Applies `tabular-nums` (`FontFeature.tabularFigures()`) and `₱`-safe
  /// fallbacks to any [TextStyle] used for prices, dates, metrics, or IDs.
  static TextStyle numeric(TextStyle? base) =>
      (base ?? const TextStyle()).copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
        fontFamilyFallback: padaroFontFallback,
      );
}

/// Standard uniform height for all clickable controls (buttons, chips, segmented controls).
abstract final class PadaroControlHeight {
  static const double standard = 48.0;
}

/// Shared button style presets enforcing `PadaroRadius.lg`, `48dp` uniform
/// height, and AA contrast across destructive and compact card actions.
abstract final class PadaroButtonStyles {
  static ButtonStyle dangerFilled(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return FilledButton.styleFrom(
      backgroundColor: colors.error,
      foregroundColor: colors.onError,
    );
  }

  static ButtonStyle dangerOutlined(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return OutlinedButton.styleFrom(
      foregroundColor: colors.error,
      side: BorderSide(color: colors.error.withValues(alpha: 0.45), width: 1.2),
    );
  }

  static ButtonStyle dangerText(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return TextButton.styleFrom(foregroundColor: colors.error);
  }

  static ButtonStyle compactFilled(BuildContext context) =>
      FilledButton.styleFrom(
        minimumSize: const Size(
          PadaroControlHeight.standard,
          PadaroControlHeight.standard,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: PadaroSpace.md,
          vertical: PadaroSpace.sm,
        ),
      );

  static ButtonStyle compactOutlined(BuildContext context) =>
      OutlinedButton.styleFrom(
        minimumSize: const Size(
          PadaroControlHeight.standard,
          PadaroControlHeight.standard,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: PadaroSpace.md,
          vertical: PadaroSpace.sm,
        ),
      );

  static ButtonStyle compactText(BuildContext context) => TextButton.styleFrom(
    minimumSize: const Size(
      PadaroControlHeight.standard,
      PadaroControlHeight.standard,
    ),
    padding: const EdgeInsets.symmetric(horizontal: PadaroSpace.sm),
  );
}

/// PaDaro brand ink (warm charcoal). Used for high-contrast headers and brand marks.
const forest = Color(0xff1c1917);

/// Deep warm charcoal for pressed or dark-header states.
const forestDeep = Color(0xff141312);

/// Flat harvest orange for primary actions and active accents (WCAG AA with white & canvas).
const padaroEmeraldLight = Color(0xffb84111);
const padaroEmeraldDark = Color(0xfff08a4b);

/// Warm harvest orange accent for focus, urgency, and conversion callouts.
const padaroAccentLight = Color(0xffb84111);
const padaroAccentDark = Color(0xfff08a4b);

/// Spacing scale on a 4-point grid. Use these instead of raw numbers.
abstract final class PadaroSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

/// Corner radius scale — uniform concentric geometry across every screen.
/// Top-level cards, buttons, and inputs use [lg] (16); nested inner containers
/// use [md] (12); small icon badges use [sm] (8); sheets use [xl] (24).
abstract final class PadaroRadius {
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const pill = 999.0;
}

/// Crisp, grounded elevation shadows without wide SaaS glow.
abstract final class PadaroShadows {
  static List<BoxShadow> card(ColorScheme colors) => const [];

  static List<BoxShadow> floating(ColorScheme colors) =>
      colors.brightness == Brightness.light
      ? [
          BoxShadow(
            color: colors.onSurface.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ]
      : [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.32),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ];

  static List<BoxShadow> bottomBar(ColorScheme colors) =>
      colors.brightness == Brightness.light
      ? [
          BoxShadow(
            color: colors.onSurface.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ]
      : const [];
}

const residentCardRadius = PadaroRadius.lg;

/// Motion tokens. Enter with deceleration, exit faster with acceleration.
/// Every animation goes through [PadaroMotion.of] so the phone's
/// "remove animations" setting turns motion off.
abstract final class PadaroMotion {
  static const quick = Duration(milliseconds: 150);
  static const medium = Duration(milliseconds: 200);
  static const slow = Duration(milliseconds: 300);
  static const smooth = Cubic(0.4, 0.0, 0.2, 1.0);
  static const enter = Cubic(0.32, 0.72, 0.0, 1.0);
  static const exit = Cubic(0.895, 0.03, 0.685, 0.22);
  static const emphasized = Curves.easeOutBack;

  /// [duration], or zero when the user asked for reduced motion.
  static Duration of(BuildContext context, Duration duration) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false
      ? Duration.zero
      : duration;
}

/// The meaning a status chip or message carries. Color is never the only
/// signal: every tone is shown with a label and usually an icon.
enum PadaroTone { neutral, success, attention, danger, info }

/// Status colors that Material's [ColorScheme] has no slot for.
@immutable
class PadaroStatusColors extends ThemeExtension<PadaroStatusColors> {
  const PadaroStatusColors({
    required this.foreground,
    required this.background,
  });

  final Map<PadaroTone, Color> foreground;
  final Map<PadaroTone, Color> background;

  static const light = PadaroStatusColors(
    foreground: {
      PadaroTone.neutral: Color(0xff57534e),
      PadaroTone.success: Color(0xff16653a),
      PadaroTone.attention: Color(0xff8a4604),
      PadaroTone.danger: Color(0xff9e281b),
      PadaroTone.info: Color(0xff1b4f7d),
    },
    background: {
      PadaroTone.neutral: Color(0xffefede8),
      PadaroTone.success: Color(0xffdcf4e4),
      PadaroTone.attention: Color(0xfffeecd0),
      PadaroTone.danger: Color(0xfffce4df),
      PadaroTone.info: Color(0xffe0eef9),
    },
  );

  static const dark = PadaroStatusColors(
    foreground: {
      PadaroTone.neutral: Color(0xffd6d3d1),
      PadaroTone.success: Color(0xff8ee0ae),
      PadaroTone.attention: Color(0xfff7c97e),
      PadaroTone.danger: Color(0xfff5b1a4),
      PadaroTone.info: Color(0xffa3caf2),
    },
    background: {
      PadaroTone.neutral: Color(0xff2b2825),
      PadaroTone.success: Color(0xff143324),
      PadaroTone.attention: Color(0xff36270e),
      PadaroTone.danger: Color(0xff421c17),
      PadaroTone.info: Color(0xff16293d),
    },
  );

  static PadaroStatusColors of(BuildContext context) =>
      Theme.of(context).extension<PadaroStatusColors>() ?? light;

  @override
  PadaroStatusColors copyWith({
    Map<PadaroTone, Color>? foreground,
    Map<PadaroTone, Color>? background,
  }) => PadaroStatusColors(
    foreground: foreground ?? this.foreground,
    background: background ?? this.background,
  );

  @override
  PadaroStatusColors lerp(PadaroStatusColors? other, double t) {
    if (other == null) return this;
    Map<PadaroTone, Color> mix(
      Map<PadaroTone, Color> a,
      Map<PadaroTone, Color> b,
    ) => {
      for (final tone in PadaroTone.values)
        tone: Color.lerp(a[tone], b[tone], t)!,
    };
    return PadaroStatusColors(
      foreground: mix(foreground, other.foreground),
      background: mix(background, other.background),
    );
  }
}

const _lightScheme = ColorScheme(
  brightness: Brightness.light,
  primary: padaroEmeraldLight,
  onPrimary: Colors.white,
  primaryContainer: Color(0xfffce8df),
  onPrimaryContainer: Color(0xff4a1806),
  secondary: Color(0xff57534e),
  onSecondary: Colors.white,
  secondaryContainer: Color(0xffefede8),
  onSecondaryContainer: Color(0xff1c1917),
  tertiary: forest,
  onTertiary: Colors.white,
  tertiaryContainer: Color(0xffe8e5df),
  onTertiaryContainer: Color(0xff1c1917),
  error: Color(0xff9e281b),
  onError: Colors.white,
  errorContainer: Color(0xfffce4df),
  onErrorContainer: Color(0xff4a1209),
  surface: Colors.white,
  onSurface: Color(0xff1c1917),
  onSurfaceVariant: Color(0xff57534e),
  surfaceContainerLowest: Colors.white,
  surfaceContainerLow: Color(0xfff6f5f2),
  surfaceContainer: Color(0xffefede8),
  surfaceContainerHigh: Color(0xffe8e5df),
  surfaceContainerHighest: Color(0xffe2dfd9),
  outline: Color(0xff8c867e),
  outlineVariant: Color(0xffe5e2dc),
  inverseSurface: Color(0xff1c1917),
  onInverseSurface: Color(0xfff6f5f2),
  inversePrimary: Color(0xfff08a4b),
  shadow: Colors.black,
  scrim: Colors.black,
);

const _darkScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: padaroEmeraldDark,
  onPrimary: Color(0xff2d0f04),
  primaryContainer: Color(0xff3a1d10),
  onPrimaryContainer: Color(0xfffde3d6),
  secondary: Color(0xffa8a29e),
  onSecondary: Color(0xff181615),
  secondaryContainer: Color(0xff23201e),
  onSecondaryContainer: Color(0xfff5f5f4),
  tertiary: padaroAccentDark,
  onTertiary: Color(0xff2d0f04),
  tertiaryContainer: Color(0xff3a1d10),
  onTertiaryContainer: Color(0xfffde3d6),
  error: Color(0xfff5b1a4),
  onError: Color(0xff4a1c15),
  errorContainer: Color(0xff421c17),
  onErrorContainer: Color(0xfffbdcd5),
  surface: Color(0xff1e1c1a),
  onSurface: Color(0xfff5f5f4),
  onSurfaceVariant: Color(0xffa8a29e),
  surfaceContainerLowest: Color(0xff141312),
  surfaceContainerLow: Color(0xff181615),
  surfaceContainer: Color(0xff23201e),
  surfaceContainerHigh: Color(0xff2b2825),
  surfaceContainerHighest: Color(0xff34302c),
  outline: Color(0xff57534e),
  outlineVariant: Color(0xff2e2b28),
  inverseSurface: Color(0xfff5f5f4),
  onInverseSurface: Color(0xff141312),
  inversePrimary: padaroEmeraldLight,
  shadow: Colors.black,
  scrim: Colors.black,
);

ThemeData residentTheme() =>
    _buildTheme(_lightScheme, PadaroStatusColors.light);

ThemeData residentDarkTheme() =>
    _buildTheme(_darkScheme, PadaroStatusColors.dark);

ThemeData _buildTheme(ColorScheme colors, PadaroStatusColors status) {
  final base = ThemeData(
    colorScheme: colors,
    useMaterial3: true,
    fontFamily: padaroBodyFontFamily,
  );
  final ink = colors.onSurface;
  final canvas = colors.surfaceContainerLow;
  final textTheme = base.textTheme
      .copyWith(
        displaySmall: (base.textTheme.displaySmall ?? const TextStyle())
            .copyWith(
              fontFamily: padaroDisplayFontFamily,
              fontFamilyFallback: padaroFontFallback,
              fontSize: 26,
              height: 1.18,
              letterSpacing: -0.5,
              fontWeight: FontWeight.w800,
            ),
        headlineMedium: (base.textTheme.headlineMedium ?? const TextStyle())
            .copyWith(
              fontFamily: padaroDisplayFontFamily,
              fontFamilyFallback: padaroFontFallback,
              fontSize: 22,
              height: 1.22,
              letterSpacing: -0.4,
              fontWeight: FontWeight.w700,
            ),
        headlineSmall: (base.textTheme.headlineSmall ?? const TextStyle())
            .copyWith(
              fontFamily: padaroDisplayFontFamily,
              fontFamilyFallback: padaroFontFallback,
              fontSize: 20,
              height: 1.26,
              letterSpacing: -0.3,
              fontWeight: FontWeight.w700,
            ),
        titleLarge: (base.textTheme.titleLarge ?? const TextStyle()).copyWith(
          fontFamily: padaroDisplayFontFamily,
          fontFamilyFallback: padaroFontFallback,
          fontSize: 18,
          height: 1.28,
          letterSpacing: -0.2,
          fontWeight: FontWeight.w700,
        ),
        titleMedium: (base.textTheme.titleMedium ?? const TextStyle()).copyWith(
          fontFamily: padaroBodyFontFamily,
          fontFamilyFallback: padaroFontFallback,
          fontSize: 15,
          height: 1.34,
          letterSpacing: -0.1,
          fontWeight: FontWeight.w600,
        ),
        titleSmall: (base.textTheme.titleSmall ?? const TextStyle()).copyWith(
          fontFamily: padaroBodyFontFamily,
          fontFamilyFallback: padaroFontFallback,
          fontSize: 14,
          height: 1.32,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: (base.textTheme.bodyLarge ?? const TextStyle()).copyWith(
          fontFamily: padaroBodyFontFamily,
          fontFamilyFallback: padaroFontFallback,
          fontSize: 15,
          height: 1.45,
          fontWeight: FontWeight.w400,
        ),
        bodyMedium: (base.textTheme.bodyMedium ?? const TextStyle()).copyWith(
          fontFamily: padaroBodyFontFamily,
          fontFamilyFallback: padaroFontFallback,
          fontSize: 14,
          height: 1.45,
          fontWeight: FontWeight.w400,
        ),
        bodySmall: (base.textTheme.bodySmall ?? const TextStyle()).copyWith(
          fontFamily: padaroBodyFontFamily,
          fontFamilyFallback: padaroFontFallback,
          fontSize: 12,
          height: 1.38,
          fontWeight: FontWeight.w400,
        ),
        labelLarge: (base.textTheme.labelLarge ?? const TextStyle()).copyWith(
          fontFamily: padaroBodyFontFamily,
          fontFamilyFallback: padaroFontFallback,
          fontSize: 14,
          height: 1.25,
          fontWeight: FontWeight.w600,
        ),
        labelMedium: (base.textTheme.labelMedium ?? const TextStyle()).copyWith(
          fontFamily: padaroBodyFontFamily,
          fontFamilyFallback: padaroFontFallback,
          fontSize: 12,
          height: 1.25,
          letterSpacing: 0.15,
          fontWeight: FontWeight.w600,
        ),
        labelSmall: (base.textTheme.labelSmall ?? const TextStyle()).copyWith(
          fontFamily: padaroBodyFontFamily,
          fontFamilyFallback: padaroFontFallback,
          fontSize: 12,
          height: 1.25,
          letterSpacing: 0.2,
          fontWeight: FontWeight.w600,
        ),
      )
      .apply(bodyColor: ink, displayColor: ink);
  final baseLabel = textTheme.labelLarge ?? const TextStyle();
  final controlShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(PadaroRadius.lg),
  );
  OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(PadaroRadius.lg),
        borderSide: BorderSide(color: color, width: width),
      );
  const buttonSize = Size(64, PadaroControlHeight.standard);

  return base.copyWith(
    scaffoldBackgroundColor: canvas,
    extensions: [status],
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: canvas,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: textTheme.titleLarge?.copyWith(color: ink),
    ),
    cardTheme: CardThemeData(
      color: colors.surface,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: PadaroSpace.xs),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PadaroRadius.lg),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.85)),
      ),
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: PadaroSpace.lg,
        vertical: PadaroSpace.xs,
      ),
      minVerticalPadding: PadaroSpace.md,
      titleTextStyle: textTheme.titleMedium?.copyWith(color: ink),
      subtitleTextStyle: textTheme.bodySmall?.copyWith(
        fontSize: 12.5,
        color: colors.onSurfaceVariant,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: colors.primaryContainer,
      indicatorShape: const StadiumBorder(),
      height: 64,
      labelPadding: const EdgeInsets.only(top: 2),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => (textTheme.labelMedium ?? baseLabel).copyWith(
          color: states.contains(WidgetState.selected)
              ? colors.primary
              : colors.onSurfaceVariant,
          fontSize: 12,
          height: 1.15,
          letterSpacing: -0.1,
          overflow: TextOverflow.ellipsis,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 22,
          color: states.contains(WidgetState.selected)
              ? colors.onPrimaryContainer
              : colors.onSurfaceVariant,
        ),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(PadaroRadius.xl),
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PadaroRadius.lg),
        side: BorderSide(color: colors.outlineVariant),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: colors.surface,
      selectedColor: colors.primary,
      padding: const EdgeInsets.symmetric(
        horizontal: PadaroSpace.md,
        vertical: 14,
      ),
      labelPadding: const EdgeInsets.symmetric(horizontal: PadaroSpace.xs),
      labelStyle: (textTheme.labelMedium ?? baseLabel).copyWith(
        color: ink,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
      ),
      secondaryLabelStyle: (textTheme.labelMedium ?? baseLabel).copyWith(
        color: colors.onPrimary,
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
      ),
      side: WidgetStateBorderSide.resolveWith(
        (states) => BorderSide(
          color: states.contains(WidgetState.selected)
              ? colors.primary
              : colors.outlineVariant,
        ),
      ),
      shape: const StadiumBorder(),
      showCheckmark: false,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: buttonSize,
        padding: const EdgeInsets.symmetric(
          horizontal: PadaroSpace.lg,
          vertical: PadaroSpace.md,
        ),
        shape: controlShape,
        textStyle: baseLabel.copyWith(letterSpacing: -0.1),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: buttonSize,
        padding: const EdgeInsets.symmetric(
          horizontal: PadaroSpace.lg,
          vertical: PadaroSpace.md,
        ),
        shape: controlShape,
        foregroundColor: colors.primary,
        side: BorderSide(color: colors.outlineVariant, width: 1.2),
        textStyle: baseLabel.copyWith(letterSpacing: -0.1),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        minimumSize: buttonSize,
        padding: const EdgeInsets.symmetric(
          horizontal: PadaroSpace.lg,
          vertical: PadaroSpace.md,
        ),
        shape: controlShape,
        textStyle: baseLabel.copyWith(letterSpacing: -0.1),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(
          PadaroControlHeight.standard,
          PadaroControlHeight.standard,
        ),
        shape: controlShape,
        foregroundColor: colors.primary,
        textStyle: baseLabel.copyWith(fontSize: 13.5),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(
          PadaroControlHeight.standard,
          PadaroControlHeight.standard,
        ),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        minimumSize: WidgetStateProperty.all(
          const Size(
            PadaroControlHeight.standard,
            PadaroControlHeight.standard,
          ),
        ),
        tapTargetSize: MaterialTapTargetSize.padded,
        shape: WidgetStateProperty.all(controlShape),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: colors.surface,
      errorMaxLines: 2,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: PadaroSpace.lg,
        vertical: PadaroSpace.md,
      ),
      border: inputBorder(colors.outlineVariant),
      enabledBorder: inputBorder(colors.outlineVariant),
      focusedBorder: inputBorder(colors.primary, 2),
      errorBorder: inputBorder(colors.error),
      focusedErrorBorder: inputBorder(colors.error, 2),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: colors.inverseSurface,
      contentTextStyle: textTheme.bodyMedium?.copyWith(
        color: colors.onInverseSurface,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PadaroRadius.md),
      ),
    ),
    dividerTheme: DividerThemeData(color: colors.outlineVariant, space: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: colors.primary),
  );
}
