import 'package:flutter/material.dart';

import 'onboarding_permission_presentation.dart';
import 'onboarding_permission_hero.dart';

import '../../../app/app_scope.dart';
import '../../../design_system/design_system.dart';
import '../../../services/accessibility_lock_service.dart';

/// Accessibility setup screen (Phase 4C).
///
/// Accessibility is used for ONE purpose only — early app-window detection —
/// and this screen says so prominently before asking the user for
/// anything:
///
///  1. **detect status** — probes ENABLED_ACCESSIBILITY_SERVICES through
///     the shared [AccessibilityLockService];
///  2. **prominent disclosure** — exactly why the service is used, and
///     what it is NEVER used for;
///  3. **send the user to the right Android settings**;
///  4. **detect successful return** — re-checks on app resume.
class AccessibilitySetupScreen extends StatefulWidget {
  const AccessibilitySetupScreen({
    super.key,
    this.service,
    this.title = 'Accessibility service',
    this.returnToSetup = false,
    this.onboardingStyle = false,
  });

  /// Overrides the service resolved from [AppScope] (tests/previews).
  final AccessibilityLockService? service;

  final String title;

  /// Opened from guided setup: after the user comes back from the Android
  /// settings hand-off, return to the setup hub (granted or not) so it can
  /// show the next step or help. Default false (unchanged behavior).
  final bool returnToSetup;

  /// Visual treatment for the onboarding route; does not change behavior.
  final bool onboardingStyle;

  static const String notEnabledTitle = 'Accessibility is off';
  static const String disclosureTitle = 'Why Smart App Lock uses Accessibility';
  static const String disclosureBody =
      'Smart App Lock uses the Android Accessibility service to lock apps '
      'you choose.\n\n'
      '• When an app window opens, Android provides the app name (package '
      'name) and window type, even when Smart App Lock is closed.\n'
      '• The name is checked against protected apps on this phone; a '
      'match shows the lock screen.\n'
      '• Without this service, Usage access is slower.';
  static const String disclosureNever =
      '• Smart App Lock does not read the text or other screen content '
      'or keep a list of apps you open.\n'
      '• It does not tap, type or act for you.\n'
      '• This information never leaves your phone and is not shared.\n'
      '• After a failed unlock, the app name may be saved in encrypted '
      'security records on this phone.';
  // Onboarding copy retains the full disclosure before explicit consent.
  static const String onboardingDisclosureBody =
      'Smart App Lock uses the Android Accessibility service to lock apps you choose.\n'
      '• When an app window opens, Android provides its app name (package name) '
      'and window type, even when Smart App Lock is closed.\n'
      '• On this phone, the name is checked against protected apps; a match '
      'shows the lock screen.\n'
      '• Without this service, Usage access is slower.';
  static const String onboardingDisclosurePrivacy =
      '• No screen text or other content is read, and no list of apps you open is kept.\n'
      '• The service does not tap, type or act for you.\n'
      '• This information never leaves your phone and is not shared.\n'
      '• After a failed unlock, the app name may be saved in encrypted security '
      'records on this phone.';
  static const String onboardingSettingsNote =
      'Agree opens Android settings. Turn on Smart App Lock, then return. '
      'Android may show a warning. You can turn it off later; Not now leaves it off.';
  static const String notUsedElsewhere = 'Not used for anything else.';

  /// P19/M1: the separate, affirmative consent request. "Agree" is the
  /// consent; only then are Android's Accessibility settings opened (the
  /// Android switch itself stays the user's decision). "Not now" declines
  /// without opening anything.
  static const String consentQuestion =
      'Do you agree to let Smart App Lock use the Accessibility service '
      'this way?';
  static const String openSettingsLabel = 'Agree';
  static const String declineLabel = 'Not now';

  /// Granted-state secondary action: reopen the same system settings
  /// destination so the user can always manage (or revoke) the service.
  static const String manageSettingsLabel = 'Manage Settings';
  static const String settingsNote =
      "Agree opens Android settings. Find Smart App Lock, turn it on, "
      'then return. Android may show a warning. You can turn it off later. '
      'Not now leaves it off.';
  static const String enabledTitle = 'Accessibility enabled';
  static const String enabledMessage =
      'Early event-driven protection detection is active.';
  static const String doneLabel = 'Done';
  static const String unavailableTitle = 'Could not check accessibility';
  static const String unavailableMessage =
      'Smart App Lock could not read the accessibility state. Please try '
      'again.';
  static const String retryLabel = 'Retry';

  /// The Android settings screen could not be started (distinct from a
  /// failed status read).
  static const String launchFailedTitle = "Couldn't open Android settings";
  static const String launchFailedMessage =
      "Android didn't open its Accessibility settings. Open your phone's "
      'Settings app, search for "Accessibility", find Smart App Lock and '
      'turn it on, then come back.';

  static const String onboardingLaunchFailedMessage =
      "Open your phone's Settings, search for \"Accessibility\", turn on Smart App Lock, then return.";

  @override
  State<AccessibilitySetupScreen> createState() =>
      _AccessibilitySetupScreenState();
}

enum _ServiceState { checking, enabled, notEnabled, unavailable }

class _AccessibilitySetupScreenState extends State<AccessibilitySetupScreen>
    with WidgetsBindingObserver {
  _ServiceState _state = _ServiceState.checking;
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

  AccessibilityLockService get _service =>
      widget.service ?? AppScope.read(context)!.accessibility;

  /// Step 4: the user returns from the system settings — re-probe.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _check(afterSettings: _awaitingSettingsReturn);
    }
  }

  Future<void> _check({bool afterSettings = false}) async {
    final AccessibilityLockService service;
    try {
      service = _service;
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _state = _ServiceState.unavailable);
      return;
    }
    final result = await service.isServiceEnabled();
    if (!mounted) {
      return;
    }
    setState(() {
      _launchFailed = false;
      if (result.isFailure) {
        _state = _ServiceState.unavailable;
      } else if (result.valueOrNull == true) {
        _state = _ServiceState.enabled;
      } else {
        _state = _ServiceState.notEnabled;
      }
    });
    if (afterSettings) {
      _returnToSetup();
    }
  }

  Future<void> _openSettings() async {
    _awaitingSettingsReturn = widget.returnToSetup;
    final result = await _service.requestServiceEnable();
    if (!mounted) {
      return;
    }
    if (result.isFailure) {
      _awaitingSettingsReturn = false;
      setState(() {
        _launchFailed = true;
        _state = _ServiceState.unavailable;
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
    Navigator.of(context).pop(_state == _ServiceState.enabled);
  }

  @override
  Widget build(BuildContext context) {
    final Widget content = AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: switch (_state) {
        _ServiceState.checking => const Center(
            key: ValueKey<String>('checking'),
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        _ServiceState.enabled => _buildEnabled(),
        _ServiceState.notEnabled => _buildNotEnabled(),
        _ServiceState.unavailable => _buildUnavailable(),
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

  Widget _buildEnabled() {
    final ThemeData theme = Theme.of(context);
    final DsPalette palette = context.dsColors;
    return ListView(
      key: const ValueKey<String>('enabled'),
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
            AccessibilitySetupScreen.enabledTitle,
            style: theme.textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: DsSpacing.sm),
        Center(
          child: Text(
            AccessibilitySetupScreen.enabledMessage,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: palette.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: DsSpacing.xxl),
        // The user can always return to the system Accessibility screen —
        // essential on OEM devices where the setting is hard to find.
        DsButton(
          wrapLabel: widget.onboardingStyle,
          key: const Key('accessibility_manage_settings'),
          label: AccessibilitySetupScreen.manageSettingsLabel,
          variant: DsButtonVariant.secondary,
          expand: true,
          onPressed: _openSettings,
        ),
        const SizedBox(height: DsSpacing.md),
        DsButton(
          wrapLabel: widget.onboardingStyle,
          label: AccessibilitySetupScreen.doneLabel,
          expand: true,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    );
  }

  /// The prominent disclosure view (Step 2 of the flow).
  Widget _buildNotEnabled() {
    final ThemeData theme = Theme.of(context);
    final DsPalette palette = context.dsColors;
    return ListView(
      key: const ValueKey<String>('not_enabled'),
      padding: EdgeInsets.fromLTRB(24, widget.onboardingStyle ? 20 : 8, 24, 24),
      children: <Widget>[
        if (widget.onboardingStyle)
          OnboardingPermissionHero(
            icon: Icons.accessibility_new_rounded,
            title: 'Accessibility Access',
            status: AccessibilitySetupScreen.notEnabledTitle,
            statusColor: palette.warning,
          )
        else ...<Widget>[
          Center(
            child: Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: palette.warning.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border: Border.all(
                  color: palette.warning.withValues(alpha: 0.4),
                ),
              ),
              child: Icon(Icons.accessibility_new,
                  size: 40, color: palette.warning),
            ),
          ),
          const SizedBox(height: DsSpacing.xl),
          Center(
            child: Text(
              AccessibilitySetupScreen.notEnabledTitle,
              style: theme.textTheme.headlineSmall,
            ),
          ),
        ],
        const SizedBox(height: DsSpacing.lg),
        // -- The disclosure card: the exact reason, and the exact non-uses.
        OnboardingDisclosurePanel(
          onboardingStyle: widget.onboardingStyle,
          title: widget.onboardingStyle
              ? null
              : AccessibilitySetupScreen.disclosureTitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (widget.onboardingStyle) ...<Widget>[
                const OnboardingDisclosureHeading(
                  icon: Icons.visibility_outlined,
                  title: 'Why we need this',
                ),
                const SizedBox(height: DsSpacing.md),
              ],
              if (widget.onboardingStyle)
                const OnboardingDisclosureInset(
                  child: OnboardingDisclosureCopy(
                      text: AccessibilitySetupScreen.onboardingDisclosureBody),
                )
              else
                Text(AccessibilitySetupScreen.disclosureBody,
                    style: theme.textTheme.bodyMedium),
              const SizedBox(height: DsSpacing.md),
              if (widget.onboardingStyle) ...<Widget>[
                const Divider(),
                const SizedBox(height: DsSpacing.md),
                const OnboardingDisclosureHeading(
                  icon: Icons.privacy_tip_outlined,
                  title: 'Your privacy',
                ),
                const SizedBox(height: DsSpacing.md),
              ],
              if (widget.onboardingStyle)
                OnboardingDisclosureInset(
                  child: const OnboardingDisclosureCopy(
                      text:
                          AccessibilitySetupScreen.onboardingDisclosurePrivacy),
                )
              else
                Text(AccessibilitySetupScreen.disclosureNever,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: palette.textSecondary)),
              const SizedBox(height: DsSpacing.md),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: DsSpacing.md,
                  vertical: DsSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: palette.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(DsRadii.md),
                ),
                child: Text(
                  AccessibilitySetupScreen.notUsedElsewhere,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: palette.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: DsSpacing.xl),
        Text(
          AccessibilitySetupScreen.consentQuestion,
          key: const Key('accessibility_consent_question'),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: DsSpacing.md),
        // P19/M1: affirmative consent first; the Android hand-off follows.
        DsButton(
          wrapLabel: widget.onboardingStyle,
          key: const Key('accessibility_open_settings'),
          label: AccessibilitySetupScreen.openSettingsLabel,
          expand: true,
          onPressed: _openSettings,
        ),
        const SizedBox(height: DsSpacing.md),
        // P19/M1: a genuine decline — opens nothing, records nothing.
        DsButton(
          wrapLabel: widget.onboardingStyle,
          key: const Key('accessibility_decline'),
          label: AccessibilitySetupScreen.declineLabel,
          variant: DsButtonVariant.secondary,
          expand: true,
          onPressed: () => Navigator.of(context).maybePop(false),
        ),
        const SizedBox(height: DsSpacing.lg),
        Center(
          child: Text(
            widget.onboardingStyle
                ? AccessibilitySetupScreen.onboardingSettingsNote
                : AccessibilitySetupScreen.settingsNote,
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
                ? AccessibilitySetupScreen.launchFailedTitle
                : AccessibilitySetupScreen.unavailableTitle,
            message: _launchFailed
                ? AccessibilitySetupScreen.onboardingLaunchFailedMessage
                : 'Try again to check the permission.',
          )
        else ...<Widget>[
          Center(
              child: Text(
                  _launchFailed
                      ? AccessibilitySetupScreen.launchFailedTitle
                      : AccessibilitySetupScreen.unavailableTitle,
                  textAlign: TextAlign.start,
                  style: theme.textTheme.headlineSmall)),
          const SizedBox(height: DsSpacing.sm),
          Center(
              child: Text(
                  _launchFailed
                      ? AccessibilitySetupScreen.launchFailedMessage
                      : AccessibilitySetupScreen.unavailableMessage,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: palette.textSecondary))),
        ],
        const SizedBox(height: DsSpacing.xxl),
        DsButton(
          wrapLabel: widget.onboardingStyle,
          label: AccessibilitySetupScreen.retryLabel,
          expand: true,
          onPressed: _check,
        ),
      ],
    );
  }
}
