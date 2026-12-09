import 'package:flutter/material.dart';
import '../../../design_system/design_system.dart';

/// Scoped visual tokens for first-run presentation only.
abstract final class ClassicSlate {
  static const Color primary = Color(0xFF475569);
  static const Color primaryLight = Color(0xFF64748B);
  static const Color accent = Color(0xFF94A3B8);
  static const Color surface = Color(0xFFF1F5F9);
  static const Color background = Color(0xFFF8FAFC);
  static const Color card = Color(0xFFFFFFFF);
  static const Color text = Color(0xFF0F172A);
  static const Color secondary = Color(0xFF64748B);
  static const Color warning = Color(0xFFF59E0B);

  static const DsPalette palette = DsPalette(
    brightness: Brightness.light,
    background: background,
    surface: card,
    surfaceElevated: surface,
    border: accent,
    textPrimary: text,
    textSecondary: secondary,
    primary: primary,
    onPrimary: card,
    success: primary,
    warning: warning,
    danger: warning,
    info: primary,
    onError: text,
  );
}
