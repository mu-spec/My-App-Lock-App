import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../design_system/design_system.dart';
import '../../../design_system/ds_palette_override.dart';
import 'premium_setup.dart';

/// Premium midnight setup theme — scoped to first-run presentation only
/// (onboarding steps plus their enrollment and permission-detail routes).
/// The app's chosen theme is never changed.
///
/// The base stays `DsThemes.build(Brightness.light)` so every component
/// metric (button sizing, typography scale) is identical to the reviewed
/// baseline; [PremiumSetup.palette] supplies the approved midnight colors
/// through the scoped palette override and color scheme.
final TextTheme _baseText = DsTypography.buildTextTheme(PremiumSetup.palette);
final TextTheme _setupText = _baseText.copyWith(
  // Phase 2.3A typography roles: display/headings at 700, titles at 600 —
  // avoids the previous excess of 800/900 weights while every pinned
  // fontSize (28/15/14/13) stays exactly as reviewed.
  headlineMedium: _baseText.headlineMedium?.copyWith(
      fontSize: 31,
      fontWeight: FontWeight.w700,
      letterSpacing: -.5,
      height: 1.16),
  headlineSmall: _baseText.headlineSmall?.copyWith(
      fontSize: 28,
      fontWeight: FontWeight.w700,
      letterSpacing: -.4,
      height: 1.18),
  titleLarge: _baseText.titleLarge?.copyWith(
      fontSize: 21, fontWeight: FontWeight.w600, letterSpacing: -.25),
  titleMedium: _baseText.titleMedium?.copyWith(
      fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -.15),
  titleSmall:
      _baseText.titleSmall?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
  bodyMedium: _baseText.bodyMedium?.copyWith(fontSize: 15, height: 1.42),
  bodySmall: _baseText.bodySmall?.copyWith(fontSize: 14, height: 1.38),
  labelMedium: _baseText.labelMedium?.copyWith(fontSize: 13, height: 1.3),
);

final ThemeData onboardingTheme = DsThemes.build(Brightness.light).copyWith(
  colorScheme: PremiumSetup.palette.toColorScheme(),
  scaffoldBackgroundColor: PremiumSetup.palette.background,
  textTheme: _setupText,
  appBarTheme: AppBarTheme(
    backgroundColor: PremiumSetup.palette.background,
    foregroundColor: PremiumSetup.palette.textPrimary,
    elevation: 0,
    iconTheme: IconThemeData(color: PremiumSetup.palette.textPrimary),
    // Pushed setup routes (PIN/pattern) are midnight too: keep the light
    // status-icon treatment there as well.
    systemOverlayStyle: SystemUiOverlayStyle.light,
  ),
  cardTheme: CardThemeData(
    color: PremiumSetup.palette.surface,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: PremiumSetup.palette.border),
    ),
  ),
  dividerTheme: DividerThemeData(color: PremiumSetup.palette.border),
  snackBarTheme: SnackBarThemeData(
    backgroundColor: PremiumSetup.deepPrimary,
    contentTextStyle: _setupText.bodyMedium?.copyWith(
      color: PremiumSetup.palette.textPrimary,
      fontWeight: FontWeight.w600,
    ),
  ),
  // Stage 1 isolation: the shared DsThemes.build base now carries a
  // progress-indicator theme for the redesigned app. First-run presentation
  // keeps its approved spinner resolution exactly as reviewed: value color
  // from the midnight palette's primary, linear track from the scoped
  // color scheme's secondaryContainer (the SDK Year2023 default), and no
  // circular track (Year2023 paints none for indeterminate spinners).
  progressIndicatorTheme: ProgressIndicatorThemeData(
    color: PremiumSetup.palette.primary,
    linearTrackColor: PremiumSetup.palette.toColorScheme().secondaryContainer,
  ),
  extensions: <ThemeExtension<dynamic>>[
    DsPaletteOverride(PremiumSetup.palette, onboardingPresentation: true)
  ],
);
