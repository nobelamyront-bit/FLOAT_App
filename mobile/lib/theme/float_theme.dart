import 'package:material_ui/material_ui.dart';

class FloatColors {
  static const Color obsidian = Color(0xFF06080D);
  static const Color deepSurface = Color(0xFF090D16);
  static const Color cardTop = Color(0xFF181E2C);
  static const Color cardBottom = Color(0xFF0B0F19);
  static const Color champagne = Color(0xFFF6DFC2);
  static const Color gold = Color(0xFFFBBF24);
  static const Color amber = Color(0xFFF59E0B);
  static const Color crimsonPop = Color(0xFFFF4D2D);
  static const Color coralSoft = Color(0xFFFF7A63);
  static const Color emeraldFloat = Color(0xFF10B981);
  static const Color emeraldSoft = Color(0xFF6EE7B7);
  static const Color ivoryText = Color(0xFFFAF8F5);
  static const Color mutedText = Color(0xFF94A3B8);
}

class FloatTheme {
  static BoxDecoration get appBackgroundDecoration => const BoxDecoration(
        color: FloatColors.obsidian,
        gradient: RadialGradient(
          center: Alignment(0, -0.88),
          radius: 1.05,
          colors: [
            Color(0x28D97706),
            FloatColors.obsidian,
          ],
        ),
      );

  static BoxDecoration cardDecoration({bool highlighted = false, double radius = 28}) {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xF5181E2C),
          Color(0xFA0B0F19),
        ],
      ),
      border: Border.all(
        color: highlighted
            ? FloatColors.gold.withValues(alpha: 0.7)
            : Colors.white.withValues(alpha: 0.12),
        width: highlighted ? 1.4 : 1,
      ),
      boxShadow: [
        BoxShadow(
          color: highlighted
              ? FloatColors.gold.withValues(alpha: 0.16)
              : Colors.black.withValues(alpha: 0.65),
          blurRadius: highlighted ? 34 : 42,
          offset: const Offset(0, 18),
        ),
      ],
    );
  }

  static ThemeData buildTheme() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: FloatColors.obsidian,
      colorScheme: const ColorScheme.dark(
        primary: FloatColors.gold,
        secondary: FloatColors.crimsonPop,
        tertiary: FloatColors.emeraldFloat,
        surface: FloatColors.cardTop,
        onPrimary: Color(0xFF07090F),
        onSecondary: Colors.white,
        onSurface: FloatColors.ivoryText,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: FloatColors.ivoryText,
        displayColor: FloatColors.ivoryText,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: FloatColors.deepSurface,
        hintStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: FloatColors.gold.withValues(alpha: 0.65)),
        ),
      ),
    );
  }
}
