import 'package:flutter/material.dart';

import 'constants.dart';

/// Brand tokens mirrored from web/shared/brand.css.
class FP {
  static const cream = Color(0xFFF5F2E4);
  static const creamSoft = Color(0xFFFAF8F0);
  static const card = Colors.white;
  static const ink = Color(0xFF26231D);
  static const inkSoft = Color(0xFF5B5A52);
  static const inkFaint = Color(0xFF8C8A7E);
  static const pine = Color(0xFF3D5C3A);
  static const pineDeep = Color(0xFF25392A);
  static const pineSoft = Color(0xFF7E9B74);
  static const sage = Color(0xFFEAF2E6);
  static const sageDeep = Color(0xFFDCE8D5);
  static const mustard = Color(0xFFC98A2E);
  static const mustardDeep = Color(0xFF8A5D1C);
  static const mustardSoft = Color(0xFFF4EAD5);
  static const gold = Color(0xFFE8C27E);
  static const line = Color(0xFFE1DEC7);
  static const danger = Color(0xFFB4452F);
  static const dangerSoft = Color(0xFFF8E4DE);
  static const info = Color(0xFF2F6C8F);
  static const infoSoft = Color(0xFFE1EEF5);
  static const veg = Color(0xFF3D8B37);
  static const nonveg = Color(0xFF9A3B26);
  static const whatsapp = Color(0xFF1C8A4A);
  // pet helpline palette
  static const olive = Color(0xFF3D5C3A);
  static const oliveInk = Color(0xFF26331F);
  static const beige = Color(0xFFEFE6D2);
  static const beigeSoft = Color(0xFFE3D3AE);
  static const warmWhite = Color(0xFFFFFBF3);
  static const oliveLine = Color(0xFF7A7A5C);

  static const body = 'Nunito';
  static const displayFamily = 'Playfair Display';

  static TextStyle display(double size, {Color color = ink, FontStyle? style, FontWeight weight = FontWeight.w700}) =>
      TextStyle(fontFamily: displayFamily, fontSize: size, fontWeight: weight, color: color, fontStyle: style, height: 1.15, letterSpacing: -0.2);

  static const eyebrow = TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 1.4, color: pine);
  static const small = TextStyle(fontSize: 13, color: inkSoft);
  static const tiny = TextStyle(fontSize: 11.5, color: inkSoft);
  static const bold = TextStyle(fontWeight: FontWeight.w800);

  static (Color bg, Color fg) tone(Tone t) => switch (t) {
        Tone.info => (infoSoft, info),
        Tone.mustard => (mustardSoft, mustardDeep),
        Tone.sage => (sage, pine),
        Tone.line => (creamSoft, inkSoft),
        Tone.danger => (dangerSoft, danger),
      };

  static ThemeData theme() {
    final base = ThemeData(
      useMaterial3: true,
      fontFamily: body,
      colorScheme: ColorScheme.fromSeed(seedColor: pine, primary: pine, secondary: mustard, surface: creamSoft, error: danger),
      scaffoldBackgroundColor: cream,
    );
    final r = BorderRadius.circular(14);
    return base.copyWith(
      textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink, fontFamily: body),
      appBarTheme: const AppBarTheme(backgroundColor: cream, surfaceTintColor: Colors.transparent, foregroundColor: ink, elevation: 0, scrolledUnderElevation: 0),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(borderRadius: r, borderSide: const BorderSide(color: line, width: 1.5)),
        enabledBorder: OutlineInputBorder(borderRadius: r, borderSide: const BorderSide(color: line, width: 1.5)),
        focusedBorder: OutlineInputBorder(borderRadius: r, borderSide: const BorderSide(color: pine, width: 1.6)),
        labelStyle: const TextStyle(fontWeight: FontWeight.w700, color: inkSoft),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: pine,
          foregroundColor: creamSoft,
          disabledBackgroundColor: pine.withValues(alpha: .45),
          disabledForegroundColor: creamSoft,
          minimumSize: const Size(64, 48),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontFamily: body, fontWeight: FontWeight.w800, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          backgroundColor: Colors.white,
          minimumSize: const Size(64, 46),
          shape: const StadiumBorder(),
          side: const BorderSide(color: line, width: 1.5),
          textStyle: const TextStyle(fontFamily: body, fontWeight: FontWeight.w800),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: pine, textStyle: const TextStyle(fontFamily: body, fontWeight: FontWeight.w800)),
      ),
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: line.withValues(alpha: .6))),
      ),
      bottomSheetTheme: const BottomSheetThemeData(backgroundColor: creamSoft, showDragHandle: true, surfaceTintColor: Colors.transparent),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: ink, contentTextStyle: TextStyle(fontFamily: body, fontWeight: FontWeight.w700)),
      dividerTheme: const DividerThemeData(color: line, space: 24),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(Colors.white),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? pine : line),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
    );
  }
}
