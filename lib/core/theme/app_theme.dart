import 'package:flutter/material.dart';

/// Material 3 themes for Step Tracer.
class AppTheme {
  AppTheme._();

  static const Color _seedColor = Color(0xFF1B6B52);

  static ThemeData get light => _buildTheme(Brightness.light);

  static ThemeData get dark => _buildTheme(Brightness.dark);

  static ThemeData _buildTheme(Brightness brightness) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _seedColor,
      brightness: brightness,
    );

    final baseTextTheme = ThemeData(
      useMaterial3: true,
      brightness: brightness,
    ).textTheme;

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      textTheme: _accessibleTextTheme(baseTextTheme, colorScheme),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
      ),
      navigationBarTheme: NavigationBarThemeData(
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        indicatorColor: colorScheme.secondaryContainer,
        backgroundColor: colorScheme.surfaceContainer,
      ),
      visualDensity: VisualDensity.standard,
    );
  }

  static TextTheme _accessibleTextTheme(
    TextTheme base,
    ColorScheme colorScheme,
  ) {
    return base
        .copyWith(
          headlineMedium: base.headlineMedium?.copyWith(
            fontWeight: FontWeight.w600,
            height: 1.25,
          ),
          headlineSmall: base.headlineSmall?.copyWith(
            fontWeight: FontWeight.w600,
            height: 1.3,
          ),
          titleLarge: base.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
            height: 1.3,
          ),
          titleMedium: base.titleMedium?.copyWith(
            fontWeight: FontWeight.w500,
            height: 1.35,
          ),
          bodyLarge: base.bodyLarge?.copyWith(fontSize: 16, height: 1.5),
          bodyMedium: base.bodyMedium?.copyWith(fontSize: 14, height: 1.45),
          labelLarge: base.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
            height: 1.35,
          ),
        )
        .apply(
          bodyColor: colorScheme.onSurface,
          displayColor: colorScheme.onSurface,
        );
  }
}
