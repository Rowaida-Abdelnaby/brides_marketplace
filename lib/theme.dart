import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class C {
  static const bg = Color(0xFFF7EDEF); // bg
  static const navy = Color(0xFF072043); // prime
  static const plum = Color(0xFF57063B); // sec2
  static const mauve = Color(0xFF956A72); // sec text
  static const blush = Color(0xFFF2C4CD); // sec
  static const text = Color(0xFF041124); // text
  static const grey = Color(0xFF5B6779); // neutral (not in the palette)
  static const field = Colors.white;
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: C.navy, primary: C.navy),
    scaffoldBackgroundColor: C.bg,
  );
  return base.copyWith(
    textTheme: GoogleFonts.tajawalTextTheme(base.textTheme)
        .apply(bodyColor: C.text, displayColor: C.text),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      iconTheme: IconThemeData(color: C.navy),
    ),
  );
}
