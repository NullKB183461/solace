import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_palette.dart';

/// Cormorant Garamond for elegant headings, Nunito (rounded) for everything else.
class AppTypography {
  static TextTheme textTheme(SolacePalette p) {
    TextStyle serif(double size, FontWeight weight, {double height = 1.12}) =>
        GoogleFonts.cormorantGaramond(
          fontSize: size,
          fontWeight: weight,
          height: height,
          color: p.textPrimary,
        );

    TextStyle sans(
      double size,
      FontWeight weight, {
      double height = 1.4,
      double spacing = 0,
      Color? color,
    }) => GoogleFonts.nunito(
      fontSize: size,
      fontWeight: weight,
      height: height,
      letterSpacing: spacing,
      color: color ?? p.textPrimary,
    );

    return TextTheme(
      displaySmall: serif(40, FontWeight.w600),
      headlineLarge: serif(34, FontWeight.w600),
      headlineMedium: serif(29, FontWeight.w600),
      headlineSmall: serif(24, FontWeight.w600),
      titleLarge: sans(19, FontWeight.w700),
      titleMedium: sans(16, FontWeight.w700),
      titleSmall: sans(14, FontWeight.w700),
      bodyLarge: sans(16, FontWeight.w400, height: 1.6),
      bodyMedium: sans(14, FontWeight.w400, height: 1.5),
      bodySmall: sans(12.5, FontWeight.w400, color: p.textSecondary),
      labelLarge: sans(15, FontWeight.w700, spacing: 0.2),
      labelMedium: sans(13, FontWeight.w700),
      labelSmall: sans(
        11.5,
        FontWeight.w600,
        spacing: 0.3,
        color: p.textSecondary,
      ),
    );
  }
}
