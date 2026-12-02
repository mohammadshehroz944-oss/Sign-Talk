// Keep the SDK Material import compatible with Flutter 3.38+ installations.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

abstract final class SignColors {
  static const navy = Color(0xff080f1c);
  static const surface = Color(0xff0f1826);
  static const teal = Color(0xff0bbba8);
  static const blue = Color(0xff3e6bff);
  static const purple = Color(0xffa580ef);
  static const muted = Color(0xff8190ad);
  static const gradient = LinearGradient(
    colors: [teal, Color(0xff219eca), blue],
  );
}

ThemeData signTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: SignColors.teal,
        brightness: brightness,
      ).copyWith(
        primary: dark ? SignColors.teal : const Color(0xff00796c),
        surface: dark ? SignColors.surface : Colors.white,
        onSurface: dark ? const Color(0xffe9edf7) : const Color(0xff142034),
        onSurfaceVariant: dark ? SignColors.muted : const Color(0xff55627a),
        outlineVariant: dark
            ? const Color(0xff263144)
            : const Color(0xffced7e5),
      );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: dark ? SignColors.navy : const Color(0xfff2f6fb),
    fontFamily: 'Roboto',
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: TextStyle(color: scheme.onInverseSurface),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    textTheme: TextTheme(
      headlineLarge: TextStyle(
        fontSize: 30,
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),
      titleLarge: TextStyle(
        fontSize: 21,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),
      titleMedium: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w500,
        color: scheme.onSurface,
      ),
      bodyLarge: TextStyle(fontSize: 16, color: scheme.onSurface),
      bodyMedium: TextStyle(
        fontSize: 14,
        height: 1.5,
        color: scheme.onSurfaceVariant,
      ),
    ),
  );
}
