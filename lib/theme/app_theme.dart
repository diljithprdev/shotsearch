import 'package:material_ui/material_ui.dart';

/// Fixed colours that belong to the white receipt paper artwork (same in
/// light and dark themes) and the yellow search highlight.
const Color kHighlight = Color(0xFFFFE24A);
const Color kPaperInk = Color(0xFF10201B);
const Color kPaperMuted = Color(0xFF51615B);
const Color kPaperBorder = Color(0xFFDCE4E0);
const Color kPaperLine = Color(0xFFC5CFCB);

/// Colour tokens from the reference design boards (docs/DESIGN.md).
class AppPalette {
  const AppPalette({
    required this.bg,
    required this.surface,
    required this.surfaceRaised,
    required this.primary,
    required this.onPrimary,
    required this.tint,
    required this.ink,
    required this.muted,
    required this.muted2,
    required this.border,
    required this.divider,
  });

  final Color bg;
  final Color surface;
  final Color surfaceRaised;
  final Color primary;
  final Color onPrimary;
  final Color tint;
  final Color ink;
  final Color muted;
  final Color muted2;
  final Color border;
  final Color divider;

  static const light = AppPalette(
    bg: Color(0xFFF6F8F6),
    surface: Color(0xFFFFFFFF),
    surfaceRaised: Color(0xFFFFFFFF),
    primary: Color(0xFF0E5A48),
    onPrimary: Color(0xFFFFFFFF),
    tint: Color(0xFFE5EFEB),
    ink: Color(0xFF10201B),
    muted: Color(0xFF51615B),
    muted2: Color(0xFF66756F),
    border: Color(0xFFDCE4E0),
    divider: Color(0xFFC5CFCB),
  );

  static const dark = AppPalette(
    bg: Color(0xFF0E1513),
    surface: Color(0xFF17211E),
    surfaceRaised: Color(0xFF1E2D28),
    primary: Color(0xFF7FD6BC),
    onPrimary: Color(0xFF10201B),
    tint: Color(0xFF1E2D28),
    ink: Color(0xFFE8EFEC),
    muted: Color(0xFFA3B4AD),
    muted2: Color(0xFFA3B4AD),
    border: Color(0xFF2A3833),
    divider: Color(0xFF2A3833),
  );

  static AppPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

class AppTheme {
  static const String fontFamily = 'SchibstedGrotesk';

  static ThemeData light() => _build(AppPalette.light, Brightness.light);

  static ThemeData dark() => _build(AppPalette.dark, Brightness.dark);

  static ThemeData _build(AppPalette p, Brightness brightness) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: p.bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: p.primary,
        brightness: brightness,
      ).copyWith(
        primary: p.primary,
        onPrimary: p.onPrimary,
        surface: p.surface,
        onSurface: p.ink,
      ),
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        fontFamily: fontFamily,
        bodyColor: p.ink,
        displayColor: p.ink,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(Colors.white),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? p.primary
              : p.muted2,
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.ink,
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: p.bg,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
