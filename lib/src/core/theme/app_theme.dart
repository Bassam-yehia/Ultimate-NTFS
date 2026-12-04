import 'package:flutter/material.dart';

/// Material 3 light and dark theme definitions for Ultimate NTFS.
abstract final class AppTheme {
  static const Color _seedColor = Color(0xFF1A73E8);

  static ThemeData light({Locale? locale}) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _seedColor,
      brightness: Brightness.light,
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: const Color(0xFFF6F7F9),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        color: colorScheme.surface,
      ),
    );
    return _applyLocaleTypography(base, locale);
  }

  static ThemeData dark({Locale? locale}) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _seedColor,
      brightness: Brightness.dark,
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: const Color(0xFF0E1013),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        color: colorScheme.surfaceContainerLow,
      ),
    );
    return _applyLocaleTypography(base, locale);
  }

  static ThemeData _applyLocaleTypography(ThemeData base, Locale? locale) {
    if (locale?.languageCode != 'ar') return base;
    // Arabic script has taller ascenders and diacritics; raise line height to prevent clipping.
    return base.copyWith(
      textTheme: base.textTheme.copyWith(
        titleLarge: base.textTheme.titleLarge?.copyWith(height: 1.35),
        titleMedium: base.textTheme.titleMedium?.copyWith(height: 1.35),
        titleSmall: base.textTheme.titleSmall?.copyWith(height: 1.35),
        bodyLarge: base.textTheme.bodyLarge?.copyWith(height: 1.45),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(height: 1.45),
        bodySmall: base.textTheme.bodySmall?.copyWith(height: 1.4),
        labelLarge: base.textTheme.labelLarge?.copyWith(height: 1.35),
      ),
    );
  }
}
