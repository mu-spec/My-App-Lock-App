import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../app/app_container.dart';
import '../../../data/models/protected_app.dart';
import '../../../rules/smart_rule.dart';
import '../../../utilities/result.dart';
import '../../../app/developer_tools_gate.dart';
import '../../../app/router.dart';
import '../../../design_system/design_system.dart';
import '../../../protection/health/protection_health_engine.dart';
import '../health/health_presentation.dart';
import '../health/health_resume_trigger.dart';
import '../health/protection_health_controller.dart';
import '../security/security_center_recommendations.dart';
import '../security/security_center_summary.dart';
import '../security/security_score.dart';
import 'home_palette.dart';

/// Home tab — Phase 1 "Obsidian & Sapphire" dashboard: branded header,
/// compact protection-status hero, single statistics card, an exact 2×2
/// Quick Actions grid and one compact bottom recommendation/status row,
/// above the shell's five-tab bottom navigation.
///
/// Presentation-only redesign: every displayed value still comes from the
/// existing legitimate state (health monitor, protected-apps repository,
/// smart-rule repository, the Security Center's own recommendation
/// assessment). Nothing is illustrative, nothing is hardcoded, and
/// unknown values stay unknown ("—"). The approved palette is scoped to
/// this screen and the shared navigation; other screens remain untouched.
///
/// Phase 7 / M2–M3 refresh behaviour is unchanged: one coalesced probe
/// when Home first appears, when the tab becomes visible again, when the
/// details screen closes, on "Check again" and on foreground-resume while
/// Home is visible. There is no polling.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.onNavigate, this.isActive = true});

  /// Tab-switch callback provided by the shell so the quick-action tiles
  /// can jump straight to the matching tab.
  final ValueChanged<int>? onNavigate;

  /// Whether the Home tab is the visible tab (the shell keeps every tab
  /// alive in an IndexedStack). Becoming active triggers one refresh.
  final bool isActive;

  /// Stable section label retained for existing callers and tests.
  static const String phaseLabel = 'Quick Actions';

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  ProtectionHealthController? _health;
  AppContainer? _container;
  int? _ruleCount;
  int _summaryGeneration = 0;

  // Protected-apps presentation state (read-only; failures stay unknown).
  List<ProtectedApp> _protectedApps = const <ProtectedApp>[];
  ProtectedAppsSummary? _levelSummary;
  ScoreSourceState _appsLoad = ScoreSourceState.loading;
  ScoreSourceState _graceLoad = ScoreSourceState.loading;
  Duration? _grace;
  Set<String>? _dismissed;

  late final HealthResumeTrigger _resume =
      HealthResumeTrigger(onResumed: _onAppResumed);

  /// Home is what the user sees: the active tab AND the top route (not
  /// covered by the details screen, a setup screen or a lock challenge).
  bool get _visible =>
      mounted && widget.isActive && (ModalRoute.isCurrentOf(context) ?? true);

  void _onAppResumed({required bool returned}) {
    if (!_visible) return;
    unawaited(_health?.refresh(afterChange: returned));
    unawaited(_refreshSummary());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_health != null) return;
    _container = AppScope.read(context);
    _health = ProtectionHealthController(
      _container?.protectionHealth,
    )..addListener(_onHealthChanged);
    if (widget.isActive) unawaited(_refreshSummary());
    _resume.attach();
    if (widget.isActive) unawaited(_health!.refresh());
  }

  @override
  void didUpdateWidget(HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      // Settings may have changed on another tab (protected apps, PIN).
      unawaited(_health?.refresh(afterChange: true));
      unawaited(_refreshSummary());
    }
  }

  /// Reads every Home input concurrently: the saved protected apps (also
  /// the level summary), the smart-rule count, the re-lock grace and the
  /// dismissed-suggestion set (all read-only). Failures remain unknown —
  /// never zero — and a generation guard prevents an older read
  /// replacing a newer one.
  Future<void> _refreshSummary() async {
    final int generation = ++_summaryGeneration;
    _ruleCount = null;
    _levelSummary = null;
    _protectedApps = const <ProtectedApp>[];
    _grace = null;
    _dismissed = null;
    _appsLoad = ScoreSourceState.loading;
    _graceLoad = ScoreSourceState.loading;
    if (mounted) setState(() {});
    final AppContainer? container = _container;
    if (container == null) {
      _appsLoad = ScoreSourceState.failed;
      _graceLoad = ScoreSourceState.failed;
      return;
    }

    Future<int?> readRules() async {
      try {
        final List<SmartRule>? rules =
            (await container.smartRules.getRules()).valueOrNull;
        return rules?.length;
      } catch (_) {
        return null;
      }
    }

    Future<Result<Duration>> readGrace() async {
      try {
        return await container.lockSettings.getGracePeriod();
      } catch (e) {
        return Result.failure(e);
      }
    }

    Future<Set<String>?> readDismissed() async {
      try {
        return await container.preferences
            .getDismissedSecurityRecommendations();
      } catch (_) {
        return null;
      }
    }

    // Explicitly typed (readGrace pattern): an untyped `Result.failure(e)`
    // inside an anonymous closure inferred `Result<dynamic>` and failed the
    // `Future<Result<List<ProtectedApp>>>` assignment.
    Future<Result<List<ProtectedApp>>> readApps() async {
      try {
        return await container.protectedApps.getProtectedApps();
      } catch (e) {
        return Result<List<ProtectedApp>>.failure(e);
      }
    }

    final Future<Result<List<ProtectedApp>>> appsRead = readApps();

    final Future<Result<Duration>> graceRead = readGrace();
    final Future<Set<String>?> dismissedRead = readDismissed();
    final Future<int?> rulesRead = readRules();

    final Result<List<ProtectedApp>> appsResult = await appsRead;
    final Result<Duration> graceResult = await graceRead;
    final Set<String>? dismissed = await dismissedRead;
    final int? rules = await rulesRead;
    if (!mounted || generation != _summaryGeneration) return;
    final List<ProtectedApp>? apps = appsResult.valueOrNull;
    setState(() {
      if (appsResult.isFailure || apps == null) {
        _protectedApps = const <ProtectedApp>[];
        _levelSummary = null;
        _appsLoad = ScoreSourceState.failed;
      } else {
        _protectedApps = List<ProtectedApp>.unmodifiable(apps);
        _levelSummary = ProtectedAppsSummary.fromApps(
          apps,
          nativeLevelFor: container.protectionBootstrap.nativeLevelFor,
        );
        _appsLoad = ScoreSourceState.loaded;
      }
      final Duration? period = graceResult.valueOrNull;
      if (graceResult.isFailure || period == null) {
        _grace = null;
        _graceLoad = ScoreSourceState.failed;
      } else {
        _grace = period;
        _graceLoad = ScoreSourceState.loaded;
      }
      _dismissed = dismissed;
      _ruleCount = rules;
    });
  }

  void _onHealthChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _summaryGeneration++;
    _resume.detach();
    _health?.removeListener(_onHealthChanged);
    _health?.dispose();
    super.dispose();
  }

  Future<void> _openDetails() async {
    final int? tab =
        await Navigator.of(context).pushNamed<int>(RouteNames.protectionHealth);
    if (!mounted) return;
    if (tab != null) widget.onNavigate?.call(tab);
    unawaited(_health?.refresh(afterChange: true));
    unawaited(_refreshSummary());
  }

  /// The first genuine recommendation from the Security Center's own
  /// assessment (same inputs, same wording, same order). Null while the
  /// inputs are loading/unreadable or when there is genuinely nothing to
  /// suggest — Home never invents advice.
  SecurityCenterRecommendation? _topRecommendation(
    ProtectionHealthController? health,
  ) {
    final RecommendationsAssessment assessment =
        SecurityCenterRecommendations.assess(
      RecommendationInputs(
        base: SecurityScoreInputs(
          appsState: _appsLoad,
          apps: _protectedApps,
          nativeLevelFor: _container?.protectionBootstrap.nativeLevelFor,
          graceState: _graceLoad,
          grace: _grace,
          health: health?.report,
          healthChecking: health?.checking ?? false,
          healthFailed: health?.failed ?? false,
        ),
        dismissed: _dismissed,
      ),
    );
    if (assessment.status != RecommendationsStatus.ready ||
        assessment.items.isEmpty) {
      return null;
    }
    return assessment.items.first;
  }

  @override
  Widget build(BuildContext context) {
    final ValueChanged<int>? onNavigate = widget.onNavigate;
    return DecoratedBox(
      // Approved Obsidian background — exact base color, restrained depth
      // comes from the card surfaces, not from glow effects.
      decoration: const BoxDecoration(color: HomePalette.background),
      child: SafeArea(
        child: ListView(
          key: const Key('home_dashboard_scroll'),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: <Widget>[
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _header(),
                    const SizedBox(height: 12),
                    // Compact horizontal protection-status hero with its
                    // genuine actions (same composition for every state).
                    _ProtectionStatusCard(
                      controller: _health,
                      onOpenDetails: _openDetails,
                      onNavigate: onNavigate,
                      appSummary: _levelSummary,
                      appsLoad: _appsLoad,
                      onRefreshSummary: _refreshSummary,
                    ),
                    const SizedBox(height: 12),
                    // Single three-column statistics card (genuine values;
                    // unknown stays "—").
                    _StatsPanel(
                      controller: _health,
                      appSummary: _levelSummary,
                      appsLoad: _appsLoad,
                      ruleCount: _ruleCount,
                    ),
                    const SizedBox(height: 20),
                    Text(HomeScreen.phaseLabel,
                        style: const TextStyle(
                            // Section-heading role: 18sp, weight 600.
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            height: 1.25,
                            color: HomePalette.textPrimary)),
                    const SizedBox(height: 12),
                    _quickActions(onNavigate),
                    const SizedBox(height: 12),
                    // One compact bottom row: Get Started (genuinely no
                    // apps), Protection is active (verified only) or the
                    // Security Center's genuine recommendation.
                    ..._bottomRow(onNavigate),
                    // Developer diagnostics — gated exactly as before
                    // (the gate check must precede the card in source).
                    if (developerDiagnosticsEnabled) ...<Widget>[
                      const SizedBox(height: DsSpacing.xl),
                      const DsSectionTitle('Developer'),
                      const SizedBox(height: DsSpacing.md),
                      DsCard(
                        key: const Key('quick_access_diagnostics'),
                        onTap: () => Navigator.of(context)
                            .pushNamed(RouteNames.detectionDiagnostics),
                        child: Row(
                          children: <Widget>[
                            Icon(Icons.terminal,
                                color: context.dsColors.primary),
                            const SizedBox(width: DsSpacing.md),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text('Detection diagnostics',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700)),
                                  SizedBox(height: DsSpacing.xxs),
                                  Text('Verify foreground app detection'),
                                ],
                              ),
                            ),
                            Icon(Icons.chevron_right,
                                color: context.dsColors.textSecondary),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Compact branded header — sapphire rounded-square launcher mark with
  /// the product name. Balanced alignment, compact vertical spacing; no
  /// decorative bell or fictional notification indicator.
  Widget _header() => Semantics(
        container: true,
        header: true,
        label: 'Smart App Lock home',
        child: Row(
          children: <Widget>[
            ExcludeSemantics(
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[Color(0xFF4A85F7), HomePalette.primaryDeep],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: HomePalette.primary.withValues(alpha: .25),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: OverflowBox(
                    maxWidth: 80,
                    maxHeight: 80,
                    child: Transform.translate(
                      // The glyph sits ~2px above the canvas centre.
                      offset: const Offset(0, 2),
                      child: Image.asset(
                        'assets/branding/launcher_foreground.png',
                        width: 80,
                        height: 80,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.medium,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Smart App Lock',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                  color: HomePalette.textPrimary,
                ),
              ),
            ),
          ],
        ),
      );

  /// Exact 2×2 Quick Actions grid: identical widths and heights at normal
  /// text sizes, horizontal icon-and-text composition, one column when
  /// accessibility text scaling needs the room. Every tile keeps its
  /// destination, key and ≥48dp target.
  Widget _quickActions(ValueChanged<int>? onNavigate) {
    return LayoutBuilder(builder: (context, constraints) {
      final bool largeText = MediaQuery.textScalerOf(context).scale(14) > 18;
      final double available = constraints.maxWidth;
      const double gap = 12;
      final int columns = largeText ? 1 : 2;
      final double width =
          columns == 1 ? available : (available - gap) / columns;

      const List<(Key, IconData, String, int)> actions =
          <(Key, IconData, String, int)>[
        (Key('quick_access_apps'), Icons.lock_rounded, 'Lock Apps', 1),
        (Key('quick_access_smart'), Icons.schedule_rounded, 'Smart Rules', 2),
        (
          Key('quick_access_security'),
          Icons.shield_rounded,
          'Security Center',
          3
        ),
        (Key('quick_access_settings'), Icons.settings_rounded, 'Settings', 4),
      ];

      Widget tile((Key, IconData, String, int) action) => SizedBox(
            key: action.$1,
            width: columns == 1 ? null : width,
            height: largeText ? null : 80,
            child: _QuickTile(
              icon: action.$2,
              label: action.$3,
              onTap: () => onNavigate?.call(action.$4),
            ),
          );

      if (columns == 1) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (int i = 0; i < actions.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(height: gap),
              tile(actions[i]),
            ],
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              tile(actions[0]),
              const SizedBox(width: gap),
              tile(actions[1]),
            ],
          ),
          const SizedBox(height: gap),
          Row(
            children: <Widget>[
              tile(actions[2]),
              const SizedBox(width: gap),
              tile(actions[3]),
            ],
          ),
        ],
      );
    });
  }

  /// The single compact bottom row: Get Started only when genuinely no
  /// app is selected, "Protection is active" only when the health monitor
  /// has verified protection, otherwise the Security Center's genuine
  /// first recommendation — or nothing at all.
  List<Widget> _bottomRow(ValueChanged<int>? onNavigate) {
    final bool appsReady = _appsLoad == ScoreSourceState.loaded;
    if (appsReady && (_levelSummary?.isEmpty ?? false)) {
      return <Widget>[
        _StatusRow(
          key: const Key('home_get_started'),
          icon: Icons.lightbulb_rounded,
          accent: HomePalette.warning,
          title: 'Get Started',
          message: 'Choose apps to lock and keep them private.',
          onTap: () => onNavigate?.call(1),
        ),
      ];
    }
    final HealthStatusView status = HealthPresentation.status(
      _health?.report,
      checking: _health?.checking ?? false,
      failed: _health?.failed ?? false,
    );
    final bool verifiedActive = status.level == SecurityLevel.secured &&
        appsReady &&
        (_levelSummary?.total ?? 0) > 0;
    if (verifiedActive) {
      return <Widget>[
        _StatusRow(
          key: const Key('home_status_active_row'),
          icon: Icons.check_circle_rounded,
          accent: HomePalette.success,
          title: 'Protection is active',
          message: 'Your important apps are locked.',
          onTap: _openDetails,
        ),
      ];
    }
    final SecurityCenterRecommendation? rec = _topRecommendation(_health);
    if (rec == null) return const <Widget>[];
    return <Widget>[_RecommendationCard(rec: rec, onNavigate: onNavigate)];
  }
}

/// A visual summary of the existing health presentation; no new classifier.
class _ProtectionStatusCard extends StatelessWidget {
  const _ProtectionStatusCard({
    required this.controller,
    required this.onOpenDetails,
    required this.onNavigate,
    required this.appSummary,
    required this.appsLoad,
    required this.onRefreshSummary,
  });

  final Future<void> Function() onRefreshSummary;
  final ProtectedAppsSummary? appSummary;
  final ScoreSourceState appsLoad;
  final ProtectionHealthController? controller;
  final VoidCallback onOpenDetails;
  final ValueChanged<int>? onNavigate;

  /// Sentence-case display copy for the approved reference. The genuine
  /// health wording is preserved for every message; only the heading is
  /// presented in the reference's calm, non-uppercase style. "Protection
  /// On" is derived exclusively from a verified secure health report —
  /// never from selected apps or saved settings alone.
  static String displayTitle(HealthStatusView status) {
    if (status.title == HealthPresentation.secureTitle) {
      return 'Protection On';
    }
    if (status.title == HealthPresentation.attentionTitle) {
      return 'Attention required';
    }
    if (status.title == HealthPresentation.offlineTitle) {
      return 'Protection Off';
    }
    return status.title;
  }

  @override
  Widget build(BuildContext context) {
    final ProtectionHealthController? health = controller;
    final ProtectionHealthReport? report = health?.report;
    final bool checking = health?.checking ?? false;
    final HealthStatusView status = HealthPresentation.status(
      report,
      checking: checking,
      failed: health?.failed ?? false,
    );
    final List<HealthIssue> problems = (report?.issues ?? const <HealthIssue>[])
        .where((HealthIssue i) => i.severity != HealthIssueSeverity.advisory)
        .toList();
    final bool available = health?.available ?? false;
    final bool secured = status.title == HealthPresentation.secureTitle;
    final bool noApps =
        appsLoad == ScoreSourceState.loaded && (appSummary?.isEmpty ?? false);
    // Genuine primary action: choose apps while nothing is selected,
    // manage apps once protection is verified, otherwise the existing
    // fix/details action required by the actual state.
    final String primaryLabel = !available
        ? ''
        : noApps
            ? 'Choose apps'
            : secured
                ? 'Manage apps'
                : report == null
                    ? 'View details'
                    : 'Fix protection';
    final bool primaryOpensApps = noApps || secured;
    final Color tone = secured
        ? HomePalette.success
        : switch (status.level) {
            SecurityLevel.atRisk => HomePalette.warning,
            SecurityLevel.vulnerable => HomePalette.danger,
            _ => HomePalette.textSecondary,
          };
    final bool motion = !MediaQuery.disableAnimationsOf(context);

    final Widget heroBody = Column(
      key: const Key('home_protection_status'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (checking) ...<Widget>[
          const SizedBox(height: 4),
          const Center(
            child: SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: HomePalette.textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        Semantics(
          container: true,
          label: 'Protection status: ${displayTitle(status)}',
          child: LayoutBuilder(builder: (context, constraints) {
            // Side-by-side wherever the artwork and copy genuinely fit
            // (measured AFTER the card's own padding — a normal 360dp
            // phone qualifies); stack only when text scale or a narrow
            // viewport truly requires it.
            final bool largeText =
                MediaQuery.textScalerOf(context).scale(14) > 18;
            final bool wide = constraints.maxWidth >= 270 && !largeText;
            final Widget textCol = _StatusCopy(
              status: status,
              displayTitle: displayTitle(status),
              color: tone,
              problems: problems,
              motion: motion,
              secured: secured,
            );
            final Widget art = _StatusArt(asset: _artPath(status));
            if (wide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Expanded(child: textCol),
                  const SizedBox(width: 12),
                  art,
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                textCol,
                const SizedBox(height: 12),
                Center(child: art),
              ],
            );
          }),
        ),
        if (available && primaryLabel.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Wrap(
              alignment: WrapAlignment.start,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 8,
              children: <Widget>[
                _HomePrimaryButton(
                  label: primaryLabel,
                  chevron: primaryOpensApps,
                  onPressed: primaryOpensApps
                      ? () => onNavigate?.call(1)
                      : onOpenDetails,
                ),
                if (secured)
                  _HomeOutlinedButton(
                    label: 'View details',
                    onPressed: onOpenDetails,
                  )
                else if (noApps && report != null)
                  _HomeOutlinedButton(
                    label: 'Fix protection',
                    onPressed: onOpenDetails,
                  ),
                TextButton(
                  key: const Key('home_check_again'),
                  onPressed: checking
                      ? null
                      : () {
                          unawaited(health!.refresh(afterChange: true));
                          unawaited(onRefreshSummary());
                        },
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    foregroundColor: HomePalette.textPrimary,
                    side: BorderSide(
                      color: HomePalette.textSecondary.withValues(alpha: .40),
                      width: 1.25,
                    ),
                    // Premium rounded-rectangle secondary button (r12).
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  child: Text(checking ? 'Checking…' : 'Check again'),
                ),
              ],
            ),
          ),
      ],
    );

    return Container(
      decoration: BoxDecoration(
        // Restrained charcoal depth: approved card surface falling into
        // the approved background — no saturated navy, no cyan glow.
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[HomePalette.card, HomePalette.background],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: HomePalette.border),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: .25),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: motion
          ? TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: 1),
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              builder: (context, t, child) => Opacity(
                opacity: t,
                child: Transform.translate(
                  offset: Offset(0, 10 * (1 - t)),
                  child: child,
                ),
              ),
              child: heroBody,
            )
          : heroBody,
    );
  }

  /// Genuine artwork per state. The verified state shows the approved
  /// check-mark shield; the reference's padlock shield with its subtle
  /// dimensional glow represents the off state; every other state keeps
  /// its own genuine illustration.
  static String _artPath(HealthStatusView status) {
    if (status.title == HealthPresentation.secureTitle) {
      return 'assets/illustrations/shield_padlock_hero.png';
    }
    return switch (status.title) {
      HealthPresentation.checkingTitle =>
        'assets/home_status/status_checking.png',
      HealthPresentation.attentionTitle =>
        'assets/home_status/status_attention.png',
      HealthPresentation.offlineTitle =>
        status.level == SecurityLevel.vulnerable
            ? 'assets/home_status/status_offline.png'
            : 'assets/home_status/hero_secure.png',
      // "Status unavailable": a failed check reads as unable-to-verify,
      // while "has not been checked yet" is genuinely pending.
      HealthPresentation.unavailableTitle =>
        status.message.contains('has not been checked')
            ? 'assets/home_status/status_pending.png'
            : 'assets/home_status/status_offline.png',
      _ => 'assets/home_status/status_offline.png',
    };
  }
}

/// Heading + genuine message + top-issue chip. The heading wraps naturally
/// (long state titles must never clip) and cross-fades on state changes.
class _StatusCopy extends StatelessWidget {
  const _StatusCopy({
    required this.status,
    required this.displayTitle,
    required this.color,
    required this.problems,
    required this.motion,
    required this.secured,
  });

  final HealthStatusView status;
  final String displayTitle;
  final Color color;
  final List<HealthIssue> problems;
  final bool motion;
  final bool secured;

  @override
  Widget build(BuildContext context) {
    final Widget heading = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        if (secured) ...<Widget>[
          const Icon(
            Icons.check_circle_rounded,
            size: 24,
            color: HomePalette.success,
          ),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            displayTitle,
            style: const TextStyle(
              // Protection-status role: 24sp, weight 700.
              fontSize: 24,
              fontWeight: FontWeight.w700,
              height: 1.15,
              color: HomePalette.textPrimary,
            ),
          ),
        ),
      ],
    );
    final Widget column = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        heading,
        const SizedBox(height: 8),
        Text(
          status.message,
          style: const TextStyle(
            // Supporting text: 14sp, weight 400.
            fontSize: 14,
            fontWeight: FontWeight.w400,
            height: 1.4,
            color: HomePalette.textSecondary,
          ),
        ),
        if (problems.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: color.withValues(alpha: .14),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: color.withValues(alpha: .35)),
            ),
            child: Text(
              problems.length == 1
                  ? HealthPresentation.issue(problems.first).title
                  : '${HealthPresentation.issue(problems.first).title} '
                      '(+${problems.length - 1} more)',
              key: const Key('home_top_issue'),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.3,
                color: color == HomePalette.textSecondary
                    ? HomePalette.textPrimary
                    : color,
              ),
            ),
          ),
        ],
      ],
    );
    if (!motion) return column;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: child,
      ),
      child: KeyedSubtree(
        key: ValueKey<String>('${status.title}|${status.message}'),
        child: column,
      ),
    );
  }
}

/// Decorative 3D state illustration (genuine RGBA asset, no background).
class _StatusArt extends StatelessWidget {
  const _StatusArt({required this.asset});
  final String asset;

  @override
  Widget build(BuildContext context) {
    final double dpr = MediaQuery.devicePixelRatioOf(context);
    final double size = 120;
    return ExcludeSemantics(
      child: Image.asset(
        asset,
        width: size,
        height: size,
        fit: BoxFit.contain,
        cacheWidth: (size * dpr).round(),
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
      ),
    );
  }
}

/// One horizontal three-column statistics panel (unknown stays "—").
class _StatsPanel extends StatelessWidget {
  const _StatsPanel({
    required this.controller,
    required this.appSummary,
    required this.appsLoad,
    required this.ruleCount,
  });

  final ProtectionHealthController? controller;
  final ProtectedAppsSummary? appSummary;
  final ScoreSourceState appsLoad;
  final int? ruleCount;

  @override
  Widget build(BuildContext context) {
    final ProtectionHealthReport? report = controller?.report;
    final bool largeText = MediaQuery.textScalerOf(context).scale(14) > 18;

    final bool appsKnown =
        appsLoad == ScoreSourceState.loaded && appSummary != null;
    final String appsValue = appsKnown ? (appSummary!.total.toString()) : '—';
    final String rulesValue = ruleCount?.toString() ?? '—';

    // Genuine issue findings: a verified zero reads as an applicable
    // status, unknown stays "—" — never a fabricated zero.
    final String issuesValue;
    final String issuesLabel;
    final Color issuesColor;
    if (report == null) {
      issuesValue = '—';
      issuesLabel = 'Health findings';
      issuesColor = HomePalette.textSecondary;
    } else if (report.issues.isEmpty) {
      issuesValue = 'All Good';
      issuesLabel = 'No issues';
      issuesColor = HomePalette.success;
    } else {
      issuesValue = report.issues.length.toString();
      issuesLabel = report.issues.length == 1 ? 'Issue' : 'Issues';
      issuesColor = HomePalette.warning;
    }

    final List<Widget> cells = <Widget>[
      _StatCell(
        key: const Key('home_selected_apps_count'),
        icon: Icons.grid_view_rounded,
        iconColor: HomePalette.primary,
        value: appsValue,
        label: 'Apps selected',
        valueColor:
            appsKnown ? HomePalette.textPrimary : HomePalette.textSecondary,
      ),
      _StatCell(
        key: const Key('home_rules_count'),
        icon: Icons.layers_rounded,
        iconColor: HomePalette.primary,
        value: rulesValue,
        label: 'Saved rules',
        valueColor: ruleCount != null
            ? HomePalette.textPrimary
            : HomePalette.textSecondary,
      ),
      _StatCell(
        key: const Key('home_health_issue_count'),
        icon: Icons.shield_rounded,
        iconColor: report == null ? HomePalette.textSecondary : issuesColor,
        value: issuesValue,
        label: issuesLabel,
        valueColor: report == null ? HomePalette.textSecondary : issuesColor,
        statusValue: report != null && report.issues.isEmpty,
      ),
    ];

    return LayoutBuilder(builder: (context, constraints) {
      final bool rowLayout = constraints.maxWidth >= 300 && !largeText;
      return Container(
        padding: EdgeInsets.symmetric(
          horizontal: rowLayout ? 6 : 14,
          vertical: 12,
        ),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[HomePalette.card, HomePalette.background],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: HomePalette.border),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: .20),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: rowLayout
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(child: cells[0]),
                  _separator(),
                  Expanded(child: cells[1]),
                  _separator(),
                  Expanded(child: cells[2]),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  cells[0],
                  _hSeparator(),
                  cells[1],
                  _hSeparator(),
                  cells[2],
                ],
              ),
      );
    });
  }

  static Widget _separator() => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 8),
        child: Container(
          width: 1,
          height: 44,
          color: HomePalette.border,
        ),
      );

  static Widget _hSeparator() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Container(
          height: 1,
          color: HomePalette.border,
        ),
      );
}

class _StatCell extends StatelessWidget {
  const _StatCell({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
    required this.valueColor,
    this.statusValue = false,
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;
  final Color valueColor;

  /// True when [value] is an applicable non-numeric status ("All Good").
  final bool statusValue;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 20, color: iconColor),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.fade,
            textAlign: TextAlign.center,
            style: TextStyle(
              // Statistics number: 24sp, weight 700 (status text steps
              // down so it never clips in one column).
              fontSize: statusValue ? 16 : 24,
              fontWeight: FontWeight.w700,
              color: valueColor,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            // Complete labels: wrap to a second line instead of ellipsis.
            maxLines: 2,
            softWrap: true,
            style: const TextStyle(
              // Statistics label: 13sp, weight 500.
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.25,
              color: HomePalette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact bottom row — icon tile, short title, concise supporting
/// message and a trailing chevron; the whole row is one ≥48dp target.
class _StatusRow extends StatelessWidget {
  const _StatusRow({
    super.key,
    required this.icon,
    required this.accent,
    required this.title,
    required this.message,
    required this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String message;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: HomePalette.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: HomePalette.border),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                _HomeIconTile(icon: icon, accent: accent, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                          color: HomePalette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        message,
                        maxLines: 2,
                        softWrap: true,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w400,
                          height: 1.3,
                          color: HomePalette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.chevron_right,
                  size: 22,
                  color: HomePalette.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Genuine recommendation row — the Security Center's first item, same
/// wording; the action opens the Security tab where it is handled.
class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({required this.rec, required this.onNavigate});

  final SecurityCenterRecommendation rec;
  final ValueChanged<int>? onNavigate;

  @override
  Widget build(BuildContext context) {
    return _StatusRow(
      key: const Key('home_recommendation'),
      icon: Icons.lightbulb_rounded,
      accent: HomePalette.primary,
      title: rec.title,
      message: rec.reason,
      onTap: () => onNavigate?.call(3),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 80),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: HomePalette.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: HomePalette.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                _HomeIconTile(
                  icon: icon,
                  accent: HomePalette.primary,
                  size: 44,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    softWrap: true,
                    style: const TextStyle(
                      // Quick Action title: 15sp, weight 600.
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                      color: HomePalette.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Filled Sapphire primary button (Home only): ≥48dp, r14, 15sp w600
/// white label with an optional trailing chevron. The deeper sapphire
/// fill keeps white text at AA contrast.
class _HomePrimaryButton extends StatelessWidget {
  const _HomePrimaryButton({
    required this.label,
    required this.onPressed,
    this.chevron = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onPressed,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[HomePalette.primary, HomePalette.primaryDeep],
              ),
              borderRadius: BorderRadius.circular(14),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: HomePalette.primary.withValues(alpha: .28),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Text(
                  label,
                  style: const TextStyle(
                    // Primary button text: 15sp, weight 600.
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                    color: Colors.white,
                  ),
                ),
                if (chevron) ...<Widget>[
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right,
                      size: 18, color: Colors.white),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Outlined secondary action (Home only): ≥48dp, r12, neutral ink on a
/// subtle sapphire-gray hairline.
class _HomeOutlinedButton extends StatelessWidget {
  const _HomeOutlinedButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onPressed,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: HomePalette.textSecondary.withValues(alpha: .40),
                width: 1.25,
              ),
            ),
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                height: 1.2,
                color: HomePalette.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dimensional Sapphire icon container (Home only): rounded square with
/// a restrained sapphire tint, hairline and a subtle blue shadow — the
/// reference's icon treatment without legacy cyan glow.
class _HomeIconTile extends StatelessWidget {
  const _HomeIconTile({
    required this.icon,
    required this.accent,
    required this.size,
  });

  final IconData icon;
  final Color accent;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              accent.withValues(alpha: .20),
              accent.withValues(alpha: .08),
            ],
          ),
          borderRadius: BorderRadius.circular(size * .30),
          border: Border.all(color: accent.withValues(alpha: .30)),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: accent.withValues(alpha: .18),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Icon(icon, size: size * .64, color: accent),
      ),
    );
  }
}
