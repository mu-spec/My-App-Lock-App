import 'package:flutter/material.dart';

import '../app/theme/app_theme.dart';
import 'ds_palette.dart';
import 'ds_palette_override.dart';
import 'ds_typography.dart';

/// Premium midnight-navy identity — the centralized design tokens for the
/// whole application.
///
/// This is the restored brand foundation (midnight navy, electric blue and
/// cyan). Screens read semantic roles through [palette] (or
/// `context.dsColors` under a [DsPaletteOverride]); raw values live here so
/// later milestones can restyle the app without touching literals.
///
/// Phase 1 applies it to Splash and Welcome only — unrelated screens keep
/// their current presentation until their dedicated milestone.
abstract final class PremiumTokens {
  // ---------------------------------------------------------------------
  // Raw brand colors (spec-locked).
  // ---------------------------------------------------------------------

  /// App background — deep midnight navy.
  static const Color background = Color(0xFF030D27);

  /// Secondary surfaces (sheets, insets, tracks).
  static const Color surface = Color(0xFF061638);

  /// Cards and elevated blocks.
  static const Color card = Color(0xFF0A1D43);

  /// Primary action / brand blue.
  static const Color primary = Color(0xFF0B48E8);

  /// Lifted primary — gradients and highlights.
  static const Color primaryLight = Color(0xFF078BFF);

  /// Cyan accent — glow, emphasis, artwork light.
  static const Color cyanAccent = Color(0xFF20D5F5);

  /// Primary text on dark surfaces.
  static const Color textPrimary = Color(0xFFF5F8FF);

  /// Secondary text on dark surfaces.
  static const Color textSecondary = Color(0xFFA9BCE0);

  /// Hairlines and outlines.
  static const Color border = Color(0xFF183A70);

  /// Warning tone (spec token).
  static const Color warning = Color(0xFFF59E0B);

  // Semantic helpers not called out as spec tokens reuse the established
  // app semantics so status colors stay consistent app-wide.
  static const Color success = Color(0xFF34D399);
  static const Color danger = Color(0xFFF87171);
  static const Color info = primaryLight;

  // ---------------------------------------------------------------------
  // Semantic palette + theme foundation for later milestones.
  // ---------------------------------------------------------------------

  /// The dark premium palette mapped onto design-system semantic roles.
  static const DsPalette palette = DsPalette(
    brightness: Brightness.dark,
    background: background,
    surface: surface,
    surfaceElevated: card,
    border: border,
    textPrimary: textPrimary,
    textSecondary: textSecondary,
    primary: primary,
    onPrimary: Color(0xFFFFFFFF),
    success: success,
    warning: warning,
    danger: danger,
    info: info,
    onError: Color(0xFFFFFFFF),
  );

  /// A full [ThemeData] carrying the premium identity.
  ///
  /// Later milestones can wrap screens in this theme; Phase 1 paints the
  /// Splash and Welcome surfaces directly from [palette] so no unrelated
  /// screen changes behavior.
  static ThemeData get theme {
    final ThemeData base = AppTheme.dark;
    return base.copyWith(
      scaffoldBackgroundColor: background,
      colorScheme: palette.toColorScheme(),
      textTheme: DsTypography.buildTextTheme(palette),
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: textPrimary,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: border),
        ),
      ),
      dividerTheme: DividerThemeData(color: border),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: card,
        contentTextStyle:
            DsTypography.buildTextTheme(palette).bodyMedium ??
                const TextStyle(color: textPrimary),
      ),
      extensions: <ThemeExtension<dynamic>>[
        const DsPaletteOverride(palette),
      ],
    );
  }
}
