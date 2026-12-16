import 'dart:async';

import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';
import '../../widgets/premium_icon_tile.dart';
import 'notification_privacy_screen.dart';
import 'security_screen.dart';
import 'security_timeline_screen.dart';

/// A view of the Security tab's existing controls. All changes still use the
/// tab's original verification, consent, persistence and navigation callbacks.
class AdvancedProtectionScreen extends StatefulWidget {
  const AdvancedProtectionScreen({
    super.key,
    required this.readState,
    required this.changePhoto,
    required this.changeAlarm,
    required this.openIntruderSettings,
    required this.openTimeline,
    required this.openNotificationPrivacy,
    required this.refresh,
  });

  final ({bool photo, bool alarm, bool writable, bool busy}) Function()
      readState;
  final Future<void> Function(bool) changePhoto;
  final Future<void> Function(bool) changeAlarm;
  final Future<void> Function() openIntruderSettings;
  final Future<void> Function() openTimeline;
  final Future<void> Function() openNotificationPrivacy;
  final Future<void> Function() refresh;

  @override
  State<AdvancedProtectionScreen> createState() =>
      _AdvancedProtectionScreenState();
}

class _AdvancedProtectionScreenState extends State<AdvancedProtectionScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The parent can still be finishing its initial read when this route opens.
    unawaited(_refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refresh());
  }

  Future<void> _refresh() async {
    await widget.refresh();
    if (mounted) setState(() {});
  }

  Future<void> _run(Future<void> Function() action) async {
    final Future<void> pending = action();
    if (mounted) setState(() {});
    try {
      await pending;
    } finally {
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final state = widget.readState();
    return Scaffold(
      appBar: AppBar(
        title: Text('Advanced protection',
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w800)),
        backgroundColor: dark ? const Color(0xFF061638) : null,
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
            gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const <Color>[Color(0xFF061638), Color(0xFF030D27)]
              : const <Color>[Color(0xFFF2F6FC), Color(0xFFECEFF8)],
        )),
        child: SafeArea(
          child: ListView(
            key: const Key('advanced_protection_list'),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: <Widget>[
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: DsSpacing.sm),
                  // Corrected Stage-2 advanced-protection artwork.
                  child: ExcludeSemantics(
                    child: Image.asset(
                      'assets/premium_3d/art_advanced.png',
                      height: 92,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.medium,
                      gaplessPlayback: true,
                    ),
                  ),
                ),
              ),
              Semantics(
                  header: true,
                  child: Text('Intruder protection',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800))),
              const SizedBox(height: 10),
              _AdvancedCard(
                key: const ValueKey<String>('intruder_photo_switch'),
                icon: Icons.photo_camera_outlined,
                title: SecurityScreen.intruderPhotoTitle,
                subtitle:
                    'Front-camera photo after repeated wrong attempts; encrypted on this device.',
                trailing: Switch(
                    value: state.photo,
                    onChanged: !state.writable || state.busy
                        ? null
                        : (v) => unawaited(_run(() => widget.changePhoto(v)))),
              ),
              _AdvancedCard(
                key: const ValueKey<String>('intruder_alarm_switch'),
                icon: Icons.notifications_active_outlined,
                title: SecurityScreen.intruderAlarmTitle,
                subtitle:
                    '30-second alert; respects silent mode and Do Not Disturb.',
                trailing: Switch(
                    value: state.alarm,
                    onChanged: !state.writable || state.busy
                        ? null
                        : (v) => unawaited(_run(() => widget.changeAlarm(v)))),
              ),
              const SizedBox(height: 12),
              Semantics(
                  header: true,
                  child: Text('History & privacy',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800))),
              const SizedBox(height: 10),
              _AdvancedCard(
                key: const ValueKey<String>('intruder_settings_row'),
                icon: Icons.photo_library_outlined,
                title: SecurityScreen.intruderSettingsTitle,
                subtitle: SecurityScreen.intruderSettingsSubtitle,
                onTap: state.busy
                    ? null
                    : () => unawaited(_run(widget.openIntruderSettings)),
              ),
              _AdvancedCard(
                key: const ValueKey<String>('security_timeline_row'),
                icon: Icons.query_stats_rounded,
                title: SecurityTimelineText.rowTitle,
                subtitle: SecurityTimelineText.rowSubtitle,
                onTap: state.busy
                    ? null
                    : () => unawaited(_run(widget.openTimeline)),
              ),
              _AdvancedCard(
                key: const ValueKey<String>('notification_privacy_row'),
                icon: Icons.notifications_off_outlined,
                title: NotificationPrivacyText.title,
                subtitle: NotificationPrivacyText.rowSubtitle,
                onTap: state.busy
                    ? null
                    : () => unawaited(_run(widget.openNotificationPrivacy)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdvancedCard extends StatelessWidget {
  const _AdvancedCard(
      {super.key,
      required this.icon,
      required this.title,
      required this.subtitle,
      this.trailing,
      this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dsColors;
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final bool large = MediaQuery.textScalerOf(context).scale(14) >= 20;
    final Widget content = Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        clipBehavior: Clip.antiAlias,
        color: dark ? const Color(0xFF0A1D43) : Colors.white,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
            side: BorderSide(
                color:
                    dark ? const Color(0xFF183A70) : const Color(0xFFC5D6EC))),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  if (!large) ...<Widget>[
                    PremiumIconTile(
                        icon: icon, size: 44, accent: palette.primary),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                        Text(title,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 3),
                        Text(subtitle,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                    color: palette.textSecondary,
                                    height: 1.25)),
                      ])),
                  const SizedBox(width: 6),
                  trailing ??
                      Icon(Icons.chevron_right_rounded,
                          color: palette.textSecondary),
                ]),
          ),
        ),
      ),
    );
    return trailing == null ? content : MergeSemantics(child: content);
  }
}
