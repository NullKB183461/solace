import 'package:flutter/material.dart';

import '../typography/app_typography.dart';
import 'app_palette.dart';

/// Material 3 foundation + Solace's own surfaces. Scaffolds are transparent
/// because the dreamy sky is painted once behind the whole app.
class AppTheme {
  static ThemeData get light => _build(SolacePalette.light, Brightness.light);
  static ThemeData get dark => _build(SolacePalette.dark, Brightness.dark);

  static ThemeData _build(SolacePalette p, Brightness brightness) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: ColorScheme.fromSeed(
        seedColor: p.primary,
        brightness: brightness,
      ),
    );
    final text = AppTypography.textTheme(p);

    return base.copyWith(
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: Colors.transparent,
      textTheme: text,
      primaryTextTheme: text,
      iconTheme: IconThemeData(color: p.textPrimary),
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      dividerColor: p.border,
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.primary,
        selectionColor: p.primary.withValues(alpha: 0.28),
        selectionHandleColor: p.primary,
      ),
      extensions: <ThemeExtension<dynamic>>[p],
    );
  }
}
