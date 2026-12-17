import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/app_container.dart';
import '../../../app/app_scope.dart';
import '../../../design_system/design_system.dart';
import '../../../services/watcher_service.dart';
import '../../../utilities/result.dart';
import '../../widgets/premium_icon_tile.dart';
import '../security/notification_privacy_screen.dart';
import 'settings_notification_status.dart';

/// Settings module: access to the app's EXISTING notification features.
///
/// Shows the real Android states (re-read on open, on app resume and after
/// every hand-off) and opens:
///  * this app's Android notification settings, through the existing
///    `openProtectionSettings(notifications)` hand-off used by onboarding
///    and Protection Health;
///  * Android's Notification access screen, through
///    [NotificationPrivacyService.openAccessSettings];
///  * the existing Notification Privacy screen (unchanged; weakening a mode
///    still verifies inside it).
///
/// Nothing is requested or granted here; a destination Android cannot open
/// shows a message instead.
class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  static const String routeName = '/settings/notifications';

  static Route<void> route() => MaterialPageRoute<void>(
        settings: const RouteSettings(name: routeName),
        builder: (_) => const NotificationSettingsScreen(),
      );

  static const String openFailedMessage =
      'Android could not open this settings screen.';

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends State<NotificationSettingsScreen>
    with WidgetsBindingObserver {
  SettingsPermissionState _permission = SettingsPermissionState.unknown;
  SettingsPermissionState _access = SettingsPermissionState.unknown;
  bool _loaded = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_reload()));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_reload());
  }

  Future<void> _reload() async {
    final AppContainer? c = AppScope.read(context);
    if (c == null) return;
    final int generation = ++_generation;
    final List<SettingsPermissionState> states =
        await Future.wait(<Future<SettingsPermissionState>>[
      readSettingsNotificationPermission(c.watcher.getHealth),
      readSettingsNotificationAccess(c.notificationPrivacyService),
    ]);
    if (!mounted || generation != _generation) return;
    setState(() {
      _permission = states[0];
      _access = states[1];
      _loaded = true;
    });
  }

  Future<void> _open(Future<Result<bool>> Function() action) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    bool opened;
    try {
      opened = (await action()).valueOrNull == true;
    } catch (_) {
      opened = false;
    }
    if (!opened && mounted) {
      messenger.showSnackBar(const SnackBar(
        content: Text(NotificationSettingsScreen.openFailedMessage),
      ));
    }
    if (mounted) await _reload();
  }

  Future<void> _openPrivacy(AppContainer c) async {
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(
      settings: const RouteSettings(name: notificationPrivacyRouteName),
      builder: (_) => NotificationPrivacyScreen(container: c),
    ));
    if (mounted) await _reload();
  }

  static DsTone _tone(SettingsPermissionState s) => switch (s) {
        SettingsPermissionState.granted => DsTone.success,
        SettingsPermissionState.notGranted => DsTone.warning,
        SettingsPermissionState.notRequired => DsTone.info,
        SettingsPermissionState.unknown => DsTone.neutral,
      };

  Widget _status(String key, SettingsPermissionState s) => DsStatusPill(
        key: Key(key),
        label: _loaded ? s.label : 'Checking…',
        tone: _loaded ? _tone(s) : DsTone.neutral,
      );

  @override
  Widget build(BuildContext context) {
    final AppContainer? c = AppScope.maybeOf(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color surface = dark ? const Color(0xFF0A1D43) : Colors.white;
    final Color border =
        dark ? const Color(0xFF183A70) : const Color(0xFFC5D6EC);
    return Scaffold(
      appBar: AppBar(
          title: const Text('Notifications'),
          backgroundColor: dark ? const Color(0xFF061638) : null),
      body: DecoratedBox(
        decoration: BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: dark
                    ? const <Color>[Color(0xFF061638), Color(0xFF030D27)]
                    : const <Color>[Color(0xFFF2F6FC), Color(0xFFECEFF8)])),
        child: ListView(
          padding: DsInsets.screen,
          children: <Widget>[
            Text('App notification permissions',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: DsSpacing.xs),
            Text(
                'Allowed, not allowed, or no permission needed on this '
                'Android version — shown only from genuine Android reads.',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: context.dsColors.textSecondary)),
            const SizedBox(height: DsSpacing.sm),
            DsCard(
              color: surface,
              borderColor: border,
              padding: EdgeInsets.zero,
              child: Column(children: <Widget>[
                _NotificationPermissionCard(
                  key: const Key('notif_settings_permission_card'),
                  icon: Icons.notifications_active_rounded,
                  title: 'App notifications',
                  description:
                      'Lets Smart App Lock show its protection status and privacy placeholders.',
                  status:
                      _status('notif_settings_permission_status', _permission),
                  actionKey: const Key('notif_settings_open_android'),
                  actionLabel: 'Open Android notification settings',
                  onPressed: c == null
                      ? null
                      : () => _open(() => c.watcher.openProtectionSettings(
                          ProtectionSettingsTarget.notifications)),
                ),
              ]),
            ),
            const SizedBox(height: DsSpacing.lg),
            Text('Notification access',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: DsSpacing.xs),
            Text(
                'Android must allow notification access before Smart App '
                'Lock can replace protected notifications.',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: context.dsColors.textSecondary)),
            const SizedBox(height: DsSpacing.sm),
            DsCard(
              color: surface,
              borderColor: border,
              padding: EdgeInsets.zero,
              child: Column(children: <Widget>[
                _NotificationPermissionCard(
                  key: const Key('notif_settings_access_card'),
                  icon: Icons.security_rounded,
                  title: 'Notification access',
                  description: 'Needed only for Notification Privacy.',
                  status: _status('notif_settings_access_status', _access),
                  actionKey: const Key('notif_settings_open_access'),
                  actionLabel: 'Open Notification access settings',
                  onPressed: c == null
                      ? null
                      : () => _open(
                          c.notificationPrivacyService.openAccessSettings),
                ),
              ]),
            ),
            const SizedBox(height: DsSpacing.lg),
            Text('Notification Privacy',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: DsSpacing.sm),
            DsCard(
              key: const Key('notif_settings_privacy'),
              color: surface,
              borderColor: border,
              padding: const EdgeInsets.all(14),
              onTap: c == null ? null : () => _openPrivacy(c),
              child: Row(children: <Widget>[
                PremiumIconTile(
                    icon: Icons.notifications_off_rounded,
                    size: 48,
                    accent: context.dsColors.primary),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                      Text('Notification Privacy',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 3),
                      Text('Hide notification content of protected apps.',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(
                                  color: context.dsColors.textSecondary)),
                    ])),
                const SizedBox(width: 8),
                Icon(Icons.chevron_right_rounded,
                    color: context.dsColors.textSecondary),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

/// A permission's current state remains visible independently of its action.
class _NotificationPermissionCard extends StatelessWidget {
  const _NotificationPermissionCard(
      {super.key,
      required this.icon,
      required this.title,
      required this.description,
      required this.status,
      required this.actionKey,
      required this.actionLabel,
      required this.onPressed});
  final IconData icon;
  final String title;
  final String description;
  final Widget status;
  final Key actionKey;
  final String actionLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              PremiumIconTile(
                  icon: icon, size: 48, accent: context.dsColors.primary),
              const SizedBox(width: 14),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                    Text(title,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    status,
                    const SizedBox(height: 8),
                    Text(description,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: context.dsColors.textSecondary,
                            height: 1.4)),
                    const SizedBox(height: 4),
                    TextButton(
                      key: actionKey,
                      onPressed: onPressed,
                      style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          alignment: Alignment.centerLeft),
                      child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Flexible(child: Text(actionLabel)),
                            const SizedBox(width: 6),
                            const Icon(Icons.arrow_outward_rounded, size: 17),
                          ]),
                    ),
                  ])),
            ]),
      );
}
