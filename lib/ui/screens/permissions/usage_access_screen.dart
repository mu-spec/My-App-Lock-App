import 'package:flutter/material.dart';

import 'onboarding_permission_presentation.dart';
import 'onboarding_permission_hero.dart';

import '../../../app/app_scope.dart';
import '../../../design_system/design_system.dart';
import '../../../services/installed_apps_service.dart';

/// Usage Access setup screen (Phase 4B).
///
/// The complete capability flow required by the architecture:
///  1. **detect status** — probes the AppOps state through the shared
///     [InstalledAppsService] on open;
///  2. **explain purpose** — why the detection capability is needed;
///  3. **send the user to the right Android settings** — the system
///     Usage Access screen (the only legal place to grant it);
///  4. **detect successful return** — re-checks when the app resumes
///     and after the settings intent fires, then shows the granted state.
class UsageAccessScreen extends StatefulWidget {
  const UsageAccessScreen({
    super.key,
    this.service,
    this.title = 'Usage access',
    this.returnToSetup = false,
    this.onboardingStyle = false,
  });

  /// Overrides the service resolved from [AppScope] (tests/previews).
  final InstalledAppsService? service;

  final String title;

  /// Opened from guided setup: after the user comes back from the Android
  /// settings hand-off, return to the setup hub (granted or not) so it can
  /// show the next step or help. Default false (unchanged behavior).
  final bool returnToSetup;

  /// Visual treatment for the onboarding route; does not change behavior.
  final bool onboardingStyle;

  static const String notGrantedTitle = 'Usage access is off';
  static const String notGrantedMessage =
      'Usage access checks Android usage history as a fallback. It is '
      'slower than Accessibility and may not hide the first frame of a '
      'protected app.';
  static const String onboardingNotGrantedMessage =
      'A backup using Android usage history. It is slower than Accessibility '
      'and may not hide the first frame of a protected app.';
  static const String onboardingSettingsNote =
      'In Android settings, allow Smart App Lock, then return.';
  static const String openSettingsLabel = 'Open Settings';

  /// Granted-state secondary action: reopen the same system settings
  /// destination so the user can always manage (or revoke) the grant.
  static const String manageSettingsLabel = 'Manage Settings';
  static const String settingsNote =
      'The Android settings screen will open — find Smart App Lock and '
      'allow usage access there, then come back.';
  static const String grantedTitle = 'Usage access enabled';
  static const String grantedMessage =
      'The slower usage-history recovery fallback is available.';
  static const String doneLabel = 'Done';
  static const String unavailableTitle = 'Could not check usage access';
  static const String unavailableMessage =
      'Smart App Lock could not read the usage-access state. Please try '
      'again.';
  static const String retryLabel = 'Retry';

  /// The Android settings screen could not be started (distinct from a
  /// failed status read).
  static const String launchFailedTitle = "Couldn't open Android settings";
  static const String launchFailedMessage =
      "Android didn't open its Usage access settings. Open your phone's "
      'Settings app, search for "Usage access", allow Smart App Lock, then '
      'come back.';

  static const String onboardingLaunchFailedMessage =
      "Open your phone's Settings, search for \"Usage access\", allow Smart App Lock, then return.";

  @override
  State<UsageAccessScreen> createState() => _UsageAccessScreenState();
}

enum _AccessState { checking, granted, notGranted, unavailable }

class _UsageAccessScreenState extends State<UsageAccessScreen>
    with WidgetsBindingObserver {
  _AccessState _state = _AccessState.checking;
  bool _launchFailed = false;
  bool _awaitingSettingsReturn = false;
  bool _returned = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  InstalledAppsService get _service =>
      widget.service ?? AppScope.read(context)!.installedAppsService;

  /// Step 4 of the flow: the user returns from the system settings —
  /// re-probe the capability and reflect the result.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _check(afterSettings: _awaitingSettingsReturn);
    }
  }

  Future<void> _check({bool afterSettings = false}) async {
    final InstalledAppsService service;
    try {
      service = _service;
    } catch (_) {
      // No container in scope (pure widget tests) — report unavailable.
      if (!mounted) {
        return;
      }
      setState(() => _state = _AccessState.unavailable);
      return;
    }
    final result = await service.hasUsageAccess();
    if (!mounted) {
      return;
    }
    setState(() {
      _launchFailed = false;
      if (result.isFailure) {
        _state = _AccessState.unavailable;
      } else if (result.valueOrNull == true) {
        _state = _AccessState.granted;
      } else {
        _state = _AccessState.notGranted;
      }
    });
    if (afterSettings) {
      _returnToSetup();
    }
  }

  /// Step 3: fire the system settings intent through the service, then
  /// re-check (the intent result is fire-and-forget; the resume observer
  /// covers the actual return).
  Future<void> _openSettings() async {
    _awaitingSettingsReturn = widget.returnToSetup;
    final result = await _service.requestUsageAccess();
    if (!mounted) {
      return;
    }
    if (result.isFailure) {
      _awaitingSettingsReturn = false;
      setState(() {
        _launchFailed = true;
        _state = _AccessState.unavailable;
      });
      return;
    }
    await _check();
  }

  /// Guided setup only: the user is back from the Android settings
  /// hand-off. Return to the setup hub, which re-reads Android and shows the
  /// next step (or help). Never grants or opens anything.
  void _returnToSetup() {
    _awaitingSettingsReturn = false;
    if (!widget.returnToSetup || _returned || !mounted) {
      return;
    }
    final ModalRoute<Object?>? route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      return;
    }
    _returned = true;
    Navigator.of(context).pop(_state == _AccessState.granted);
  }

  @override
  Widget build(BuildContext context) {
    final Widget content = AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: switch (_state) {
        _AccessState.checking => const Center(
            key: ValueKey<String>('checking'),
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        _AccessState.granted => _buildGranted(),
        _AccessState.notGranted => _buildNotGranted(),
        _AccessState.unavailable => _buildUnavailable(),
      },
    );
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: widget.onboardingStyle
            ? OnboardingPermissionFrame(child: content)
            : content,
      ),
    );
  }

  Widget _buildGranted() {
    final ThemeData theme = Theme.of(context);
    final DsPalette palette = context.dsColors;
    return ListView(
      key: const ValueKey<String>('granted'),
      padding:
          EdgeInsets.fromLTRB(24, widget.onboardingStyle ? 20 : 48, 24, 24),
      children: <Widget>[
        if (widget.onboardingStyle)
          OnboardingPermissionArtwork(
              icon: Icons.check_rounded, color: palette.success)
        else
          Center(
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: palette.success.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border: Border.all(
                  color: palette.success.withValues(alpha: 0.4),
                ),
              ),
              child:
                  Icon(Icons.check_rounded, size: 44, color: palette.success),
            ),
          ),
        const SizedBox(height: DsSpacing.xl),
        Center(
          child: Text(
            UsageAccessScreen.grantedTitle,
            style: theme.textTheme.headlineSmall,
          ),
        ),
        if (widget.onboardingStyle) ...<Widget>[
          const SizedBox(height: DsSpacing.sm),
          Center(
              child: Text('Recommended',
                  style: theme.textTheme.labelLarge?.copyWith(
                      color: palette.primary, fontWeight: FontWeight.w700))),
        ],
        const SizedBox(height: DsSpacing.sm),
        Center(
          child: Text(
            UsageAccessScreen.grantedMessage,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: palette.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: DsSpacing.xxl),
        // The user can always return to the system Usage Access screen —
        // essential on OEM devices where the setting is hard to find.
        DsButton(
          wrapLabel: widget.onboardingStyle,
          key: const Key('usage_access_manage_settings'),
          label: UsageAccessScreen.manageSettingsLabel,
          variant: DsButtonVariant.secondary,
          expand: true,
          onPressed: _openSettings,
        ),
        const SizedBox(height: DsSpacing.md),
        DsButton(
          wrapLabel: widget.onboardingStyle,
          label: UsageAccessScreen.doneLabel,
          expand: true,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    );
  }

  Widget _buildNotGranted() {
    final ThemeData theme = Theme.of(context);
    final DsPalette palette = context.dsColors;
    return ListView(
      key: const ValueKey<String>('not_granted'),
      padding:
          EdgeInsets.fromLTRB(24, widget.onboardingStyle ? 20 : 32, 24, 24),
      children: <Widget>[
        if (widget.onboardingStyle)
          OnboardingPermissionHero(
            icon: Icons.insights_rounded,
            title: 'Usage Access',
            status: UsageAccessScreen.notGrantedTitle,
            statusColor: palette.textSecondary,
            recommended: true,
          )
        else ...<Widget>[
          Center(
            child: Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: palette.warning.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border:
                    Border.all(color: palette.warning.withValues(alpha: 0.4)),
              ),
              child: Icon(Icons.insights, size: 40, color: palette.warning),
            ),
          ),
          const SizedBox(height: DsSpacing.xl),
          Center(
              child: Text(UsageAccessScreen.notGrantedTitle,
                  style: theme.textTheme.headlineSmall)),
        ],
        const SizedBox(height: DsSpacing.sm),
        if (widget.onboardingStyle)
          OnboardingDisclosureInset(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const OnboardingDisclosureHeading(
                    icon: Icons.schedule_rounded,
                    title: 'How the backup works'),
                const SizedBox(height: DsSpacing.sm),
                Text(UsageAccessScreen.onboardingNotGrantedMessage,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: palette.textPrimary, height: 1.4)),
              ],
            ),
          )
        else
          Center(
            child: Text(
              UsageAccessScreen.notGrantedMessage,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: palette.textSecondary,
              ),
            ),
          ),
        const SizedBox(height: DsSpacing.xxl),
        DsButton(
          wrapLabel: widget.onboardingStyle,
          key: const Key('usage_access_open_settings'),
          label: UsageAccessScreen.openSettingsLabel,
          expand: true,
          onPressed: _openSettings,
        ),
        const SizedBox(height: DsSpacing.lg),
        Center(
          child: Text(
            widget.onboardingStyle
                ? UsageAccessScreen.onboardingSettingsNote
                : UsageAccessScreen.settingsNote,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: palette.textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUnavailable() {
    final ThemeData theme = Theme.of(context);
    final DsPalette palette = context.dsColors;
    return ListView(
      key: const ValueKey<String>('unavailable'),
      padding:
          EdgeInsets.fromLTRB(24, widget.onboardingStyle ? 20 : 48, 24, 24),
      children: <Widget>[
        if (widget.onboardingStyle)
          OnboardingPermissionArtwork(
              icon: _launchFailed
                  ? Icons.warning_amber_rounded
                  : Icons.error_outline,
              color: palette.danger)
        else
          Center(
            child: Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: palette.danger.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border: Border.all(
                  color: palette.danger.withValues(alpha: 0.4),
                ),
              ),
              child: Icon(Icons.error_outline, size: 40, color: palette.danger),
            ),
          ),
        const SizedBox(height: DsSpacing.xl),
        if (widget.onboardingStyle)
          OnboardingStatusSummary(
            title: _launchFailed
                ? UsageAccessScreen.launchFailedTitle
                : UsageAccessScreen.unavailableTitle,
            message: _launchFailed
                ? UsageAccessScreen.onboardingLaunchFailedMessage
                : 'Try again to check the permission.',
          )
        else ...<Widget>[
          Center(
              child: Text(
                  _launchFailed
                      ? UsageAccessScreen.launchFailedTitle
                      : UsageAccessScreen.unavailableTitle,
                  textAlign: TextAlign.start,
                  style: theme.textTheme.headlineSmall)),
          const SizedBox(height: DsSpacing.sm),
          Center(
              child: Text(
                  _launchFailed
                      ? UsageAccessScreen.launchFailedMessage
                      : UsageAccessScreen.unavailableMessage,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: palette.textSecondary))),
        ],
        const SizedBox(height: DsSpacing.xxl),
        DsButton(
          wrapLabel: widget.onboardingStyle,
          label: UsageAccessScreen.retryLabel,
          expand: true,
          onPressed: _check,
        ),
      ],
    );
  }
}
