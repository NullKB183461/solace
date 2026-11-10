import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Theme-aware colours. Read them with `context.palette`.
@immutable
class SolacePalette extends ThemeExtension<SolacePalette> {
  const SolacePalette({
    required this.isDark,
    required this.skyTop,
    required this.skyBottom,
    required this.surface,
    required this.surfaceMuted,
    required this.glass,
    required this.glassBorder,
    required this.border,
    required this.shadow,
    required this.highlight,
    required this.textPrimary,
    required this.textSecondary,
    required this.textOnPrimary,
    required this.primary,
    required this.primaryDeep,
    required this.accent,
    required this.plum,
    required this.gold,
    required this.moonGlow,
    required this.danger,
    required this.success,
    required this.cloudTop,
    required this.cloudBottom,
    required this.skeletonBase,
    required this.skeletonHighlight,
  });

  final bool isDark;
  final Color skyTop, skyBottom;
  final Color surface,
      surfaceMuted,
      glass,
      glassBorder,
      border,
      shadow,
      highlight;
  final Color textPrimary, textSecondary, textOnPrimary;
  final Color primary, primaryDeep, accent, plum, gold, moonGlow;
  final Color danger, success;
  final Color cloudTop, cloudBottom;
  final Color skeletonBase, skeletonHighlight;

  static const light = SolacePalette(
    isDark: false,
    skyTop: SolaceColors.lavender,
    skyBottom: SolaceColors.cream,
    surface: Color(0xF2FFFCF6),
    surfaceMuted: Color(0xB3FFFFFF),
    glass: Color(0x8CFFFFFF),
    glassBorder: Color(0xB3FFFFFF),
    border: Color(0x2E6E4F73),
    shadow: Color(0x1F6E4F73),
    highlight: Color(0xCCFFFFFF),
    textPrimary: SolaceColors.deepOlive,
    textSecondary: Color(0xFF565A2E),
    textOnPrimary: Color(0xFFFFFBF2),
    primary: SolaceColors.moss,
    primaryDeep: SolaceColors.mossDeep,
    accent: SolaceColors.lilac,
    plum: SolaceColors.plum,
    gold: SolaceColors.softGold,
    moonGlow: SolaceColors.moonGlow,
    danger: SolaceColors.rose,
    success: SolaceColors.moss,
    cloudTop: Color(0xD9FFFFFF),
    cloudBottom: Color(0x99D9CEEC),
    skeletonBase: Color(0xFFE6DEEF),
    skeletonHighlight: Color(0xFFF6F1F9),
  );

  static const dark = SolacePalette(
    isDark: true,
    skyTop: Color(0xFF1B1730),
    skyBottom: Color(0xFF2D2644),
    surface: Color(0xF0352D4D),
    surfaceMuted: Color(0x99453C63),
    glass: Color(0x73352D4D),
    glassBorder: Color(0x33D9CEEC),
    border: Color(0x33D9CEEC),
    shadow: Color(0x66000000),
    highlight: Color(0x14FFFFFF),
    textPrimary: Color(0xFFF6EEDF),
    textSecondary: Color(0xFFC9BFDB),
    textOnPrimary: Color(0xFF2A2B12),
    primary: Color(0xFFA9AF5E),
    primaryDeep: Color(0xFF8E9548),
    accent: SolaceColors.lilac,
    plum: Color(0xFFD5B7DB),
    gold: SolaceColors.softGold,
    moonGlow: SolaceColors.moonGlow,
    danger: Color(0xFFE08A92),
    success: Color(0xFFB3B86A),
    cloudTop: Color(0x40D9CEEC),
    cloudBottom: Color(0x1AD9CEEC),
    skeletonBase: Color(0xFF3B3354),
    skeletonHighlight: Color(0xFF4D4468),
  );

  /// Readable accent for text and icons on surfaces.
  Color get accentText => isDark ? primary : primaryDeep;

  @override
  SolacePalette copyWith() => this;

  @override
  SolacePalette lerp(ThemeExtension<SolacePalette>? other, double t) =>
      (other is SolacePalette && t >= 0.5) ? other : this;
}

extension PaletteContext on BuildContext {
  SolacePalette get palette => Theme.of(this).extension<SolacePalette>()!;
  TextTheme get text => Theme.of(this).textTheme;
}
