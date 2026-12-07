import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class C {
  static const green = Color(0xFF8AFF3C);
  static const gold = Color(0xFFFFD700); // Strict Lock, PRO Rs.1, trophy, stars
  static const card = Color(0xFF1E1F20);
  static const bg = Color(0xFF05110A);
  static const muted = Color(0xFFB9C2B9);
  static const ink = Color(0xFF06210A);
  static const ok = Color(0xFF5AD66A);
}

class AppTheme {
  static ThemeData dark() {
    final base = ThemeData(useMaterial3: true, brightness: Brightness.dark, colorScheme: ColorScheme.fromSeed(seedColor: C.green, brightness: Brightness.dark).copyWith(primary: C.green));
    return base.copyWith(
      scaffoldBackgroundColor: C.bg,
      cardColor: C.card,
      textTheme: GoogleFonts.plusJakartaSansTextTheme(base.textTheme).apply(bodyColor: Colors.white, displayColor: Colors.white),
      appBarTheme: const AppBarTheme(backgroundColor: Colors.transparent, elevation: 0),
      inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: C.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none)),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)))),
    );
  }
}
