import 'package:flutter/material.dart';

import '../app/theme/app_colors.dart';

/// Semantic color tokens for the whole app.
///
/// Screens and components never hard-code colors — they read from the
/// [DsPalette] matched to the current brightness (see `context.dsColors`).
/// Brand raw colors live in `app/theme/app_colors.dart`; this layer maps
/// them onto semantic roles (background, surface, border, danger, ...).
class DsPalette {
  const DsPalette({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.primary,
    required this.onPrimary,
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
    required this.onError,
  });

  /// Dark palette — the approved premium identity (cobalt navy + electric
  /// blue), matching the onboarding color identity exactly.
  static const DsPalette dark = DsPalette(
    brightness: Brightness.dark,
    background: AppColors.navy900, // #030D27
    surface: AppColors.navy800, // #061638
    surfaceElevated: AppColors.navy700, // #0A1D43
    border: Color(0xFF183A70),
    textPrimary: AppColors.textPrimary, // #F5F8FF
    textSecondary: AppColors.textSecondary, // #A9BCE0
    primary: AppColors.accent, // #0B48E8
    onPrimary: Colors.white,
    success: AppColors.success,
    warning: AppColors.warning,
    danger: AppColors.danger,
    info: Color(0xFF60A5FA),
    onError: Colors.white,
  );

  /// Light palette — cool-white surfaces with the same electric-blue
  /// identity (intentional premium counterpart, not an inversion).
  static const DsPalette light = DsPalette(
    brightness: Brightness.light,
    // Stage 8: matches the approved light screen gradient top
    // (#F2F6FC → #ECEFF8); the legacy #F3F5FB scaffold tint is gone.
    background: Color(0xFFF2F6FC),
    surface: Colors.white,
    surfaceElevated: Color(0xFFE9EEF8),
    border: Color(0xFFD6DDF0),
    textPrimary: Color(0xFF141B36),
    textSecondary: Color(0xFF5B6688),
    primary: Color(0xFF0B48E8),
    onPrimary: Colors.white,
    success: Color(0xFF059669),
    warning: Color(0xFFD97706),
    danger: Color(0xFFDC2626),
    info: Color(0xFF2563EB),
    onError: Colors.white,
  );

  final Brightness brightness;

  // Surfaces
  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color border;

  // Text
  final Color textPrimary;
  final Color textSecondary;

  // Accent
  final Color primary;
  final Color onPrimary;

  // Status tones
  final Color success;
  final Color warning;
  final Color danger;
  final Color info;
  final Color onError;

  /// Material [ColorScheme] built from these tokens.
  ColorScheme toColorScheme() {
    final ColorScheme base = brightness == Brightness.dark
        ? ColorScheme.dark(
            primary: primary,
            onPrimary: onPrimary,
            secondary: primary,
            onSecondary: onPrimary,
            error: danger,
            onError: onError,
            surface: surface,
            onSurface: textPrimary,
            outline: border,
            surfaceContainerHighest: surfaceElevated,
          )
        : ColorScheme.light(
            primary: primary,
            onPrimary: onPrimary,
            secondary: primary,
            onSecondary: onPrimary,
            error: danger,
            onError: onError,
            surface: surface,
            onSurface: textPrimary,
            outline: border,
            surfaceContainerHighest: surfaceElevated,
          );
    return base.copyWith(errorContainer: danger.withValues(alpha: 0.15));
  }
}
