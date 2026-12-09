import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../design_system/design_system.dart';
import '../../../protection/health/protection_health_engine.dart';
import '../../../protection/health/protection_health_monitor.dart';
import '../../../services/watcher_service.dart';
import '../health/health_presentation.dart';
import '../health/health_resume_trigger.dart';
import '../health/protection_health_controller.dart';
import 'classic_slate_background.dart';
import 'onboarding_visuals.dart';
import 'onboarding_premium_components.dart';

/// Outcome of the first Protection Health check (Phase 15 / M3).
enum OnboardingCompletion {
  /// Android positively confirmed every protection component working in a
  /// fresh snapshot (engine state SECURE, not stale).
  protectionActive,

  /// A required permission or setup step is confirmed missing (not
  /// granted, revoked, no protected apps, background restricted).
  setupIncomplete,

  /// Protection could not be confirmed (no report, failed or stale check,
  /// unknown or interrupted component). Never shown as active.
  unableToVerify,
}

/// Issue categories that mean "the user still has setup to do".
const Set<HealthIssueCategory> _setupCategories = <HealthIssueCategory>{
  HealthIssueCategory.setup,
  HealthIssueCategory.userChoice,
  HealthIssueCategory.revoked,
  HealthIssueCategory.restricted,
};

/// Pure classification of a Protection Health report for onboarding.
///
/// Fail-closed precedence:
///  1. no report / failed check → [OnboardingCompletion.unableToVerify];
///  2. SECURE and fresh → [OnboardingCompletion.protectionActive] (the only
///     path to "active");
///  3. any confirmed missing setup → [OnboardingCompletion.setupIncomplete]
///     (even when other signals are unknown: the gap is real);
///  4. anything else (unknown, stale, interrupted) →
///     [OnboardingCompletion.unableToVerify].
OnboardingCompletion classifyOnboardingCompletion(
  ProtectionHealthReport? report, {
  bool failed = false,
}) {
  if (failed || report == null) {
    return OnboardingCompletion.unableToVerify;
  }
  if (report.state == ProtectionHealthState.secure && !report.stale) {
    return OnboardingCompletion.protectionActive;
  }
  final bool setupMissing = report.issues.any(
    (HealthIssue i) =>
        i.severity != HealthIssueSeverity.advisory &&
        _setupCategories.contains(i.category),
  );
  return setupMissing
      ? OnboardingCompletion.setupIncomplete
      : OnboardingCompletion.unableToVerify;
}

/// Where "Review setup" leads for a Setup Incomplete report.
enum OnboardingReviewTarget {
  /// The onboarding permissions step (Accessibility, Draw over apps, Usage
  /// access, Notifications).
  permissions,

  /// The onboarding suggested-apps step (no app protected yet).
  apps,

  /// An Android settings screen (battery / background restrictions).
  systemSettings,
}

/// The first missing-setup issue that needs a user action, in the engine's
/// deterministic order (most severe first), or null when there is none.
HealthIssue? onboardingReviewIssue(ProtectionHealthReport? report) {
  if (report == null) return null;
  for (final HealthIssue i in report.issues) {
    if (i.severity != HealthIssueSeverity.advisory &&
        _setupCategories.contains(i.category)) {
      return i;
    }
  }
  return null;
}

/// Maps a missing-setup issue to the place that fixes it.
OnboardingReviewTarget onboardingReviewTarget(HealthIssue issue) =>
    switch (issue.action) {
      HealthRepairAction.chooseProtectedApps => OnboardingReviewTarget.apps,
      HealthRepairAction.openAppBatterySettings ||
      HealthRepairAction.openBatterySaverSettings =>
        OnboardingReviewTarget.systemSettings,
      _ => OnboardingReviewTarget.permissions,
    };

/// True when every non-advisory issue is about notifications: app locking
/// itself is not affected (still never shown as Protection Active).
bool onboardingOnlyNotificationsMissing(ProtectionHealthReport? report) {
  if (report == null) return false;
  final Iterable<HealthIssue> relevant = report.issues
      .where((HealthIssue i) => i.severity != HealthIssueSeverity.advisory);
  return relevant.isNotEmpty &&
      relevant.every(
        (HealthIssue i) => i.component == HealthComponent.notifications,
      );
}

/// Phase 15 / M3 — Initial Health Check and Setup Complete.
///
/// Runs one after-change refresh through the app's single shared
/// [ProtectionHealthMonitor] (no second classifier) and shows exactly one
/// of three outcomes. "You're Protected" appears only for
/// [OnboardingCompletion.protectionActive]; the view re-classifies whenever
/// the controller notifies (including when the report ages out), so a
/// stale SECURE turns into "Unable to verify". Observational only: it never
/// grants, starts or arms anything.
class OnboardingHealthStep extends StatefulWidget {
  const OnboardingHealthStep({
    super.key,
    required this.onFinish,
    required this.onReviewSetup,
    this.onReviewApps,
    @visibleForTesting this.debugMonitor,
  });

  /// Leaves onboarding (always available; the outcome is not a gate).
  final VoidCallback onFinish;

  /// Returns to the permission step to fix missing setup.
  final VoidCallback onReviewSetup;

  /// Returns to the suggested-apps step when no app is protected yet
  /// (falls back to [onReviewSetup] when absent).
  final VoidCallback? onReviewApps;

  /// Test-only clock seam. Production always uses the app's shared
  /// `AppContainer.protectionHealth` monitor.
  final ProtectionHealthMonitor? debugMonitor;

  static const String checkingTitle = 'Checking protection…';
  static const String activeTitle = "You're Protected";
  static const String activeLabel = 'Protection Active';
  static const String activeMessage =
      'Checks passed. Protected apps ask for your PIN, pattern or biometrics.';
  static const String activeScopeSummary =
      'Based on the last check; not a guarantee. Some phone controls cannot be checked.';
  static const String incompleteTitle = 'Setup Incomplete';
  static const String incompleteMessage =
      'Required setup is missing. Protected apps may not lock yet.';
  static const String notificationsOnlyMessage =
      'Notifications are off. App locking still works, but the protection '
      'status is hidden and you may miss a failure. Review setup to allow notifications.';
  static const String openSettingsFailedMessage =
      "Couldn't open Android settings. Please try again.";
  static const String unableTitle = 'Unable to Verify';
  static const String unableMessage =
      "We couldn't confirm protection. Do not assume it is working; check "
      'again or open Protection Health from Home later.';
  static const String checkAgainLabel = 'Check again';
  static const String reviewSetupLabel = 'Review setup';
  static const String finishLabel = 'Go to Smart App Lock';
  static const String finishAnywayLabel = 'Finish for now';

  @override
  State<OnboardingHealthStep> createState() => _OnboardingHealthStepState();
}

class _OnboardingHealthStepState extends State<OnboardingHealthStep> {
  ProtectionHealthController? _controller;

  /// False until this step's own first refresh settles: an earlier
  /// observation (e.g. from app start) is never shown as the result.
  bool _firstCheckDone = false;
  String? _message;
  bool _showCheckDetails = false;
  late final HealthResumeTrigger _resume = HealthResumeTrigger(
    onResumed: ({required bool returned}) =>
        _controller?.refresh(afterChange: true),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) {
      return;
    }
    final ProtectionHealthController controller = ProtectionHealthController(
      widget.debugMonitor ?? AppScope.read(context)?.protectionHealth,
    )..addListener(_onChanged);
    _controller = controller;
    _resume.attach();
    if (!controller.available) {
      _firstCheckDone = true;
      return;
    }
    // A fresh observation: never reuse an earlier collection.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await controller.refresh(afterChange: true);
      if (mounted) setState(() => _firstCheckDone = true);
    });
  }

  @override
  void dispose() {
    _resume.detach();
    _controller
      ?..removeListener(_onChanged)
      ..dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  /// "Review setup": go where the first missing-setup issue is fixed.
  Future<void> _review(HealthIssue? issue) async {
    final OnboardingReviewTarget target = issue == null
        ? OnboardingReviewTarget.permissions
        : onboardingReviewTarget(issue);
    switch (target) {
      case OnboardingReviewTarget.permissions:
        widget.onReviewSetup();
      case OnboardingReviewTarget.apps:
        (widget.onReviewApps ?? widget.onReviewSetup)();
      case OnboardingReviewTarget.systemSettings:
        final ProtectionSettingsTarget? settings =
            HealthPresentation.repair(issue!).settingsTarget;
        final WatcherService? watcher = AppScope.read(context)?.watcher;
        bool opened = false;
        if (settings != null && watcher != null) {
          try {
            final result = await watcher.openProtectionSettings(settings);
            opened = result.isSuccess && result.valueOrNull == true;
          } catch (_) {
            opened = false;
          }
        }
        if (!mounted) return;
        setState(() {
          _message =
              opened ? null : OnboardingHealthStep.openSettingsFailedMessage;
        });
      // Returning from Android settings re-checks (lifecycle trigger).
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DsPalette palette = context.dsColors;
    final ProtectionHealthController controller = _controller!;
    final ProtectionHealthReport? report = controller.report;
    final bool checking = !_firstCheckDone ||
        (controller.available && report == null && !controller.failed);

    if (checking) {
      return ListView(
        key: const ValueKey<String>('onboarding_health_checking'),
        padding: DsInsets.screen,
        children: <Widget>[
          const SizedBox(height: DsSpacing.xxl),
          const Center(
              child: ClassicSlateAmbientGlow(
                  child: ProtectionResultArtwork(
                      state: ProtectionArtworkState.checking))),
          const SizedBox(height: DsSpacing.lg),
          const Center(child: CircularProgressIndicator()),
          const SizedBox(height: DsSpacing.lg),
          Text(
            OnboardingHealthStep.checkingTitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -.3,
            ),
          ),
        ],
      );
    }

    final OnboardingCompletion outcome = classifyOnboardingCompletion(
      report,
      failed: controller.failed || !controller.available,
    );
    final (String title, String message) = switch (outcome) {
      OnboardingCompletion.protectionActive => (
          OnboardingHealthStep.activeTitle,
          OnboardingHealthStep.activeMessage,
        ),
      OnboardingCompletion.setupIncomplete => (
          OnboardingHealthStep.incompleteTitle,
          onboardingOnlyNotificationsMissing(report)
              ? OnboardingHealthStep.notificationsOnlyMessage
              : OnboardingHealthStep.incompleteMessage,
        ),
      OnboardingCompletion.unableToVerify => (
          OnboardingHealthStep.unableTitle,
          OnboardingHealthStep.unableMessage,
        ),
    };
    final List<HealthIssue> issues =
        outcome == OnboardingCompletion.protectionActive || report == null
            ? const <HealthIssue>[]
            : report.issues
                .where((HealthIssue i) =>
                    i.severity != HealthIssueSeverity.advisory)
                .take(4)
                .toList();

    return ListView(
      key: ValueKey<String>('onboarding_health_${outcome.name}'),
      padding: DsInsets.screen,
      children: <Widget>[
        const SizedBox(height: DsSpacing.xxl),
        Center(
            child: ClassicSlateAmbientGlow(
                child: ProtectionResultArtwork(
          state: switch (outcome) {
            OnboardingCompletion.protectionActive =>
              ProtectionArtworkState.active,
            OnboardingCompletion.setupIncomplete =>
              ProtectionArtworkState.incomplete,
            OnboardingCompletion.unableToVerify =>
              ProtectionArtworkState.unknown,
          },
        ))),
        const SizedBox(height: DsSpacing.lg),
        Text(
          title,
          key: const Key('onboarding_health_title'),
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        if (outcome == OnboardingCompletion.protectionActive) ...<Widget>[
          const SizedBox(height: DsSpacing.sm),
          Center(
            child: MediaQuery.textScalerOf(context).scale(14) >= 20
                ? Text(OnboardingHealthStep.activeLabel,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                        color: palette.success, fontWeight: FontWeight.w700))
                : const DsStatusPill(
                    label: OnboardingHealthStep.activeLabel,
                    tone: DsTone.success,
                  ),
          ),
        ],
        const SizedBox(height: DsSpacing.sm),
        Text(
          message,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: palette.textSecondary,
          ),
        ),
        if (outcome == OnboardingCompletion.protectionActive) ...<Widget>[
          const SizedBox(height: DsSpacing.md),
          Text(
            OnboardingHealthStep.activeScopeSummary,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: palette.textPrimary,
              height: 1.35,
            ),
          ),
          const SizedBox(height: DsSpacing.xs),
          Semantics(
            expanded: _showCheckDetails,
            child: TextButton.icon(
              key: const Key('onboarding_check_details_toggle'),
              onPressed: () =>
                  setState(() => _showCheckDetails = !_showCheckDetails),
              icon: Icon(_showCheckDetails
                  ? Icons.expand_less_rounded
                  : Icons.expand_more_rounded),
              label: Text(
                  _showCheckDetails ? 'Hide check details' : 'Check details'),
            ),
          ),
          if (_showCheckDetails)
            Text(
              HealthPresentation.secureScope,
              key: const Key('onboarding_check_details'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: palette.textPrimary,
                height: 1.35,
              ),
            ),
        ],
        const SizedBox(height: DsSpacing.xl),
        if (_message != null &&
            outcome == OnboardingCompletion.setupIncomplete) ...<Widget>[
          Text(
            _message!,
            key: const Key('onboarding_health_message'),
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.textPrimary),
          ),
          const SizedBox(height: DsSpacing.md),
        ],
        if (outcome == OnboardingCompletion.protectionActive)
          DsButton(
            wrapLabel: true,
            label: OnboardingHealthStep.finishLabel,
            expand: true,
            onPressed: widget.onFinish,
          )
        else ...<Widget>[
          if (outcome == OnboardingCompletion.setupIncomplete)
            DsButton(
              wrapLabel: true,
              label: OnboardingHealthStep.reviewSetupLabel,
              expand: true,
              onPressed: controller.checking
                  ? null
                  : () => _review(onboardingReviewIssue(report)),
            ),
          if (outcome == OnboardingCompletion.unableToVerify)
            DsButton(
              wrapLabel: true,
              label: OnboardingHealthStep.checkAgainLabel,
              expand: true,
              loading: controller.checking,
              onPressed: controller.checking || !controller.available
                  ? null
                  : () => controller.refresh(afterChange: true),
            ),
        ],
        if (issues.isNotEmpty) ...<Widget>[
          const SizedBox(height: DsSpacing.lg),
          Semantics(
              header: true,
              child: Text('What needs attention',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800))),
          const SizedBox(height: DsSpacing.sm),
          for (final HealthIssue issue in issues)
            Padding(
              padding: const EdgeInsets.only(bottom: DsSpacing.sm),
              child: DsCard(
                key: Key('onboarding_health_issue_${issue.code.id}'),
                color: palette.surface,
                borderColor: palette.border,
                padding: const EdgeInsets.all(14),
                onTap: outcome == OnboardingCompletion.setupIncomplete &&
                        _setupCategories.contains(issue.category)
                    ? () => _review(issue)
                    : null,
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      OnboardingIcon(
                          icon: outcome == OnboardingCompletion.setupIncomplete
                              ? Icons.warning_amber_rounded
                              : Icons.help_outline_rounded,
                          size: 40),
                      const SizedBox(width: DsSpacing.sm),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                            Text(HealthPresentation.issue(issue).title,
                                style: theme.textTheme.titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w800)),
                            const SizedBox(height: DsSpacing.xs),
                            Text(
                                issue.code == HealthIssueCode.signalUnknown
                                    ? 'The check could not be read.'
                                    : issue.code ==
                                                HealthIssueCode
                                                    .protectionNotConfigured &&
                                            issue.cause ==
                                                HealthCause.noProtectedApps
                                        ? 'Choose apps to lock.'
                                        : HealthPresentation.issue(issue)
                                            .explanation,
                                style: theme.textTheme.bodySmall
                                    ?.copyWith(color: palette.textSecondary)),
                          ])),
                      if (outcome == OnboardingCompletion.setupIncomplete &&
                          _setupCategories.contains(issue.category))
                        Icon(Icons.chevron_right_rounded,
                            color: palette.textSecondary),
                    ]),
              ),
            ),
        ],
        if (outcome != OnboardingCompletion.protectionActive) ...<Widget>[
          const SizedBox(height: DsSpacing.sm),
          DsButton(
            wrapLabel: true,
            label: OnboardingHealthStep.finishAnywayLabel,
            variant: DsButtonVariant.ghost,
            expand: true,
            onPressed: widget.onFinish,
          ),
        ],
      ],
    );
  }
}
