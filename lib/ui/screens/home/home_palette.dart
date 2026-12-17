import 'package:flutter/material.dart';

/// Phase 1 — approved "Obsidian & Sapphire" palette.
///
/// Scoped strictly to the Home dashboard and the shared bottom navigation
/// so no unapproved screen is unintentionally redesigned. The exact base
/// colors come from the approved reference; Light/System theme switching
/// keeps working everywhere else (other screens remain fully theme-aware).
abstract final class HomePalette {
  /// Screen background (obsidian).
  static const Color background = Color(0xFF101318);

  /// Card surface (sapphire charcoal).
  static const Color card = Color(0xFF1B2029);

  /// Hairline borders and separators.
  static const Color border = Color(0xFF303844);

  /// Primary Sapphire — indicators, icon ink, accents.
  static const Color primary = Color(0xFF3978F5);

  /// Compatible deeper sapphire for filled buttons and the nav indicator
  /// finish, so white 15–16sp semibold button text keeps AA contrast.
  static const Color primaryDeep = Color(0xFF2F66D8);

  /// Primary text.
  static const Color textPrimary = Color(0xFFF4F6FA);

  /// Secondary text and inactive navigation ink.
  static const Color textSecondary = Color(0xFFA7B1C0);

  /// Genuine verified-success indicator.
  static const Color success = Color(0xFF34C759);

  /// Genuine attention indicator (bulb, findings).
  static const Color warning = Color(0xFFF5A623);

  /// Genuine at-risk indicator.
  static const Color danger = Color(0xFFF87171);
}
