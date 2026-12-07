import 'package:material_ui/material_ui.dart';

/// Font bundled for Choctaw text (Noto Sans, SIL OFL). It has ʋ and the nasal
/// underline (U+0331), which some system fonts draw badly or not at all.
const choctawFont = 'NotoSans';

class AppColors {
  static const clay = Color(0xFFB5482B);
  static const river = Color(0xFF1F8A88);
  static const lake = Color(0xFF2F5D8A);
  static const cream = Color(0xFFFBF6EE);
  static const ink = Color(0xFF2B2420);
  static const good = Color(0xFF3D8B4F);
  static const bad = Color(0xFFC0392B);
  static const gold = Color(0xFFE0A526);
  static const locked = Color(0xFFCFC6BA);
}

ThemeData buildTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.lake,
    brightness: brightness,
    primary: brightness == Brightness.light ? AppColors.lake : const Color(0xFF8DB4E2),
    secondary: AppColors.clay,
    surface: brightness == Brightness.light ? AppColors.cream : const Color(0xFF1E1A17),
  );
  final base = ThemeData(colorScheme: scheme, useMaterial3: true, brightness: brightness, fontFamily: choctawFont);
  return base.copyWith(
    scaffoldBackgroundColor: scheme.surface,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, letterSpacing: 0.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
  );
}

/// Text style for Choctaw letters, words and phrases.
TextStyle choctawStyle(double size, {Color? color, FontWeight weight = FontWeight.w500}) =>
    TextStyle(fontFamily: choctawFont, fontSize: size, color: color, fontWeight: weight, height: 1.2);
