import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../design_system/design_system.dart';
import '../../../protection/health/protection_health_engine.dart';
import '../../../protection/health/protection_health_monitor.dart';
import '../../../services/watcher_service.dart';
import '../health/health_presentation.dart';
import '../health/health_resume_trigger.dart';
import '../health/protection_health_controller.dart';
import 'onboarding_typography.dart';
import 'onboarding_visuals.dart';
import 'premium_setup.dart';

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
      'Android confirmed that every protection check passed. Protected apps '
      'will ask for your PIN, pattern or biometrics.';
  static const String incompleteTitle = 'Setup Incomplete';
  static const String incompleteMessage =
      'Some required permissions or setup steps are missing, so protected '
      'apps may not lock yet.';
  static const String notificationsOnlyMessage =
      'Notifications are off for Smart App Lock. App locking does not depend '
      'on them, but the protection status notification stays hidden, so you '
      'may not notice if protection stops. Review setup to allow them.';
  static const String openSettingsFailedMessage =
      "Couldn't open Android settings. Please try again.";
  static const String unableTitle = 'Unable to Verify';
  static const String unableMessage =
      "Smart App Lock couldn't confirm that protection is working. This "
      'does not mean it is working. Check again, or open Protection Health '
      'from the Home tab later.';
  static const String checkAgainLabel = 'Check again';
  static const String reviewSetupLabel = 'Review setup';
  static const String finishLabel = 'Go to Smart App Lock';
  static const String finishAnywayLabel = 'Finish for now';

  @override
  State<OnboardingHealthStep> createState() => _OnboardingHealthStepState();
}

/// Premium shield illustration for each genuine protection outcome.
/// Decorative only: the status text, pill and issue cards remain the
/// authoritative presentation of real state. The three shields are drawn
/// in-app (same vector family as the setup artwork) so they ship with the
/// code, render identically everywhere, and can never imply a state the
/// text does not already report.
class _ProtectionStateArtwork extends StatelessWidget {
  const _ProtectionStateArtwork({required this.outcome});
  final OnboardingCompletion outcome;

  /// Bundled 3D renders — one per genuine outcome. The in-app vector
  /// shield below is retained as the [Image.errorBuilder] fallback so a
  /// missing asset can never break the health step.
  static const Map<OnboardingCompletion, String> _assets =
      <OnboardingCompletion, String>{
    OnboardingCompletion.protectionActive:
        'assets/illustrations/onboarding/protection_success.png',
    OnboardingCompletion.setupIncomplete:
        'assets/illustrations/onboarding/protection_incomplete.png',
    OnboardingCompletion.unableToVerify:
        'assets/illustrations/onboarding/protection_unknown.png',
  };

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    final String? asset = _assets[outcome];
    return ExcludeSemantics(
      child: SizedBox(
        width: 184,
        height: 152,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: reduceMotion ? 1 : 0, end: 1),
          duration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 520),
          curve: Curves.easeOutCubic,
          builder: (context, t, child) => Opacity(
            opacity: t.clamp(0.0, 1.0),
            child: Transform.scale(scale: .94 + .06 * t, child: child),
          ),
          child: asset == null
              ? CustomPaint(painter: _ProtectionShieldPainter(outcome: outcome))
              : Image.asset(
                  asset,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  errorBuilder: (context, error, stackTrace) => CustomPaint(
                    painter: _ProtectionShieldPainter(outcome: outcome),
                  ),
                ),
        ),
      ),
    );
  }
}

/// Rounded dimensional shield, one treatment per [OnboardingCompletion]:
/// verified (check), incomplete (notched shield + amber caution mark) and
/// unable-to-verify (fogged shield with an orbiting uncertainty ring).
class _ProtectionShieldPainter extends CustomPainter {
  const _ProtectionShieldPainter({required this.outcome});
  final OnboardingCompletion outcome;

  static Path _shield(Rect b) => Path()
    ..moveTo(b.center.dx, b.top)
    ..lineTo(b.right - 12, b.top + 13)
    ..quadraticBezierTo(b.right, b.top + 17, b.right, b.top + 36)
    ..lineTo(b.right, b.top + b.height * .52)
    ..quadraticBezierTo(b.right, b.bottom - 20, b.center.dx, b.bottom)
    ..quadraticBezierTo(b.left, b.bottom - 20, b.left, b.top + b.height * .52)
    ..lineTo(b.left, b.top + 36)
    ..quadraticBezierTo(b.left, b.top + 17, b.left + 12, b.top + 13)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = size.center(Offset.zero);
    final Rect box = Rect.fromCenter(
        center: c + const Offset(0, 2), width: 108, height: 130);

    // Atmospheric halo behind the shield.
    final Color halo = switch (outcome) {
      OnboardingCompletion.protectionActive => PremiumSetup.cyan,
      OnboardingCompletion.setupIncomplete => PremiumTokens.warning,
      OnboardingCompletion.unableToVerify => PremiumTokens.textSecondary,
    };
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          center: Alignment.center,
          radius: .55,
          colors: <Color>[
            halo.withValues(alpha: .16),
            halo.withValues(alpha: 0),
          ],
        ).createShader(Offset.zero & size),
    );

    Path body = _shield(box);
    if (outcome == OnboardingCompletion.setupIncomplete) {
      // A real missing segment: the notch is part of the silhouette.
      final Path notch = Path()
        ..addRRect(RRect.fromRectAndRadius(
          Rect.fromLTWH(box.right - 40, box.bottom - 52, 56, 60),
          const Radius.circular(16),
        ));
      body = Path.combine(PathOperation.difference, body, notch);
    }

    // Soft drop shadow, then the dimensional fill.
    canvas.drawPath(
      body,
      Paint()
        ..color = Colors.black.withValues(alpha: .38)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9)
        ..blendMode = BlendMode.srcOver,
    );
    final Rect fillRect = box;
    canvas.drawPath(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: outcome == OnboardingCompletion.unableToVerify
              ? const <Color>[Color(0xFF31558C), Color(0xFF12295B)]
              : outcome == OnboardingCompletion.setupIncomplete
                  ? const <Color>[Color(0xFF4E7BE8), Color(0xFF16346F)]
                  : const <Color>[
                      PremiumSetup.accent,
                      PremiumSetup.deepPrimary,
                    ],
        ).createShader(fillRect),
    );

    // Rim light + inner hairline.
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..color = (outcome == OnboardingCompletion.protectionActive
                ? PremiumSetup.cyan
                : Colors.white)
            .withValues(
                alpha: outcome == OnboardingCompletion.protectionActive
                    ? .75
                    : .34),
    );

    switch (outcome) {
      case OnboardingCompletion.protectionActive:
        final Paint check = Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
        canvas.drawPath(
          Path()
            ..moveTo(c.dx - 24, c.dy + 2)
            ..lineTo(c.dx - 7, c.dy + 19)
            ..lineTo(c.dx + 26, c.dy - 17),
          check,
        );
      case OnboardingCompletion.setupIncomplete:
        // Amber caution badge in the clear lower-left area.
        final Rect badge = Rect.fromCenter(
            center: Offset(box.left + 22, box.bottom - 30),
            width: 40,
            height: 36);
        final Path tri = Path()
          ..moveTo(badge.center.dx, badge.top + 4)
          ..lineTo(badge.right - 2, badge.bottom - 4)
          ..quadraticBezierTo(
              badge.right, badge.bottom, badge.right - 6, badge.bottom)
          ..lineTo(badge.left + 6, badge.bottom)
          ..quadraticBezierTo(
              badge.left, badge.bottom, badge.left + 2, badge.bottom - 4)
          ..close();
        canvas.drawPath(
          tri,
          Paint()
            ..color = Colors.black.withValues(alpha: .35)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        );
        canvas.drawPath(tri, Paint()..color = PremiumTokens.warning);
        final Paint mark = Paint()
          ..color = const Color(0xFF3B2405)
          ..strokeWidth = 4.4
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(badge.center.dx, badge.top + 13),
            Offset(badge.center.dx, badge.bottom - 13), mark);
        canvas.drawCircle(Offset(badge.center.dx, badge.bottom - 7.5), 2.6,
            Paint()..color = const Color(0xFF3B2405));
      case OnboardingCompletion.unableToVerify:
        // Fog veil across the shield face.
        final Rect veil = Rect.fromCenter(center: c, width: 116, height: 64);
        canvas.drawRect(
          veil,
          Paint()
            ..shader = RadialGradient(
              colors: <Color>[
                Colors.white.withValues(alpha: .30),
                Colors.white.withValues(alpha: 0),
              ],
            ).createShader(veil),
        );
        // Orbiting uncertainty dots (a question mark would be typography;
        // scattered signal reads as "not confirmed" without words).
        final Paint dot = Paint()..color = PremiumTokens.textSecondary;
        final Paint dotCyan = Paint()..color = PremiumSetup.cyan;
        canvas.drawCircle(Offset(box.right + 16, box.top + 44), 5, dot);
        canvas.drawCircle(Offset(box.right + 26, box.top + 70), 3.6, dotCyan);
        canvas.drawCircle(Offset(box.right + 12, box.top + 92), 4.2, dot);
    }
  }

  @override
  bool shouldRepaint(covariant _ProtectionShieldPainter oldDelegate) =>
      oldDelegate.outcome != outcome;
}

class _OnboardingHealthStepState extends State<OnboardingHealthStep> {
  ProtectionHealthController? _controller;

  /// False until this step's own first refresh settles: an earlier
  /// observation (e.g. from app start) is never shown as the result.
  bool _firstCheckDone = false;
  String? _message;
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
          const Center(child: CircularProgressIndicator()),
          const SizedBox(height: DsSpacing.lg),
          Text(
            OnboardingHealthStep.checkingTitle,
            textAlign: TextAlign.center,
            style: OnboardingType.sectionHeading(context),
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
        const SizedBox(height: DsSpacing.lg),
        Center(child: _ProtectionStateArtwork(outcome: outcome)),
        const SizedBox(height: DsSpacing.lg),
        Text(
          title,
          key: const Key('onboarding_health_title'),
          textAlign: TextAlign.center,
          style: OnboardingType.mainHeading(context)?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        if (outcome == OnboardingCompletion.protectionActive) ...<Widget>[
          const SizedBox(height: DsSpacing.sm),
          Center(
            child: MediaQuery.textScalerOf(context).scale(14) >= 20
                ? Text(OnboardingHealthStep.activeLabel,
                    textAlign: TextAlign.center,
                    style: OnboardingType.bodySecondary(context)?.copyWith(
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
          style: OnboardingType.body(context)?.copyWith(
            color: palette.textSecondary,
          ),
        ),
        if (outcome == OnboardingCompletion.protectionActive) ...<Widget>[
          const SizedBox(height: DsSpacing.md),
          Text(
            HealthPresentation.secureScope,
            textAlign: TextAlign.center,
            style: OnboardingType.bodySecondary(context)?.copyWith(
              color: palette.textSecondary,
            ),
          ),
        ],
        if (issues.isNotEmpty) ...<Widget>[
          const SizedBox(height: DsSpacing.lg),
          Semantics(
              header: true,
              child: Text('What needs attention',
                  style: OnboardingType.sectionHeading(context)
                      ?.copyWith(fontWeight: FontWeight.w700))),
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
                          icon: Icons.info_outline_rounded, size: 40),
                      const SizedBox(width: DsSpacing.sm),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                            Text(HealthPresentation.issue(issue).title,
                                style: OnboardingType.cardTitle(context)
                                    ?.copyWith(fontWeight: FontWeight.w700)),
                            const SizedBox(height: DsSpacing.xs),
                            Text(HealthPresentation.issue(issue).explanation,
                                style: OnboardingType.bodySecondary(context)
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
        const SizedBox(height: DsSpacing.xl),
        if (_message != null &&
            outcome == OnboardingCompletion.setupIncomplete) ...<Widget>[
          Text(
            _message!,
            key: const Key('onboarding_health_message'),
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.danger),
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
