import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../app/theme/theme_preference.dart';
import '../../../design_system/design_system.dart';
import '../../widgets/premium_icon_tile.dart';
import 'about_screen.dart';
import 'appearance_screen.dart';
import 'notification_settings_screen.dart';

/// Settings tab: three concise destinations (Appearance, Notifications,
/// About) — the approved compact organization. No introductory
/// paragraphs; every control performs a real action. Language selection
/// and Backup & restore remain intentionally absent (postponed /
/// pending a separate security approval). Building this tab reads
/// nothing from Android; notification statuses are read only when the
/// Notifications screen is opened.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const String description = 'Settings';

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
              // Screen-heading role: 26-28sp, weight 700.
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: DsSpacing.lg),
            _SettingsTile(
              key: const Key('settings_theme_toggle'),
              icon: Icons.palette_outlined,
              title: 'Appearance',
              // Genuine current choice at a glance (board row value).
              value: theme == null
                  ? null
                  : AppearanceScreen.themeLabels[theme.value],
              onTap: theme == null
                  ? null
                  : () => Navigator.of(context)
                      .push<void>(AppearanceScreen.route()),
            ),
            const SizedBox(height: DsSpacing.lg),
            _SettingsTile(
              key: const Key('settings_notifications'),
              icon: Icons.notifications_active_rounded,
              title: 'Notifications',
              // Meaningful only when the destination is unavailable.
              subtitle: hasContainer ? null : 'Not available',
              onTap: hasContainer
                  ? () => Navigator.of(context).push<void>(
                        NotificationSettingsScreen.route(),
                      )
                  : null,
            ),
            const SizedBox(height: DsSpacing.lg),
            _SettingsTile(
              key: const Key('settings_about'),
              icon: Icons.info_rounded,
              title: 'About',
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
      this.subtitle,
      this.value,
      required this.onTap});
  final IconData icon;
  final String title;

  /// Secondary line (only when it carries real meaning).
  final String? subtitle;

  /// Trailing current-value label (Appearance row).
  final String? value;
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
                      ?.copyWith(fontWeight: FontWeight.w600)),
              if (subtitle != null) ...<Widget>[
                const SizedBox(height: 2),
                Text(subtitle!,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: context.dsColors.textSecondary)),
              ],
            ])),
        if (value != null) ...<Widget>[
          const SizedBox(width: 8),
          Text(value!,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: context.dsColors.textSecondary)),
        ],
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
