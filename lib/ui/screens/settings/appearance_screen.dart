import 'package:flutter/material.dart';

import '../../../app/theme/theme_preference.dart';
import '../../../design_system/design_system.dart';

/// Settings module: the dedicated Appearance destination.
///
/// Physical-device correction: the previous selector was an ExpansionTile
/// nested inside the Settings card — a three-across `Expanded` row under
/// `CrossAxisAlignment.stretch` inside an animated clip, with an infinite
/// width box and an app-wide synchronous theme rebuild on the same tap
/// path — and opening it broke the Settings screen on device. This pushed
/// route gives each genuine choice one stable full-width row (board
/// layout: Theme heading -> System / Light / Dark -> default caption).
///
/// System, Light and Dark are exactly the existing
/// [AppThemePreference] values persisted under `pref.theme.mode`; Dark
/// remains the default. Presentation only: no authentication, native
/// shield or security policy is read or changed here.
class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});

  static const String routeName = '/settings/appearance';

  static Route<void> route() => MaterialPageRoute<void>(
        settings: const RouteSettings(name: routeName),
        builder: (_) => const AppearanceScreen(),
      );

  /// User-facing label for each genuine choice (also shown as the
  /// Settings row value).
  static const Map<AppThemePreference, String> themeLabels =
      <AppThemePreference, String>{
    AppThemePreference.system: 'System',
    AppThemePreference.light: 'Light',
    AppThemePreference.dark: 'Dark',
  };

  @override
  Widget build(BuildContext context) {
    final ThemePreferenceController? scope =
        ThemePreferenceScope.maybeOf(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Appearance'),
        backgroundColor: dark ? const Color(0xFF061638) : null,
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: dark
                    ? const <Color>[Color(0xFF061638), Color(0xFF030D27)]
                    : const <Color>[Color(0xFFF2F6FC), Color(0xFFECEFF8)])),
        child: scope == null
            ? const SizedBox.expand()
            : ValueListenableBuilder<AppThemePreference>(
                valueListenable: scope,
                builder: (BuildContext context, AppThemePreference selected,
                        Widget? _) =>
                    ListView(
                  padding: DsInsets.screen,
                  children: <Widget>[
                    const DsSectionTitle('Theme'),
                    const SizedBox(height: DsSpacing.md),
                    Column(
                      key: const Key('settings_theme_selector'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (final (int i, AppThemePreference p)
                            in AppThemePreference.values.indexed) ...<Widget>[
                          if (i > 0) const SizedBox(height: DsSpacing.sm),
                          _ThemeOption(
                            key: Key('theme_option_${p.id}'),
                            preference: p,
                            label: themeLabels[p]!,
                            subtitle: switch (p) {
                              AppThemePreference.system => 'Follow device',
                              _ => null,
                            },
                            selected: selected == p,
                            onTap: () => _select(context, scope, p),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: DsSpacing.md),
                    Text(
                      'Dark is the default.',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: context.dsColors.textSecondary),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  /// Applies the choice at once through the existing controller and saves
  /// it; a failed save is reported without undoing the applied theme.
  Future<void> _select(BuildContext context, ThemePreferenceController c,
      AppThemePreference p) async {
    final ScaffoldMessengerState? messenger =
        ScaffoldMessenger.maybeOf(context);
    final bool saved = await c.select(p);
    if (!saved && c.store != null) {
      messenger?.showSnackBar(const SnackBar(
        content: Text('Theme applied, but it could not be saved.'),
      ));
    }
  }
}

/// One appearance choice: a full-width premium row with icon, label,
/// optional supporting line and a genuine radio-style selected state.
class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    super.key,
    required this.preference,
    required this.label,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });
  final AppThemePreference preference;
  final String label;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final DsPalette palette = context.dsColors;
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color surface = dark ? const Color(0xFF0A1D43) : Colors.white;
    final Color border =
        dark ? const Color(0xFF183A70) : const Color(0xFFC5D6EC);
    return Semantics(
      container: true,
      selected: selected,
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: selected ? palette.primary.withValues(alpha: .14) : surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DsRadii.lg),
          side: BorderSide(
            color: selected ? palette.primary : border,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(DsRadii.lg),
          child: ConstrainedBox(
            // Settings-row role: a full 64dp touch target.
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: DsSpacing.lg, vertical: DsSpacing.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Icon(
                    switch (preference) {
                      AppThemePreference.system => Icons.smartphone,
                      AppThemePreference.light => Icons.wb_sunny_outlined,
                      AppThemePreference.dark => Icons.nightlight_round,
                    },
                    size: 24,
                    color: selected
                        ? PremiumTokens.primaryLight
                        : palette.textSecondary,
                  ),
                  const SizedBox(width: DsSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          label,
                          style: TextStyle(
                            // Card/row-title role: 15sp / w600.
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                            color: palette.textPrimary,
                          ),
                        ),
                        if (subtitle != null) ...<Widget>[
                          const SizedBox(height: DsSpacing.xs),
                          Text(
                            subtitle!,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: palette.textSecondary),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unselected,
                    size: 24,
                    color: selected
                        ? PremiumTokens.primaryLight
                        : palette.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
