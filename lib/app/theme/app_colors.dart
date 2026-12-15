import 'package:flutter/material.dart';

/// Brand palette for Smart App Lock (dark-first design).
///
/// Approved premium identity: deep cobalt-navy surfaces with an electric
/// blue accent (the onboarding color identity — no legacy mint/teal).
/// Semantic helpers below map to lock semantics: green = allowed/unlocked,
/// red = blocked/locked.
abstract final class AppColors {
  // Brand surfaces (approved identity)
  static const Color navy900 = Color(0xFF030D27); // scaffold background
  static const Color navy800 = Color(0xFF061638); // primary surface
  static const Color navy700 = Color(0xFF0A1D43); // card surface
  static const Color navy600 = Color(0xFF0F2452); // elevated surfaces

  // Accent (electric blue identity)
  static const Color accent = Color(0xFF0B48E8); // electric blue
  static const Color accentDim = Color(0xFF078BFF); // bright blue

  // Text
  static const Color textPrimary = Color(0xFFF5F8FF);
  static const Color textSecondary = Color(0xFFA9BCE0);

  // Semantics
  static const Color success = Color(0xFF34D399);
  static const Color danger = Color(0xFFF87171);
  static const Color warning = Color(0xFFFBBF24);
}
