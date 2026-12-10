import 'package:flutter/material.dart';

import '../core/catalog.dart';
import '../core/models.dart';

/// Deep forest green used for the hero cards, snack bars and splash.
const forest = Color(0xFF0B3D2C);
const green = Color(0xFF15803D);

/// App colours that are not part of the standard Material scheme.
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.material,
    required this.labour,
    required this.other,
    required this.hero,
    required this.line,
    required this.muted,
    required this.warn,
    required this.warnBg,
    required this.good,
    required this.bad,
  });
  final Color material, labour, other, hero, line, muted, warn, warnBg, good, bad;

  Color kind(Kind k) => switch (k) {
    Kind.material => material,
    Kind.labour => labour,
    Kind.other => other,
  };
  Color status(PayStatus s) => switch (s) {
    PayStatus.paid => good,
    PayStatus.partial => warn,
    PayStatus.unpaid => bad,
  };

  static const light = Palette(
    material: green,
    labour: Color(0xFF2F62B5),
    other: Color(0xFFC9820E),
    hero: forest,
    line: Color(0xFFDDE8E1),
    muted: Color(0xFF55665C),
    warn: Color(0xFF8A5200),
    warnBg: Color(0xFFFFF3DC),
    good: Color(0xFF0E6B3A),
    bad: Color(0xFFB3261E),
  );
  static const dark = Palette(
    material: Color(0xFF34C77B),
    labour: Color(0xFF5A8BE0),
    other: Color(0xFFC98A1E),
    hero: forest,
    line: Color(0xFF23392F),
    muted: Color(0xFFA2B8AC),
    warn: Color(0xFFF0BD62),
    warnBg: Color(0xFF3A2D12),
    good: Color(0xFF5CCB9D),
    bad: Color(0xFFFF9A90),
  );

  static Palette of(BuildContext c) => Theme.of(c).extension<Palette>()!;

  @override
  Palette copyWith() => this;
  @override
  Palette lerp(Palette? other, double t) => t < .5 ? this : (other ?? this);
}

ThemeData appTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final p = dark ? Palette.dark : Palette.light;
  final card = dark ? const Color(0xFF12241B) : Colors.white;
  final ink = dark ? const Color(0xFFEAF3EE) : const Color(0xFF12241A);
  final scheme = ColorScheme.fromSeed(seedColor: green, brightness: b).copyWith(
    primary: dark ? const Color(0xFF4ADE80) : green,
    onPrimary: dark ? const Color(0xFF00391A) : Colors.white,
    surface: card,
    onSurface: ink,
    onSurfaceVariant: p.muted,
    outline: p.muted,
    outlineVariant: p.line,
    error: p.bad,
    surfaceTint: Colors.transparent,
    secondaryContainer: dark ? const Color(0xFF1A4A31) : const Color(0xFFD7F5E1),
    onSecondaryContainer: dark ? const Color(0xFFBBF7D0) : const Color(0xFF064E2B),
    surfaceContainerHigh: card,
    surfaceContainerLow: card,
    surfaceContainer: card,
  );
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: c, width: w),
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  const label = TextStyle(fontFamily: 'Mukta', fontSize: 17, fontWeight: FontWeight.w600);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Mukta',
    scaffoldBackgroundColor: dark ? const Color(0xFF09160F) : const Color(0xFFF2F8F4),
    extensions: [p],
    textTheme: const TextTheme(
      headlineMedium: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, height: 1.25),
      titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, height: 1.3),
      titleMedium: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, height: 1.3),
      bodyLarge: TextStyle(fontSize: 17, height: 1.4),
      bodyMedium: TextStyle(fontSize: 15.5, height: 1.4),
      bodySmall: TextStyle(fontSize: 14, height: 1.35),
      labelLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
    ).apply(bodyColor: ink, displayColor: ink),
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? const Color(0xFF09160F) : const Color(0xFFF2F8F4),
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontFamily: 'Mukta', fontSize: 22, fontWeight: FontWeight.w700, color: ink),
    ),
    dividerTheme: DividerThemeData(color: p.line, space: 1, thickness: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: card,
      border: border(p.line),
      enabledBorder: border(dark ? const Color(0xFF365445) : const Color(0xFFBFD3C6)),
      focusedBorder: border(scheme.primary, 2),
      errorBorder: border(p.bad),
      focusedErrorBorder: border(p.bad, 2),
      errorMaxLines: 3,
      helperMaxLines: 2,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 52), shape: shape, textStyle: label),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: shape,
        textStyle: label,
        side: BorderSide(color: dark ? const Color(0xFF365445) : const Color(0xFFBFD3C6)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(textStyle: label.copyWith(fontSize: 16))),
    chipTheme: ChipThemeData(
      labelStyle: TextStyle(fontFamily: 'Mukta', fontSize: 15, fontWeight: FontWeight.w500, color: ink),
      side: BorderSide(color: p.line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      backgroundColor: card,
      showCheckmark: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: card,
      height: 72,
      indicatorColor: dark ? const Color(0xFF1A4A31) : const Color(0xFFD7F5E1),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          size: 26,
          color: s.contains(WidgetState.selected) ? (dark ? const Color(0xFFBBF7D0) : const Color(0xFF064E2B)) : p.muted,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: 'Mukta',
          fontSize: 13,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? ink : p.muted,
        ),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      contentTextStyle: TextStyle(fontFamily: 'Mukta', fontSize: 16, color: Colors.white),
      backgroundColor: forest,
    ),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: card, showDragHandle: true),
    dialogTheme: DialogThemeData(backgroundColor: card),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      elevation: 2,
    ),
  );
}
