import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Gadedly design tokens — matched to the mobile mockups.
class AppColors {
  // brand greens
  static const forest950 = Color(0xFF0C231B);
  static const forest900 = Color(0xFF14352A);
  static const forest = Color(0xFF1E4A3B); // primary buttons, selected chips
  static const forest700 = Color(0xFF2A5A48);
  static const forest500 = Color(0xFF3F7A62);
  static const forest100 = Color(0xFFE6EFEA);
  // warm accents
  static const cognac = Color(0xFFC8925A);
  static const cognac600 = Color(0xFFA97741);
  static const cognac100 = Color(0xFFF6ECDF);
  static const gold = Color(0xFFE0A93B); // rating stars
  // surfaces
  static const bg = Color(0xFFFAF7F2);
  static const ivory = Color(0xFFFAF7F2);
  static const card = Colors.white;
  static const border = Color(0xFFEDE6DA);
  static const cream = Color(0xFFF7F0E2);
  static const linen = Color(0xFFF3EDE3);
  static const sand = Color(0xFFEADFCB);
  // feature-tile tints (home screen)
  static const tintBeige = Color(0xFFF7EEE2);
  static const tintGreen = Color(0xFFEAF2EC);
  static const tintRose = Color(0xFFFBEDE8);
  static const tintBlue = Color(0xFFE9F0F0);
  // text
  static const ink = Color(0xFF1C2420);
  static const ink2 = Color(0xFF3A4540);
  static const muted = Color(0xFF7A837E);
  static const line = Color(0xFFEDE6DA);
  // states
  static const success = Color(0xFF2F7D57);
  static const successBg = Color(0xFFE3F1E8);
  static const warning = Color(0xFFB7791F);
  static const warningBg = Color(0xFFFBF0DC);
  static const error = Color(0xFFC0443A);
  static const errorBg = Color(0xFFFBE6E3);
  static const info = Color(0xFF2E6A8E);
  static const infoBg = Color(0xFFE3EEF5);
}

/// Opacity helper that works on every Flutter 3.x version.
Color fade(Color c, double opacity) => c.withAlpha((opacity * 255).round());

class AppRadius {
  static const sm = 10.0;
  static const md = 14.0;
  static const lg = 18.0;
  static const xl = 24.0;
}

class AppShadows {
  static List<BoxShadow> soft = [BoxShadow(color: fade(const Color(0xFF3B2F1E), .05), blurRadius: 14, offset: const Offset(0, 4))];
  static List<BoxShadow> strong = [BoxShadow(color: fade(const Color(0xFF3B2F1E), .12), blurRadius: 30, offset: const Offset(0, 12))];
}

/// Serif — used for the logo, splash and hero banners only.
TextStyle display(double size, {Color? color, FontWeight weight = FontWeight.w600, FontStyle? style}) =>
    GoogleFonts.fraunces(fontSize: size, fontWeight: weight, color: color ?? AppColors.ink, height: 1.12, fontStyle: style);

/// Sans — everything else (screen titles, cards, lists), like the mockups.
TextStyle ui(double size, {Color? color, FontWeight weight = FontWeight.w500, double? height}) =>
    GoogleFonts.manrope(fontSize: size, fontWeight: weight, color: color ?? AppColors.ink, height: height);

TextStyle eyebrowStyle([Color color = AppColors.cognac600]) => GoogleFonts.manrope(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.6, color: color);

ThemeData buildTheme() {
  final base = ThemeData(useMaterial3: true, colorScheme: ColorScheme.fromSeed(seedColor: AppColors.forest, primary: AppColors.forest, secondary: AppColors.cognac, surface: AppColors.bg, error: AppColors.error));
  final text = GoogleFonts.manropeTextTheme(base.textTheme).apply(bodyColor: AppColors.ink, displayColor: AppColors.ink);
  OutlineInputBorder border(Color c, [double w = 1.2]) => OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c, width: w));
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.bg,
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.bg, foregroundColor: AppColors.ink, elevation: 0, scrolledUnderElevation: 0, centerTitle: false,
      titleTextStyle: ui(18, weight: FontWeight.w700), iconTheme: const IconThemeData(color: AppColors.ink, size: 22),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: Colors.white, isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: border(AppColors.border), enabledBorder: border(AppColors.border), focusedBorder: border(AppColors.forest500, 1.6),
      errorBorder: border(AppColors.error), focusedErrorBorder: border(AppColors.error, 1.6),
      labelStyle: const TextStyle(color: AppColors.muted), hintStyle: const TextStyle(color: AppColors.muted, fontSize: 14),
      prefixIconColor: AppColors.muted,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.forest, foregroundColor: Colors.white, minimumSize: const Size(64, 50), elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), textStyle: GoogleFonts.manrope(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.forest, minimumSize: const Size(64, 50), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        side: const BorderSide(color: AppColors.border, width: 1.4), textStyle: GoogleFonts.manrope(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: AppColors.forest, textStyle: GoogleFonts.manrope(fontWeight: FontWeight.w700))),
    chipTheme: base.chipTheme.copyWith(side: const BorderSide(color: AppColors.border)),
    dividerColor: AppColors.border,
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating, backgroundColor: AppColors.forest900, contentTextStyle: GoogleFonts.manrope(color: Colors.white, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: CupertinoPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    }),
  );
}
