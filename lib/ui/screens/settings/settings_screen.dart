import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../app/theme/theme_preference.dart';
import '../../../design_system/design_system.dart';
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
                  ? const <Color>[Color(0xFF0B2234), Color(0xFF071222)]
                  : const <Color>[Color(0xFFF2F8FA), Color(0xFFF3F5FB)])),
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
            const SizedBox(height: DsSpacing.lg),
            const DsSectionTitle('Appearance & theme'),
            const SizedBox(height: DsSpacing.sm),
            if (theme != null) _ThemeCard(controller: theme),
            const SizedBox(height: DsSpacing.sm),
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
  Widget build(BuildContext context) => DsCard(
        onTap: onTap,
        color: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF102C40)
            : Colors.white,
        borderColor: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF315263)
            : const Color(0xFFD3E2E8),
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

class _SettingsIcon extends StatelessWidget {
  const _SettingsIcon(this.icon);
  final IconData icon;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
          child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            gradient: LinearGradient(colors: <Color>[
              context.dsColors.primary.withValues(alpha: .26),
              context.dsColors.primary.withValues(alpha: .08)
            ]),
            border: Border.all(
                color: context.dsColors.primary.withValues(alpha: .3))),
        child: Icon(icon, color: context.dsColors.primary, size: 24),
      ));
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
    return DsCard(
      key: const Key('settings_theme_card'),
      color: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF102C40)
          : Colors.white,
      borderColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF315263)
          : const Color(0xFFD3E2E8),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(children: <Widget>[
              const _SettingsIcon(Icons.palette_rounded),
              const SizedBox(width: 12),
              Expanded(
                  child: Text('Theme',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800))),
            ]),
            const SizedBox(height: DsSpacing.md),
            ValueListenableBuilder<AppThemePreference>(
              valueListenable: controller,
              builder: (BuildContext context, AppThemePreference selected, _) =>
                  SizedBox(
                width: double.infinity,
                child: DsSegmented<AppThemePreference>(
                  key: const Key('settings_theme_selector'),
                  segments: <DsSegment<AppThemePreference>>[
                    for (final AppThemePreference p
                        in AppThemePreference.values)
                      DsSegment<AppThemePreference>(
                        value: p,
                        label: SettingsScreen.themeLabels[p]!,
                      ),
                  ],
                  selected: selected,
                  onSelected: (AppThemePreference p) => _select(context, p),
                ),
              ),
            ),
          ]),
    );
  }
}
