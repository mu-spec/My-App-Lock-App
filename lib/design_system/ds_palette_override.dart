import 'package:flutter/material.dart';
import 'ds_palette.dart';

/// Optional scoped palette. Themes without this extension keep their defaults.
///
/// [onboardingPresentation] is the explicit presentation marker: a palette
/// override alone never changes a screen — gradient buttons, keypad shading
/// and PIN-dot styling key on this flag (and palette identity) so only the
/// intended onboarding context receives the scoped treatment. Operational
/// screens that adopt the premium palette without the marker are unaffected.
class DsPaletteOverride extends ThemeExtension<DsPaletteOverride> {
  const DsPaletteOverride(this.palette, {this.onboardingPresentation = false});

  final DsPalette palette;

  /// True only when installed by the onboarding presentation theme.
  final bool onboardingPresentation;

  @override
  DsPaletteOverride copyWith(
          {DsPalette? palette, bool? onboardingPresentation}) =>
      DsPaletteOverride(
        palette ?? this.palette,
        onboardingPresentation:
            onboardingPresentation ?? this.onboardingPresentation,
      );

  @override
  DsPaletteOverride lerp(covariant DsPaletteOverride? other, double t) =>
      t < .5 || other == null ? this : other;
}
