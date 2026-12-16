import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../app/theme/theme_preference.dart';
import '../../../design_system/design_system.dart';
import '../../widgets/premium_icon_tile.dart';
import 'about_screen.dart';
import 'notification_settings_screen.dart';

/// Settings tab: Appearance & theme, Notifications, About & support.
///
/// Every control performs a real action. Language selection and Backup &
/// restore are intentionally absent (postponed / pending a separate
/// security approval). Building this tab reads nothing from Android; the
/// notification statuses are read only when the Notifications screen is
/// opened.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const String description = 'App settings';

  static const String supportingDescription =
      'Customize Smart App Lock for you.';

  static const Map<AppThemePreference, String> themeLabels =
      <AppThemePreference, String>{
    AppThemePreference.system: 'System default',
    AppThemePreference.light: 'Light',
    AppThemePreference.dark: 'Dark',
  };

  @override
  Widget build(BuildContext context) {
    final ThemePreferenceController? theme =
        ThemePreferenceScope.maybeOf(context);
    final bool hasContainer = AppScope.maybeOf(context) != null;
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: dark
                  ? const <Color>[Color(0xFF061638), Color(0xFF030D27)]
                  : const <Color>[Color(0xFFF2F6FC), Color(0xFFECEFF8)])),
      child: SafeArea(
        child: ListView(
          key: const Key('settings_list'),
          padding: DsInsets.screen,
          children: <Widget>[
            Text(
              description,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: DsSpacing.xs),
            Text(
              supportingDescription,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: context.dsColors.textSecondary),
            ),
            const SizedBox(height: DsSpacing.md),
            // Approved realistic artwork for Settings.
            Center(
              child: ExcludeSemantics(
                child: Image.asset(
                  'assets/premium_3d/art_settings.png',
                  height: 84,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                  gaplessPlayback: true,
                ),
              ),
            ),
            const SizedBox(height: DsSpacing.md),
            const DsSectionTitle('Appearance'),
            const SizedBox(height: DsSpacing.sm),
            if (theme != null) _ThemeCard(controller: theme),
            const SizedBox(height: DsSpacing.lg),
            _SettingsTile(
              key: const Key('settings_notifications'),
              icon: Icons.notifications_active_rounded,
              title: 'Notifications',
              subtitle: hasContainer
                  ? 'Manage notification settings'
                  : 'Not available',
              onTap: hasContainer
                  ? () => Navigator.of(context).push<void>(
                        NotificationSettingsScreen.route(),
                      )
                  : null,
            ),
            const SizedBox(height: DsSpacing.lg),
            const DsSectionTitle('About & support'),
            const SizedBox(height: DsSpacing.sm),
            _SettingsTile(
              key: const Key('settings_about'),
              icon: Icons.info_rounded,
              title: 'About Smart App Lock',
              subtitle: 'Version and app information',
              onTap: () =>
                  Navigator.of(context).push<void>(AboutScreen.route()),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile(
      {super.key,
      required this.icon,
      required this.title,
      required this.subtitle,
      required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return DsCard(
      onTap: onTap,
      color: dark ? const Color(0xFF0A1D43) : Colors.white,
      borderColor: dark ? const Color(0xFF183A70) : const Color(0xFFC5D6EC),
      padding: const EdgeInsets.all(12),
      child: Row(children: <Widget>[
        _SettingsIcon(icon),
        const SizedBox(width: 12),
        Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
              Text(title,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(subtitle,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: context.dsColors.textSecondary)),
            ])),
        Icon(Icons.chevron_right_rounded,
            color: context.dsColors.textSecondary),
      ]),
    );
  }
}

class _SettingsIcon extends StatelessWidget {
  const _SettingsIcon(this.icon);
  final IconData icon;
  @override
  Widget build(BuildContext context) =>
      PremiumIconTile(icon: icon, size: 44, accent: context.dsColors.primary);
}

class _ThemeCard extends StatelessWidget {
  const _ThemeCard({required this.controller});

  final ThemePreferenceController controller;

  Future<void> _select(BuildContext context, AppThemePreference p) async {
    final ScaffoldMessengerState? messenger =
        ScaffoldMessenger.maybeOf(context);
    final bool saved = await controller.select(p);
    if (!saved && controller.store != null) {
      messenger?.showSnackBar(const SnackBar(
        content: Text('Theme applied, but it could not be saved.'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppThemePreference>(
      valueListenable: controller,
      builder: (context, selected, _) => DsCard(
        key: const Key('settings_theme_card'),
        padding: EdgeInsets.zero,
        color: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF0A1D43)
            : Colors.white,
        borderColor: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF183A70)
            : const Color(0xFFC5D6EC),
        child: ExpansionTile(
          key: const Key('settings_theme_toggle'),
          tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          shape: const Border(),
          collapsedShape: const Border(),
          leading: const _SettingsIcon(Icons.palette_outlined),
          title: Text('Theme',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800)),
          subtitle: Text(
              switch (selected) {
                AppThemePreference.system => 'Follows system appearance',
                AppThemePreference.light => 'Light appearance',
                AppThemePreference.dark => 'Dark appearance',
              },
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: context.dsColors.textSecondary)),
          children: <Widget>[
            SizedBox(
              key: const Key('settings_theme_selector'),
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // Deferred Stage-6 theme-appearance artwork.
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: DsSpacing.sm),
                      child: ExcludeSemantics(
                        child: Image.asset(
                          'assets/premium_3d/art_theme_appearance.png',
                          height: 72,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.medium,
                          gaplessPlayback: true,
                        ),
                      ),
                    ),
                  ),
                  // Three visually distinct premium options with a genuine
                  // selected-state indicator; behaviour and persistence are
                  // unchanged (AppThemePreference).
                  Row(
                    children: <Widget>[
                      for (final AppThemePreference p
                          in AppThemePreference.values) ...<Widget>[
                        if (p != AppThemePreference.system)
                          const SizedBox(width: DsSpacing.sm),
                        Expanded(
                          child: _ThemeOption(
                            key: Key('theme_option_${p.id}'),
                            preference: p,
                            label: SettingsScreen.themeLabels[p]!,
                            subtitle: switch (p) {
                              AppThemePreference.system =>
                                'Follows device settings',
                              AppThemePreference.light => 'Clean and bright',
                              AppThemePreference.dark => 'Premium dark',
                            },
                            selected: selected == p,
                            onTap: () => _select(context, p),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One appearance choice: a premium card with icon, label and a genuine
/// selected-state indicator.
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
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final DsPalette palette = context.dsColors;
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final bool large = MediaQuery.textScalerOf(context).scale(14) >= 20;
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
          borderRadius: BorderRadius.circular(DsRadii.md),
          side: BorderSide(
            color: selected ? palette.primary : border,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(DsRadii.md),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: DsSpacing.sm, vertical: DsSpacing.sm),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Icon(
                        switch (preference) {
                          AppThemePreference.system => Icons.smartphone,
                          AppThemePreference.light => Icons.wb_sunny_outlined,
                          AppThemePreference.dark => Icons.nightlight_round,
                        },
                        size: 24,
                        color:
                            selected ? palette.primary : palette.textSecondary,
                      ),
                      if (selected)
                        Icon(Icons.check_rounded,
                            size: 18, color: palette.primary),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: selected ? palette.primary : palette.textPrimary,
                    ),
                  ),
                  if (!large) ...<Widget>[
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .labelSmall
                          ?.copyWith(color: palette.textSecondary),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
