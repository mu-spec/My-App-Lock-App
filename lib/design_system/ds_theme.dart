import 'package:flutter/material.dart';

import 'ds_palette.dart';
import 'ds_radii.dart';
import 'ds_typography.dart';

/// Theme builders — the light/dark foundations of the app.
///
/// Both themes are generated from the same token set ([DsPalette]), so
/// light and dark can never drift apart. `AppTheme` in `app/theme/` is a
/// thin wrapper around these builders.
abstract final class DsThemes {
  static ThemeData build(Brightness brightness) {
    final DsPalette palette =
        brightness == Brightness.dark ? DsPalette.dark : DsPalette.light;
    final ColorScheme scheme = palette.toColorScheme();

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: palette.background,
      textTheme: DsTypography.buildTextTheme(palette),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        centerTitle: false,
        elevation: 0,
        titleTextStyle: TextStyle(
          fontSize: 20,
          // Screen-heading role: never heavier than 700.
          fontWeight: FontWeight.w700,
          color: palette.textPrimary,
        ),
      ),
      // Low-contrast action links: the default TextButton inherits
      // `primary` (#0B48E8), which is a fill color — as text on navy it
      // fails contrast. Action links use the palette's accessible info
      // blue instead (#60A5FA dark / #2563EB light); disabled links stay
      // visibly disabled.
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith<Color>(
            (Set<WidgetState> states) => states.contains(WidgetState.disabled)
                ? palette.textSecondary.withValues(alpha: 0.6)
                : palette.info,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DsRadii.lg),
          side: BorderSide(color: palette.border.withValues(alpha: 0.6)),
        ),
      ),
      // Concept-spec bottom navigation: solid electric-blue rounded-square
      // tile behind the selected glyph, white selected icon, muted inactive.
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: palette.surface,
        height: 68,
        indicatorColor: palette.primary,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DsRadii.md),
        ),
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>(
          (Set<WidgetState> states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected)
                ? Colors.white
                : palette.textSecondary,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>(
          (Set<WidgetState> states) => TextStyle(
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? (palette.brightness == Brightness.dark
                    ? Colors.white
                    : palette.primary)
                : palette.textSecondary,
          ),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: palette.border.withValues(alpha: 0.5),
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: palette.surfaceElevated,
        contentTextStyle: TextStyle(color: palette.textPrimary, fontSize: 14),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DsRadii.md),
        ),
      ),
      // Premium component foundations (blue switch/checkbox/radio, premium
      // dialog/sheet surfaces, blue progress + text selection).
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith<Color?>(
          (Set<WidgetState> states) => states.contains(WidgetState.selected)
              ? palette.primary
              : palette.border,
        ),
        thumbColor: WidgetStateProperty.resolveWith<Color?>(
          (Set<WidgetState> states) => states.contains(WidgetState.selected)
              ? Colors.white
              : palette.textSecondary,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith<Color?>(
          (Set<WidgetState> states) => states.contains(WidgetState.selected)
              ? palette.primary
              : palette.border,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith<Color?>(
          (Set<WidgetState> states) => states.contains(WidgetState.selected)
              ? palette.primary
              : Colors.transparent,
        ),
        // Installed SDK: CheckboxThemeData.checkColor is
        // WidgetStateProperty<Color?>? — the check mark stays white in
        // every state (same approved appearance as before).
        checkColor: const WidgetStatePropertyAll<Color?>(Colors.white),
        side: BorderSide(color: palette.border, width: 1.5),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith<Color?>(
          (Set<WidgetState> states) => states.contains(WidgetState.selected)
              ? palette.primary
              : palette.textSecondary,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DsRadii.lg),
          side: BorderSide(color: palette.border.withValues(alpha: 0.7)),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(DsRadii.xl),
          ),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: palette.primary,
        linearTrackColor: palette.border,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: palette.primary,
        selectionColor: palette.primary.withValues(alpha: 0.30),
        selectionHandleColor: palette.primary,
      ),
    );
  }
}
