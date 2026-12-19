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
/// compact protection-status hero, a single three-column statistics card,
/// an exact 2×2 Quick Actions grid and one compact bottom
/// recommendation/status row, above the shell's five-tab bottom
/// navigation.
///
/// Presentation-only redesign: every displayed value still comes from the
/// existing legitimate state (health monitor, protected-apps repository,
/// smart-rule repository, the Security Center's own recommendation
/// assessment). Nothing is illustrative, nothing is hardcoded, and
/// unknown values stay unknown ("—"). The approved palette resolves from
/// the active theme (Obsidian dark by default, neutral white/graphite
/// light) and stays scoped to this screen and the shared navigation.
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
    final HomePalette p = HomePalette.of(context);
    return DecoratedBox(
      // Approved Obsidian background (dark default) or the neutral
      // white/graphite light variant — resolved from the active theme.
      decoration: BoxDecoration(color: p.background),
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
                    _header(p),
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
                    Text(
                      HomeScreen.phaseLabel,
                      style: TextStyle(
                        // Section-heading role: 18sp, weight 600.
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _quickActions(onNavigate),
                    const SizedBox(height: 12),
                    // One compact bottom row: a genuine Security Center
                    // recommendation, Protection is active (verified
                    // only, never over a recommendation), or Get Started
                    // when the hero cannot act — the hero owns the empty
                    // state so "Choose apps" is never repeated across
                    // sections.
                    ..._bottomRow(onNavigate, p),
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
  Widget _header(HomePalette p) => Semantics(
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
                  // Not const: `HomePalette.dark.primaryDeep` is an
                  // instance-field read on a const object, which constant
                  // evaluation rejects (const_eval_property_access). The
                  // stops are theme-independent brand marks, so runtime
                  // construction renders byte-identical output in Dark,
                  // Light and System themes.
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[
                      Color(0xFF4A85F7),
                      HomePalette.dark.primaryDeep,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: p.primary.withValues(alpha: .25),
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
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                  color: p.textPrimary,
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

      // One premium dimensional sapphire icon family (padlock, clock,
      // shield, gear) — same material, perspective and size, matching
      // the approved reference instead of flat generic glyphs.
      const List<(Key, String, String, int)> actions =
          <(Key, String, String, int)>[
        (
          Key('quick_access_apps'),
          'assets/home_quick_actions/qa_padlock.png',
          'Lock Apps',
          1
        ),
        (
          Key('quick_access_smart'),
          'assets/home_quick_actions/qa_clock.png',
          'Smart Rules',
          2
        ),
        (
          Key('quick_access_security'),
          'assets/home_quick_actions/qa_shield.png',
          'Security Center',
          3
        ),
        (
          Key('quick_access_settings'),
          'assets/home_quick_actions/qa_gear.png',
          'Settings',
          4
        ),
      ];

      Widget tile((Key, String, String, int) action) => SizedBox(
            key: action.$1,
            width: columns == 1 ? null : width,
            height: largeText ? null : 80,
            child: _QuickTile(
              asset: action.$2,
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

  /// The single compact bottom row, in priority order:
  /// 1. genuinely no app selected while the hero cannot act — Get
  ///    Started; otherwise the hero owns the empty state ("No apps are
  ///    locked yet" + Choose apps) so "Choose apps" is never repeated
  ///    across sections (a distinct PIN-setup recommendation may still
  ///    appear beside it);
  /// 2. a genuine Security Center recommendation — never suppressed by
  ///    the decorative verified-active row;
  /// 3. "Protection is active" — only when the health monitor has
  ///    verified protection and there is no recommendation to show;
  /// 4. nothing at all.
  List<Widget> _bottomRow(ValueChanged<int>? onNavigate, HomePalette p) {
    final bool appsReady = _appsLoad == ScoreSourceState.loaded;
    final bool noApps = appsReady && (_levelSummary?.isEmpty ?? false);
    final SecurityCenterRecommendation? rec = _topRecommendation(_health);
    if (noApps) {
      if (!(_health?.available ?? false)) {
        return <Widget>[
          _StatusRow(
            key: const Key('home_get_started'),
            icon: Icons.lightbulb_rounded,
            accent: p.warning,
            title: 'Get Started',
            message: 'Choose apps to lock and keep them private.',
            onTap: () => onNavigate?.call(1),
          ),
        ];
      }
      // Distinct setup advice (PIN/pattern) may still appear; app-
      // selection advice never repeats what the hero already offers.
      if (rec != null && rec.kind == RecommendationKind.setupCredential) {
        return <Widget>[
          _RecommendationCard(rec: rec, onNavigate: onNavigate),
        ];
      }
      return const <Widget>[];
    }
    if (rec != null && rec.kind != RecommendationKind.setupApps) {
      return <Widget>[_RecommendationCard(rec: rec, onNavigate: onNavigate)];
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
          accent: p.success,
          title: 'Protection is active',
          message: 'Your important apps are locked.',
          onTap: _openDetails,
        ),
      ];
    }
    return const <Widget>[];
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
    final HomePalette p = HomePalette.of(context);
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
        ? p.success
        : switch (status.level) {
            SecurityLevel.atRisk => p.warning,
            SecurityLevel.vulnerable => p.danger,
            _ => p.textSecondary,
          };
    final bool motion = !MediaQuery.disableAnimationsOf(context);
    final bool largeText = MediaQuery.textScalerOf(context).scale(14) > 18;
    // One short supporting message: the genuine health copy, with the
    // lengthy no-apps paragraph replaced by the approved short form when
    // (and only when) no app is genuinely selected.
    String displayMessage = status.message;
    final bool userChoiceNoApps =
        noApps && status.message.startsWith('No apps are protected');
    if (userChoiceNoApps) {
      displayMessage = 'No apps are locked yet';
    } else if (status.title == HealthPresentation.attentionTitle &&
        problems.isNotEmpty) {
      // Attention required: show the actual actionable finding itself in
      // concise, understandable language — never the repetitive generic
      // explanation. The complete explanation stays at the existing
      // detail destination; every genuine warning remains visible there.
      displayMessage = HealthPresentation.issue(problems.first).title;
    }
    // The top-issue chip is dropped when the status message already
    // carries the finding (attention) or the state names it (setup /
    // no-apps). Distinct offline findings keep the chip; every complete
    // explanation stays at the protection details screen.
    final bool chipRedundant = userChoiceNoApps ||
        status.title == HealthPresentation.attentionTitle ||
        status.message.startsWith('Setup is not finished');
    final bool showChip = problems.isNotEmpty && !chipRedundant;

    final Widget heroBody = Column(
      key: const Key('home_protection_status'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (checking) ...<Widget>[
          const SizedBox(height: 4),
          Center(
            child: SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: p.textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        Semantics(
          container: true,
          label: 'Protection status: ${displayTitle(status)}',
          child: Row(
            children: <Widget>[
              if (secured) ...<Widget>[
                Icon(
                  Icons.check_circle_rounded,
                  size: 24,
                  color: p.success,
                ),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  displayTitle(status),
                  // One line at normal widths — the heading spans the
                  // full card, never the narrow illustration column.
                  maxLines: largeText ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    // Protection-status role: 24sp, weight 700.
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                    color: p.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        LayoutBuilder(builder: (context, constraints) {
          // Side-by-side wherever the artwork and copy genuinely fit
          // (measured AFTER the card's own padding — a normal 360dp
          // phone qualifies); stack only when text scale or a narrow
          // viewport truly requires it.
          final bool wide = constraints.maxWidth >= 270 && !largeText;
          final Widget messageText = Text(
            displayMessage,
            key: const Key('home_status_message'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            // Supporting messages are always left-aligned, never
            // centered by the switcher's default alignment.
            textAlign: TextAlign.left,
            style: TextStyle(
              // Supporting text: 14sp, weight 400.
              fontSize: 14,
              fontWeight: FontWeight.w400,
              height: 1.4,
              color: p.textSecondary,
            ),
          );
          final Widget message = motion
              ? AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  alignment: Alignment.centerLeft,
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (Widget child, Animation<double> a) =>
                      FadeTransition(opacity: a, child: child),
                  child: KeyedSubtree(
                    key: ValueKey<String>(displayMessage),
                    child: messageText,
                  ),
                )
              : messageText;
          final Widget? issueChip = showChip
              ? Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: tone.withValues(alpha: .14),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: tone.withValues(alpha: .35)),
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
                      color: tone == p.textSecondary ? p.textPrimary : tone,
                    ),
                  ),
                )
              : null;
          final Widget? primary = available && primaryLabel.isNotEmpty
              ? _HomePrimaryButton(
                  label: primaryLabel,
                  chevron: primaryOpensApps,
                  onPressed: primaryOpensApps
                      ? () => onNavigate?.call(1)
                      : onOpenDetails,
                )
              : null;
          final List<Widget> secondaries = <Widget>[
            if (secured)
              _HomeTextAction(
                label: 'View details',
                onPressed: onOpenDetails,
              )
            else if (noApps && report != null)
              _HomeTextAction(
                label: 'Fix protection',
                onPressed: onOpenDetails,
              ),
            if (available)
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
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  foregroundColor: p.textSecondary,
                  // Compact secondary text action — no border or fill;
                  // the primary pill keeps the emphasis (48dp target).
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  textStyle: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600),
                ),
                child: Text(checking ? 'Checking…' : 'Check again'),
              ),
          ];
          final Widget art = _StatusArt(asset: _artPath(status));
          // Main content: supporting message and primary action on the
          // left, premium shield artwork on the right (stacked for
          // accessibility / narrow-viewport reflow).
          final Widget mainContent = wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          message,
                          if (issueChip != null) ...<Widget>[
                            const SizedBox(height: 6),
                            issueChip,
                          ],
                          if (primary != null) ...<Widget>[
                            const SizedBox(height: 6),
                            primary,
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    art,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    message,
                    if (issueChip != null) ...<Widget>[
                      const SizedBox(height: 6),
                      issueChip,
                    ],
                    if (primary != null) ...<Widget>[
                      const SizedBox(height: 6),
                      primary,
                    ],
                    const SizedBox(height: 8),
                    Center(child: art),
                  ],
                );
          if (secondaries.isEmpty) return mainContent;
          // ONE horizontal row of secondary actions spans the full card
          // width below the main content, under a subtle separator —
          // never stacked vertically at normal widths. Wrap reflows for
          // accessibility while every action keeps its 48dp target.
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              mainContent,
              const SizedBox(height: 4),
              Divider(height: 1, thickness: 1, color: p.border),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 4,
                children: secondaries,
              ),
            ],
          );
        }),
      ],
    );

    return Container(
      decoration: BoxDecoration(
        // Restrained charcoal depth (dark) / neutral white (light): the
        // approved card surface falling into the approved background —
        // no saturated navy, no cyan glow.
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[p.card, p.background],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.border),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black
                .withValues(alpha: p.brightness == Brightness.dark ? .25 : .06),
            blurRadius: p.brightness == Brightness.dark ? 16 : 10,
            offset: Offset(0, p.brightness == Brightness.dark ? 4 : 2),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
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

  /// Genuine artwork per state. On and Off share one premium
  /// dimensional sapphire shield family (same geometry, perspective,
  /// material, scale and lighting — generated Home assets); only the
  /// central symbol changes: success check for verified, padlock for
  /// every genuine Protection Off state. Checking / attention / pending
  /// keep their own genuine illustrations.
  static String _artPath(HealthStatusView status) {
    if (status.title == HealthPresentation.secureTitle) {
      return 'assets/home_status/hero_shield_on.png';
    }
    return switch (status.title) {
      HealthPresentation.checkingTitle =>
        'assets/home_status/status_checking.png',
      HealthPresentation.attentionTitle =>
        'assets/home_status/hero_shield_attention.png',
      HealthPresentation.offlineTitle =>
        'assets/home_status/hero_shield_off.png',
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

/// Decorative 3D state illustration (genuine RGBA asset, no background).
class _StatusArt extends StatelessWidget {
  const _StatusArt({required this.asset});
  final String asset;

  @override
  Widget build(BuildContext context) {
    final double dpr = MediaQuery.devicePixelRatioOf(context);
    // ~88dp artwork bounds — keeps the ordinary hero near the
    // approved 180-200dp height without shrinking the shield's
    // presence beside the copy.
    final double size = 88;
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
    final HomePalette p = HomePalette.of(context);
    final ProtectionHealthReport? report = controller?.report;
    final bool largeText = MediaQuery.textScalerOf(context).scale(14) > 18;

    final bool appsKnown =
        appsLoad == ScoreSourceState.loaded && appSummary != null;
    final String appsValue = appsKnown ? (appSummary!.total.toString()) : '—';
    final String rulesValue = ruleCount?.toString() ?? '—';

    // Genuine protection failures only. Advisory findings (battery-
    // saver notes, biometric availability) never change the health
    // state — they are optional limitations surfaced in the Security
    // Center, not protection issues — so this column counts what
    // actually limits protection: a verified zero reads as a green "0",
    // unknown stays "—" (never a fabricated number).
    final List<HealthIssue> failures = report == null
        ? const <HealthIssue>[]
        : report.issues
            .where(
                (HealthIssue i) => i.severity != HealthIssueSeverity.advisory)
            .toList();
    final String issuesValue;
    final String issuesLabel;
    final Color issuesColor;
    if (report == null) {
      issuesValue = '—';
      issuesLabel = 'Issues';
      issuesColor = p.textSecondary;
    } else if (failures.isEmpty) {
      issuesValue = '0';
      issuesLabel = 'Issues';
      issuesColor = p.success;
    } else {
      issuesValue = failures.length.toString();
      issuesLabel = failures.length == 1 ? 'Issue' : 'Issues';
      issuesColor = p.warning;
    }

    final List<Widget> cells = <Widget>[
      _StatCell(
        key: const Key('home_selected_apps_count'),
        icon: Icons.grid_view_rounded,
        iconColor: p.primary,
        value: appsValue,
        label: 'Apps selected',
        valueColor: appsKnown ? p.textPrimary : p.textSecondary,
      ),
      _StatCell(
        key: const Key('home_rules_count'),
        icon: Icons.layers_rounded,
        iconColor: p.primary,
        value: rulesValue,
        label: 'Saved rules',
        valueColor: ruleCount != null ? p.textPrimary : p.textSecondary,
      ),
      _StatCell(
        key: const Key('home_health_issue_count'),
        icon: Icons.shield_rounded,
        iconColor: report == null ? p.textSecondary : issuesColor,
        value: issuesValue,
        label: issuesLabel,
        valueColor: report == null ? p.textSecondary : issuesColor,
      ),
    ];

    return LayoutBuilder(builder: (context, constraints) {
      // The card's horizontal padding applies to BOTH layouts, so the
      // decision uses the ACTUAL width available to the three cells
      // after all padding (page gutters 16+16, card padding 8+8). Three
      // columns stay horizontal while each cell keeps ≥~81dp of content
      // (inner ≥ 280): 360dp → 312dp inner and 390dp → 342dp inner are
      // BOTH horizontal at normal text sizes; a 320dp viewport (272dp
      // inner) and accessibility scaling stack.
      const double cardPadX = 8;
      final double inner = constraints.maxWidth - cardPadX * 2;
      final bool rowLayout = !largeText && inner >= 280;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: cardPadX, vertical: 12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[p.card, p.background],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.border),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(
                  alpha: p.brightness == Brightness.dark ? .20 : .05),
              blurRadius: p.brightness == Brightness.dark ? 12 : 8,
              offset: Offset(0, p.brightness == Brightness.dark ? 3 : 2),
            ),
          ],
        ),
        child: rowLayout
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(child: cells[0]),
                  _separator(p),
                  Expanded(child: cells[1]),
                  _separator(p),
                  Expanded(child: cells[2]),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  cells[0],
                  _hSeparator(p),
                  cells[1],
                  _hSeparator(p),
                  cells[2],
                ],
              ),
      );
    });
  }

  static Widget _separator(HomePalette p) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 8),
        child: Container(
          width: 1,
          height: 44,
          color: p.border,
        ),
      );

  static Widget _hSeparator(HomePalette p) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Container(
          height: 1,
          color: p.border,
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
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final HomePalette p = HomePalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 20, color: iconColor),
          const SizedBox(height: 6),
          // Fixed-height value band: 24sp numbers and the 16sp status
          // text share one row, so all three columns align exactly.
          SizedBox(
            height: 28,
            child: Center(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.fade,
                textAlign: TextAlign.center,
                style: TextStyle(
                  // Statistics number: 24sp, weight 700.
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: valueColor,
                  height: 1.1,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            // Complete labels: wrap to a second line instead of ellipsis.
            maxLines: 2,
            softWrap: true,
            style: TextStyle(
              // Statistics label: 13sp, weight 500.
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.25,
              color: p.textSecondary,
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
    final HomePalette p = HomePalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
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
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        message,
                        maxLines: 2,
                        softWrap: true,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w400,
                          height: 1.3,
                          color: p.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right,
                  size: 22,
                  color: p.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Genuine recommendation row — concise everyday wording for Home; the
/// full recommendation rationale and every action stay in the Security
/// Center (this row's destination).
class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({required this.rec, required this.onNavigate});

  final SecurityCenterRecommendation rec;
  final ValueChanged<int>? onNavigate;

  static String _firstSentence(String reason) {
    final String first = reason.split('. ').first;
    return first.endsWith('.') ? first : '$first.';
  }

  @override
  Widget build(BuildContext context) {
    final HomePalette p = HomePalette.of(context);
    final (String title, String message) = switch (rec.kind) {
      RecommendationKind.levels => (
          'Improve protection',
          rec.levels.length == 1
              ? 'Review protection for 1 app'
              : 'Review protection for ${rec.levels.length} apps',
        ),
      RecommendationKind.relock => (
          'Improve protection',
          (rec.relock?.affectedApps ?? 1) == 1
              ? 'Review protection for 1 app'
              : 'Review protection for ${rec.relock?.affectedApps ?? 1} apps',
        ),
      RecommendationKind.health => ('Improve protection', rec.title),
      _ => (rec.title, _firstSentence(rec.reason)),
    };
    return _StatusRow(
      key: const Key('home_recommendation'),
      icon: Icons.lightbulb_rounded,
      accent: p.primary,
      title: title,
      message: message,
      onTap: () => onNavigate?.call(3),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.asset,
    required this.label,
    required this.onTap,
  });
  final String asset;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final HomePalette p = HomePalette.of(context);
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
              color: p.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                _HomeIconTile(
                  asset: asset,
                  accent: p.primary,
                  size: 44,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    softWrap: true,
                    style: TextStyle(
                      // Quick Action title: 15sp, weight 600.
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                      color: p.textPrimary,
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
/// white label with an optional trailing chevron. The gradient uses the
/// deep brand-compatible sapphire stops so white text stays ≥4.5:1
/// across the ENTIRE gradient (`#3978F5` alone is only ≈4.05:1).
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
    // No palette resolution needed here: the filled button uses the
    // theme-independent deep sapphire stops (HomePalette.buttonFill /
    // buttonFillDeep) so white text keeps ≥4.5:1 in every theme.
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
                colors: <Color>[
                  HomePalette.buttonFill,
                  HomePalette.buttonFillDeep,
                ],
              ),
              borderRadius: BorderRadius.circular(14),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: HomePalette.buttonFill.withValues(alpha: .28),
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

/// Compact secondary text action (Home only): ≥48dp touch target, no
/// border or fill — the primary pill keeps the emphasis; 13sp w600 in
/// the secondary ink of the active palette variant.
class _HomeTextAction extends StatelessWidget {
  const _HomeTextAction({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final HomePalette p = HomePalette.of(context);
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onPressed,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            // Centered so Fix protection / View details share the same
            // text baseline as the Check again TextButton in the row
            // (48dp touch target preserved).
            alignment: Alignment.centerLeft,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.2,
                color: p.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dimensional Sapphire icon container (Home only): rounded square with
/// a restrained sapphire tint, hairline and a subtle shadow — the
/// reference's icon treatment without legacy cyan glow. The tint is
/// brand-accent based and works on both palette variants.
class _HomeIconTile extends StatelessWidget {
  const _HomeIconTile({
    this.icon,
    this.asset,
    required this.accent,
    required this.size,
  });

  final IconData? icon;
  final String? asset;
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
              accent.withValues(alpha: .16),
              accent.withValues(alpha: .06),
            ],
          ),
          borderRadius: BorderRadius.circular(size * .30),
          border: Border.all(color: accent.withValues(alpha: .28)),
          // Restrained depth — no heavy blue glow around the tile.
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: accent.withValues(alpha: .10),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: asset != null
            ? Image.asset(
                asset!,
                width: size * .62,
                height: size * .62,
                fit: BoxFit.contain,
                gaplessPlayback: true,
              )
            : Icon(icon!, size: size * .64, color: accent),
      ),
    );
  }
}
