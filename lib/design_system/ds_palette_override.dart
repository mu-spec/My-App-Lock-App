import 'package:flutter/material.dart';
import 'ds_palette.dart';

/// Optional scoped palette. Themes without this extension keep their defaults.
class DsPaletteOverride extends ThemeExtension<DsPaletteOverride> {
  const DsPaletteOverride(this.palette);
  final DsPalette palette;

  @override
  DsPaletteOverride copyWith({DsPalette? palette}) =>
      DsPaletteOverride(palette ?? this.palette);

  @override
  DsPaletteOverride lerp(covariant DsPaletteOverride? other, double t) =>
      t < .5 || other == null ? this : other;
}
