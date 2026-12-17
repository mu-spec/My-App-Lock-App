import 'package:flutter/material.dart';

/// Phase 1 — approved Home palette with two neutral variants:
///
/// * [dark] (default) — the exact approved "Obsidian & Sapphire"
///   reference hexes.
/// * [light] — an appropriate neutral white/graphite counterpart so the
///   Light and System theme preferences keep rendering correctly on Home
///   and on the shared bottom navigation.
///
/// The palette is scoped strictly to Home and the shell navigation; no
/// unapproved screen imports it. Sapphire `#3978F5` stays the brand
/// accent (icons, indicator, tints) in both variants.
class HomePalette {
  const HomePalette({
    required this.brightness,
    required this.background,
    required this.card,
    required this.border,
    required this.primary,
    required this.primaryDeep,
    required this.textPrimary,
    required this.textSecondary,
    required this.success,
    required this.warning,
    required this.danger,
  });

  /// Resolves the variant from the ACTIVE theme (System/Light/Dark all
  /// flow through `Theme.of(context).brightness`; Dark is the default
  /// ThemeData fallback).
  factory HomePalette.of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.light ? light : dark;

  /// Dark (default) — approved reference values.
  static const HomePalette dark = HomePalette(
    brightness: Brightness.dark,
    background: Color(0xFF101318),
    card: Color(0xFF1B2029),
    border: Color(0xFF303844),
    primary: Color(0xFF3978F5),
    primaryDeep: Color(0xFF2F66D8),
    textPrimary: Color(0xFFF4F6FA),
    textSecondary: Color(0xFFA7B1C0),
    success: Color(0xFF34C759),
    warning: Color(0xFFF5A623),
    danger: Color(0xFFF87171),
  );

  /// Light — neutral white/graphite surfaces with graphite ink; every
  /// text pair keeps ≥4.5:1 on its own surface (verified in the
  /// Phase 1 regression test). Sapphire stays the brand accent.
  static const HomePalette light = HomePalette(
    brightness: Brightness.light,
    background: Color(0xFFF4F6F9),
    card: Color(0xFFFFFFFF),
    border: Color(0xFFDDE2EA),
    primary: Color(0xFF3978F5),
    primaryDeep: Color(0xFF2F66D8),
    textPrimary: Color(0xFF1B2029),
    textSecondary: Color(0xFF5A6472),
    success: Color(0xFF157A44),
    warning: Color(0xFF9E5A00),
    danger: Color(0xFFC43B3B),
  );

  /// Filled-button gradient (both variants). White on `#3978F5` is only
  /// ≈4.05:1, so the button fill uses these deeper brand-compatible
  /// sapphire stops — worst-stop contrast with white is ≈5.2:1, keeping
  /// the entire gradient at or above 4.5:1 while `#3978F5` remains the
  /// accent ink for icons, indicators and tints.
  static const Color buttonFill = Color(0xFF2F66D8);
  static const Color buttonFillDeep = Color(0xFF2756BC);

  final Brightness brightness;
  final Color background;
  final Color card;
  final Color border;
  final Color primary;
  final Color primaryDeep;
  final Color textPrimary;
  final Color textSecondary;
  final Color success;
  final Color warning;
  final Color danger;
}
