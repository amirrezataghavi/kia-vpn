import 'package:flutter/material.dart';

/// Same green as the Kia VPN browser extension, so the products look related.
class Kia {
  static const green = Color(0xFF0B7A4B);
  static const greenDark = Color(0xFF3FBF8A);
  static const warn = Color(0xFFB26A00);
  static const bad = Color(0xFFC0392B);
}

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: Kia.green,
    brightness: b,
    primary: dark ? Kia.greenDark : Kia.green,
    surface: dark ? const Color(0xFF171B18) : const Color(0xFFF6F7F4),
    onSurface: dark ? const Color(0xFFE8EDE9) : const Color(0xFF1D2420),
  );
  final base = ThemeData(brightness: b, colorScheme: scheme, useMaterial3: true, fontFamily: 'Vazirmatn');
  return base.copyWith(
    scaffoldBackgroundColor: scheme.surface,
    cardTheme: CardThemeData(
      elevation: 0,
      color: dark ? const Color(0xFF1F2521) : Colors.white,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: dark ? const Color(0xFF2C342E) : const Color(0xFFD9DED6))),
    ),
    appBarTheme: AppBarTheme(backgroundColor: scheme.surface, elevation: 0, scrolledUnderElevation: 0, centerTitle: false, foregroundColor: scheme.onSurface),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF1F2521) : Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: dark ? const Color(0xFF2C342E) : const Color(0xFFD9DED6))),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: dark ? const Color(0xFF2C342E) : const Color(0xFFD9DED6))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: scheme.primary, width: 2)),
    ),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), minimumSize: const Size(48, 48))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), minimumSize: const Size(48, 48))),
    dividerTheme: DividerThemeData(color: dark ? const Color(0xFF2C342E) : const Color(0xFFD9DED6), space: 1),
  );
}
