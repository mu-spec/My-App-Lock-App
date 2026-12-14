import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';

/// Premium first-run palette: the locked midnight identity mapped onto
/// design-system semantic roles for every setup surface (Groups A–G).
///
/// Design decisions:
///  * `brightness` stays [Brightness.light] because setup keeps the light
///    base theme — component metrics (buttons, typography) are unchanged;
///    only colors are premium, and the palette override scopes them to
///    onboarding routes and their enrollment/detail routes.
///  * `primary` uses the Primary light token (#078BFF) as the interactive
///    tint so outline/ghost controls stay legible on midnight navy. The
///    deep Primary token (#0B48E8) remains the brand fill for gradients,
///    glows and depth surfaces (see [deepPrimary]).
abstract final class PremiumSetup {
  /// Deep brand fill — gradients, glows, snackbar, selected surfaces.
  static const Color deepPrimary = PremiumTokens.primary;

  /// Interactive accent on midnight surfaces (Primary light token).
  static const Color accent = PremiumTokens.primaryLight;

  /// Atmospheric cyan — illustration light, eyebrows, subtle emphasis.
  static const Color cyan = PremiumTokens.cyanAccent;

  static const DsPalette palette = DsPalette(
    brightness: Brightness.light,
    background: PremiumTokens.background,
    surface: PremiumTokens.surface,
    surfaceElevated: PremiumTokens.card,
    border: PremiumTokens.border,
    textPrimary: PremiumTokens.textPrimary,
    textSecondary: PremiumTokens.textSecondary,
    primary: PremiumTokens.primaryLight,
    onPrimary: PremiumTokens.textPrimary,
    success: PremiumTokens.success,
    warning: PremiumTokens.warning,
    danger: PremiumTokens.danger,
    info: PremiumTokens.info,
    onError: PremiumTokens.background,
  );
}
