import 'dart:ui';

import '../../data/models/app_security_level.dart';

/// Presentation-only colour mapping for the per-app security levels
/// (Standard / Sensitive / Critical).
///
/// Phase 3B: one central place so Home, Apps and Security render the SAME
/// colour for the SAME level. The mapping is visual only — it never reads,
/// writes or changes a saved level, a native-enforced level, or any
/// classification logic (`AppSecurityLevel` itself carries no colour).
///
/// Base mapping (approved Phase 3A.1 design):
///   * Standard → `#60A5FA` (informational blue)
///   * Sensitive → `#F59E0B` (caution amber)
///   * Critical → `#F87171` (strictest red)
/// The blue→amber→red ramp reads as increasing strictness and deliberately
/// avoids success-green, which means "all checks passed", not "a level".
///
/// Light mode adapts the inks to the app's established light semantic
/// colours (`#2563EB` / `#D97706` / `#DC2626`) for readable contrast on
/// white surfaces; the dark mode uses the approved hexes exactly.
abstract final class AppLevelColors {
  /// Approved dark-mode hexes — also used for graphical fills (bars, dots)
  /// in both modes, where the large area keeps them legible.
  static const Color standard = Color(0xFF60A5FA);
  static const Color sensitive = Color(0xFFF59E0B);
  static const Color critical = Color(0xFFF87171);

  /// Light-mode text/dot inks (established light semantic colours).
  static const Color standardLight = Color(0xFF2563EB);
  static const Color sensitiveLight = Color(0xFFD97706);
  static const Color criticalLight = Color(0xFFDC2626);

  /// Fill colour for bars, segments and dots (identical in both modes).
  static Color fill(AppSecurityLevel level) => switch (level) {
        AppSecurityLevel.standard => standard,
        AppSecurityLevel.sensitive => sensitive,
        AppSecurityLevel.critical => critical,
      };

  /// Ink colour for labels and legends, adapted to [brightness] for
  /// contrast (dark = approved hexes, light = darker equivalents).
  static Color ink(AppSecurityLevel level, Brightness brightness) {
    if (brightness == Brightness.dark) return fill(level);
    return switch (level) {
      AppSecurityLevel.standard => standardLight,
      AppSecurityLevel.sensitive => sensitiveLight,
      AppSecurityLevel.critical => criticalLight,
    };
  }
}
