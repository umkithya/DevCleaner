import 'package:flutter/material.dart';

class AppTheme {
  static const primaryAccent = Color(0xFF0078D4); // Windows Fluent Blue
  static const darkBackground = Color(0xFF1E1E1E);
  static const darkSurface = Color(0xFF252526);
  static const darkCard = Color(0xFF2D2D30);
  static const darkBorder = Color(0xFF3E3E42);

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: const ColorScheme.dark(
        primary: primaryAccent,
        surface: darkSurface,
        onSurface: Colors.white,
      ),
      scaffoldBackgroundColor: darkBackground,
      cardTheme: CardThemeData(
        color: darkCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: darkBorder, width: 1),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: darkBackground,
        elevation: 0,
        centerTitle: false,
      ),
    );
  }
}
