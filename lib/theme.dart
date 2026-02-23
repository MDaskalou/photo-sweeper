import 'package:flutter/material.dart';

class AppTheme {
  static const Color background = Color(0xFF0B0F19);
  static const Color text = Colors.white;
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color primary = Color(0xFF6366F1); // Uppdaterad till Indigo
  static const Color surface = Color(0xFF161D2C);

  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF6366F1), Color(0xFF4F46E5)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient darkGradient = LinearGradient(
    colors: [Color(0xFF0B0F19), Color(0xFF161D2C)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  // Denna metod skapar själva temat till din MaterialApp
  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: background,

      // FIX FÖR FELET: Ändra CardTheme till CardThemeData
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),

      // Valfritt: Snyggar till AppBaren globalt
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
      ),
    );
  }
}