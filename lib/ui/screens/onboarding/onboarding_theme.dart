import 'package:flutter/material.dart';
import '../../../design_system/design_system.dart';
import '../../../design_system/ds_palette_override.dart';
import 'classic_slate.dart';

/// Classic Slate is confined to first-run setup and its detail routes.
final TextTheme _baseText = DsTypography.buildTextTheme(ClassicSlate.palette);
final TextTheme _setupText = _baseText.copyWith(
  headlineMedium: _baseText.headlineMedium?.copyWith(
      fontSize: 31,
      fontWeight: FontWeight.w800,
      letterSpacing: -.5,
      height: 1.16),
  headlineSmall: _baseText.headlineSmall?.copyWith(
      fontSize: 28,
      fontWeight: FontWeight.w800,
      letterSpacing: -.4,
      height: 1.18),
  titleLarge: _baseText.titleLarge?.copyWith(
      fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: -.25),
  titleMedium: _baseText.titleMedium?.copyWith(
      fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: -.15),
  titleSmall:
      _baseText.titleSmall?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
  bodyMedium: _baseText.bodyMedium?.copyWith(fontSize: 15, height: 1.42),
  bodySmall: _baseText.bodySmall?.copyWith(fontSize: 14, height: 1.38),
  labelMedium: _baseText.labelMedium?.copyWith(fontSize: 13, height: 1.3),
);

final ThemeData onboardingTheme = DsThemes.build(Brightness.light).copyWith(
  colorScheme: ClassicSlate.palette.toColorScheme(),
  scaffoldBackgroundColor: ClassicSlate.background,
  textTheme: _setupText,
  appBarTheme: const AppBarTheme(
      backgroundColor: ClassicSlate.background,
      foregroundColor: ClassicSlate.text,
      elevation: 0),
  cardTheme: CardThemeData(
    color: ClassicSlate.card,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: ClassicSlate.accent.withValues(alpha: .3)),
    ),
  ),
  dividerTheme:
      DividerThemeData(color: ClassicSlate.accent.withValues(alpha: .3)),
  snackBarTheme: const SnackBarThemeData(
    backgroundColor: ClassicSlate.primary,
    contentTextStyle: TextStyle(color: ClassicSlate.card),
  ),
  extensions: <ThemeExtension<dynamic>>[
    const DsPaletteOverride(ClassicSlate.palette)
  ],
);
