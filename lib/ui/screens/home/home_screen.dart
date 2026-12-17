import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../app/app_container.dart';
import '../../../data/models/app_security_level.dart';
import '../../../data/models/protected_app.dart';
import '../../../data/repositories/installed_apps_repository.dart';
import '../../../rules/smart_rule.dart';
import '../../../utilities/result.dart';
import '../../../app/developer_tools_gate.dart';
import '../../../app/router.dart';
import '../../../design_system/design_system.dart';
import '../../../design_system/security/app_level_colors.dart';
import '../../../protection/health/protection_health_engine.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/premium_icon_tile.dart';
import '../health/health_presentation.dart';
import '../health/health_resume_trigger.dart';
import '../health/protection_health_controller.dart';
import '../security/security_center_recommendations.dart';
import '../security/security_center_summary.dart';
import '../security/security_score.dart';

/// Home tab — premium dashboard: branded header, protection-status hero,
/// unified statistics, protected-app summary, quick actions and (genuine)
/// recommendations, above the shell's five-tab bottom navigation.
///
/// Phase 3B (presentation-only): implements the approved Phase 3A.1
/// design. Every displayed value comes from the existing legitimate state
/// (health monitor, protected-apps repository, smart-rule repository, the
/// Security Center's own recommendation assessment). Nothing is
/// illustrative, nothing is hardcoded, and unknown values stay unknown.
///
/// Phase 7 / M2: the status hero is driven by the shared Protection Health
/// monitor. Health is refreshed (one coalesced probe) when Home first
/// appears, when the Home tab becomes visible again, when the details
/// screen closes, and on "Check again". Phase 7 / M3: also when the app
/// returns to the foreground while Home is visible. There is no polling.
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
  /// the level summary and icon strip), the smart-rule count, the re-lock
  /// grace and the dismissed-suggestion set (all read-only). Failures
  /// remain unknown — never zero — and a generation guard prevents an
  /// older read replacing a newer one.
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
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final DsPalette palette = context.dsColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          // Approved Stage-2 identity: midnight-navy surfaces (dark) and
          // the cool icy-white counterpart (light) — no legacy teal.
          colors: dark
              ? const <Color>[Color(0xFF061638), Color(0xFF030D27)]
              : const <Color>[Color(0xFFF2F6FC), Color(0xFFECEFF8)],
        ),
      ),
      child: SafeArea(
        child: ListView(
          key: const Key('home_dashboard_scroll'),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: <Widget>[
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _header(dark, palette),
                    const SizedBox(height: 16),
                    // 1-2. Compact side-by-side protection-status hero with
                    // its genuine primary/secondary actions, then the
                    // unified three-column statistics panel (sibling).
                    _ProtectionStatusCard(
                      controller: _health,
                      onOpenDetails: _openDetails,
                      appSummary: _levelSummary,
                      appsLoad: _appsLoad,
                      ruleCount: _ruleCount,
                      onRefreshSummary: _refreshSummary,
                    ),
                    const SizedBox(height: 16),
                    // 5. Selected-app summary with real installed icons.
                    _protectedAppsSection(onNavigate),
                    // 6. Protection-level breakdown (genuine saved levels).
                    ..._levelsSection(),
                    // 7. Compact Quick Actions (Lock / Rules / Security /
                    // Settings) with the preserved navigation callbacks.
                    Text(HomeScreen.phaseLabel,
                        style: TextStyle(
                            // Section-heading role: 17-18sp, weight 600.
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            height: 1.25,
                            color: palette.textPrimary)),
                    const SizedBox(height: 12),
                    _quickActions(onNavigate),
                    // 8. Genuine recommendation from Security Center only.
                    ..._recommendationSection(onNavigate),
                    // 9. Developer diagnostics — gated exactly as before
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

  /// Compact branded header — established launcher mark + product name.
  /// No status pill, no concept-preview copy (the shell's Home AppBar is
  /// gone; this row is the Home title).
  Widget _header(bool dark, DsPalette palette) => Semantics(
        container: true,
        header: true,
        label: 'Smart App Lock home',
        child: Row(
          children: <Widget>[
            ExcludeSemantics(
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: dark
                        ? const <Color>[
                            PremiumTokens.primaryLight,
                            PremiumTokens.primary,
                          ]
                        : const <Color>[
                            PremiumTokens.primary,
                            Color(0xFF0A2FA8),
                          ],
                  ),
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: PremiumTokens.primary.withValues(alpha: .30),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: OverflowBox(
                    maxWidth: 76,
                    maxHeight: 76,
                    child: Transform.translate(
                      // The glyph sits ~2px above the canvas centre.
                      offset: const Offset(0, 2),
                      child: Image.asset(
                        'assets/branding/launcher_foreground.png',
                        width: 76,
                        height: 76,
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
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
              ),
            ),
          ],
        ),
      );

  /// Approved concept: four compact quick actions in one row on normal
  /// widths, two columns on narrow or enlarged-text layouts (each tile
  /// keeps its destination, key and ≥48dp target); the Smart Rules tile
  /// uses the preserved scheduling symbol. One uniform premium icon
  /// family — no legacy multicolour accents.
  Widget _quickActions(ValueChanged<int>? onNavigate) {
    return LayoutBuilder(builder: (context, constraints) {
      final bool largeText = MediaQuery.textScalerOf(context).scale(14) > 18;
      final double available = constraints.maxWidth;
      final int columns = largeText
          ? (available >= 240 ? 2 : 1)
          : available >= 280
              ? 4
              : available >= 180
                  ? 2
                  : 1;
      const double gap = 10;
      final double width = (available - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: <Widget>[
          SizedBox(
            width: width,
            child: _QuickTile(
              key: const Key('quick_access_apps'),
              icon: Icons.lock_rounded,
              label: 'Lock Apps',
              onTap: () => onNavigate?.call(1),
            ),
          ),
          SizedBox(
            width: width,
            child: _QuickTile(
              key: const Key('quick_access_smart'),
              icon: Icons.schedule_rounded,
              label: 'Smart Rules',
              onTap: () => onNavigate?.call(2),
            ),
          ),
          SizedBox(
            width: width,
            child: _QuickTile(
              key: const Key('quick_access_security'),
              icon: Icons.shield_rounded,
              label: 'Security Center',
              onTap: () => onNavigate?.call(3),
            ),
          ),
          SizedBox(
            width: width,
            child: _QuickTile(
              key: const Key('quick_access_settings'),
              icon: Icons.settings_rounded,
              label: 'Settings',
              onTap: () => onNavigate?.call(4),
            ),
          ),
        ],
      );
    });
  }

  /// Protected-apps section: header (genuine selected count) plus the
  /// right state — loading skeleton, failure, empty or the real summary.
  Widget _protectedAppsSection(ValueChanged<int>? onNavigate) {
    final AppContainer? container = _container;
    final DsPalette palette = context.dsColors;
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final bool summaryReady =
        _appsLoad == ScoreSourceState.loaded && _levelSummary != null;
    // Approved concept header: "Selected apps" + genuine count pill +
    // "Manage apps ›" action (same navigation callback as before).
    final Widget header = PremiumSectionHeader(
      title: 'Selected apps',
      padding: const EdgeInsets.only(bottom: 10),
      trailing: summaryReady
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  key: const Key('home_apps_selected_label'),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: (dark
                            ? PremiumTokens.primaryLight
                            : PremiumTokens.primary)
                        .withValues(alpha: .14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${_levelSummary!.total} selected',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: dark
                              ? PremiumTokens.primaryLight
                              : PremiumTokens.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                  ),
                ),
                if (!(_levelSummary!.isEmpty)) ...<Widget>[
                  const SizedBox(width: 4),
                  TextButton(
                    key: const Key('home_manage_apps'),
                    onPressed: () => onNavigate?.call(1),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      foregroundColor: dark
                          ? PremiumTokens.primaryLight
                          : PremiumTokens.primary,
                      textStyle: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text('Manage apps'),
                        Icon(Icons.chevron_right, size: 18),
                      ],
                    ),
                  ),
                ],
              ],
            )
          : null,
    );

    final Widget body = switch (_appsLoad) {
      ScoreSourceState.loading => _appsSkeleton(dark, palette),
      ScoreSourceState.failed => _appsNotice(
          dark,
          palette,
          text: container == null
              ? 'Protected apps are unavailable right now.'
              : 'Protected apps could not be loaded right now.',
        ),
      ScoreSourceState.loaded => _levelSummary == null || _levelSummary!.isEmpty
          ? _appsEmpty(dark, palette, onNavigate)
          : _ProtectedAppsCard(
              summary: _levelSummary!,
              apps: _stripApps(),
              repository: container!.installedApps,
            ),
    };

    return Column(
      key: const Key('home_protected_apps'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[header, body],
    );
  }

  Widget _appsSkeleton(bool dark, DsPalette palette) => Container(
        key: const Key('home_apps_loading'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: dark ? PremiumTokens.card : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: dark ? PremiumTokens.border : palette.border,
          ),
        ),
        child: Row(
          children: <Widget>[
            for (int i = 0; i < 3; i++) ...<Widget>[
              if (i > 0) const SizedBox(width: 10),
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: (dark ? PremiumTokens.border : palette.surfaceElevated)
                      .withValues(alpha: .5),
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ],
            const SizedBox(width: 14),
            Expanded(
              child: Container(
                height: 12,
                decoration: BoxDecoration(
                  color: (dark ? PremiumTokens.border : palette.surfaceElevated)
                      .withValues(alpha: .5),
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
          ],
        ),
      );

  Widget _appsNotice(bool dark, DsPalette palette, {required String text}) =>
      Container(
        key: const Key('home_apps_failed'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: dark ? PremiumTokens.card : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: dark ? PremiumTokens.border : palette.border,
          ),
        ),
        child: Text(
          text,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: palette.textSecondary,
              ),
        ),
      );

  Widget _appsEmpty(
    bool dark,
    DsPalette palette,
    ValueChanged<int>? onNavigate,
  ) =>
      Container(
        key: const Key('home_apps_empty'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: dark ? PremiumTokens.card : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: dark ? PremiumTokens.border : palette.border,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'No apps are protected yet.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: palette.textSecondary,
                  ),
            ),
            const SizedBox(height: 8),
            DsButton(
              key: const Key('home_choose_apps'),
              size: DsButtonSize.large,
              label: 'Choose apps',
              variant: DsButtonVariant.outline,
              onPressed: () => onNavigate?.call(1),
            ),
          ],
        ),
      );

  /// The icon strip mirrors [ProtectedAppsSummary]'s counting rules: one
  /// app per package, first record wins, blank package names ignored — so
  /// the strip, the selected count and the level counts always agree.
  List<ProtectedApp> _stripApps() {
    final Set<String> seen = <String>{};
    final List<ProtectedApp> strip = <ProtectedApp>[];
    for (final ProtectedApp app in _protectedApps) {
      final String pkg = app.packageName.trim();
      if (pkg.isEmpty || !seen.add(pkg)) continue;
      strip.add(app);
    }
    return strip;
  }

  /// Approved concept section 6: the protection-level breakdown as
  /// concept chips (Standard / Sensitive / Critical) using the genuine
  /// saved-level counts and the Stage-1 [AppLevelColors] mapping. Hidden
  /// while loading or when no app is selected (the empty state already
  /// speaks for itself — no redundant cards).
  List<Widget> _levelsSection() {
    final ProtectedAppsSummary? summary = _levelSummary;
    if (_appsLoad != ScoreSourceState.loaded ||
        summary == null ||
        summary.isEmpty) {
      return const <Widget>[];
    }
    final Brightness brightness = Theme.of(context).brightness;
    int countOf(AppSecurityLevel level) => level == AppSecurityLevel.standard
        ? summary.standard
        : level == AppSecurityLevel.sensitive
            ? summary.sensitive
            : summary.critical;
    return <Widget>[
      const SizedBox(height: 16),
      const PremiumSectionHeader(title: 'Protection levels'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: <Widget>[
          for (final AppSecurityLevel level in AppSecurityLevel.values)
            StatusChip(
              label: '${level.label} ${countOf(level)}',
              color: AppLevelColors.ink(level, brightness),
            ),
        ],
      ),
      if (summary.heldStricter > 0) ...<Widget>[
        const SizedBox(height: 8),
        Text(
          '${summary.heldStricter} held to stricter native levels',
          key: const Key('home_held_stricter'),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: context.dsColors.textSecondary,
                fontSize: 12.5,
              ),
        ),
      ],
    ];
  }

  /// Genuine recommendations only — first item of the Security Center's
  /// assessment, or nothing at all.
  List<Widget> _recommendationSection(ValueChanged<int>? onNavigate) {
    final SecurityCenterRecommendation? rec = _topRecommendation(_health);
    if (rec == null) return const <Widget>[];
    return <Widget>[
      const SizedBox(height: 16),
      const PremiumSectionHeader(title: 'Recommendation'),
      _RecommendationCard(rec: rec, onNavigate: onNavigate),
      const SizedBox(height: 16),
    ];
  }
}

/// A visual summary of the existing health presentation; no new classifier.
class _ProtectionStatusCard extends StatelessWidget {
  const _ProtectionStatusCard({
    required this.controller,
    required this.onOpenDetails,
    required this.appSummary,
    required this.appsLoad,
    required this.ruleCount,
    required this.onRefreshSummary,
  });

  final Future<void> Function() onRefreshSummary;
  final ProtectedAppsSummary? appSummary;
  final ScoreSourceState appsLoad;
  final int? ruleCount;
  final ProtectionHealthController? controller;
  final VoidCallback onOpenDetails;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DsPalette palette = context.dsColors;
    final bool dark = theme.brightness == Brightness.dark;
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
    final String? actionLabel = !available
        ? null
        : report == null
            ? 'View details'
            : report.state == ProtectionHealthState.secure
                ? 'View details'
                : 'Fix protection';
    // Genuine tone: the secured state reads in the brand cyan; every other
    // state uses the semantic tone of its SecurityLevel.
    final Color color = status.level == SecurityLevel.secured
        ? (dark ? PremiumTokens.cyanAccent : PremiumTokens.primary)
        : status.level.tone.colorOf(palette);
    final bool motion = !MediaQuery.disableAnimationsOf(context);

    final Widget heroBody = Column(
      key: const Key('home_protection_status'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text('PROTECTION STATUS',
            style: theme.textTheme.labelMedium?.copyWith(
              color: palette.textSecondary,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            )),
        if (checking) ...<Widget>[
          const SizedBox(height: 8),
          const Center(
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ],
        const SizedBox(height: 10),
        Semantics(
          container: true,
          label: 'Protection status: ${status.title}',
          child: LayoutBuilder(builder: (context, constraints) {
            // Compact side-by-side organization wherever the artwork and
            // copy genuinely fit (measured AFTER the card's own padding —
            // a normal 360dp phone qualifies); stack only when text scale
            // or a narrow viewport truly requires it.
            final bool largeText =
                MediaQuery.textScalerOf(context).scale(14) > 18;
            final bool wide = constraints.maxWidth >= 270 && !largeText;
            final Widget textCol = _StatusCopy(
              status: status,
              color: color,
              problems: problems,
              motion: motion,
            );
            final Widget art = _StatusArt(asset: _artPath(status));
            if (wide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(child: textCol),
                  const SizedBox(width: 12),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: art,
                  ),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(child: art),
                const SizedBox(height: 8),
                textCol,
              ],
            );
          }),
        ),
        if (available)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Wrap(
              alignment: WrapAlignment.start,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 8,
              children: <Widget>[
                if (actionLabel != null)
                  DsButton(
                    size: DsButtonSize.large,
                    label: actionLabel,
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
                    // Approved concept: the secondary action reads as a
                    // neutral outlined pill (icy ink on navy, navy ink on
                    // white) — the primary stays the filled blue DsButton.
                    foregroundColor: palette.textPrimary,
                    side: BorderSide(
                      color: palette.textPrimary.withValues(alpha: .45),
                      width: 1.5,
                    ),
                    // Premium rounded-rectangle secondary button (r10) —
                    // not a full stadium pill.
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Premium hero surface: approved identity gradient (card ->
        // surface depth) with restrained shadow; light stays icy-flat.
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: dark
                  ? const <Color>[PremiumTokens.card, PremiumTokens.surface]
                  : const <Color>[Colors.white, Color(0xFFF2F6FC)],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: dark ? PremiumTokens.border : palette.border,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? .22 : .05),
                blurRadius: dark ? 18 : 10,
                offset: Offset(0, dark ? 6 : 2),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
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
        ),
        const SizedBox(height: 14),
        _StatsPanel(
          report: report,
          appSummary: appSummary,
          appsLoad: appsLoad,
          ruleCount: ruleCount,
        ),
      ],
    );
  }

  static String _artPath(HealthStatusView status) {
    if (status.level == SecurityLevel.secured) {
      return 'assets/home_status/hero_secure.png';
    }
    return switch (status.title) {
      HealthPresentation.checkingTitle =>
        'assets/home_status/status_checking.png',
      HealthPresentation.attentionTitle =>
        'assets/home_status/status_attention.png',
      HealthPresentation.offlineTitle =>
        status.level == SecurityLevel.vulnerable
            ? 'assets/home_status/status_offline.png'
            : 'assets/home_status/status_pending.png',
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
    required this.color,
    required this.problems,
    required this.motion,
  });

  final HealthStatusView status;
  final Color color;
  final List<HealthIssue> problems;
  final bool motion;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DsPalette palette = context.dsColors;
    final Widget column = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          status.title,
          style: theme.textTheme.headlineSmall?.copyWith(
            // Hero-heading role: 22-26sp, weight 600-700.
            fontSize: 26,
            fontWeight: FontWeight.w700,
            height: 1.15,
            letterSpacing: -.3,
            // Approved concept: the state title is always icy-white; the
            // semantic tone is carried by the artwork and the issue chip.
            color: palette.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          status.message,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: palette.textSecondary,
            height: 1.4,
            fontSize: 14.5,
          ),
        ),
        if (problems.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: .10),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withValues(alpha: .26)),
            ),
            child: Text(
              problems.length == 1
                  ? HealthPresentation.issue(problems.first).title
                  : '${HealthPresentation.issue(problems.first).title} '
                      '(+${problems.length - 1} more)',
              key: const Key('home_top_issue'),
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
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
    final double size = 112;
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
    required this.report,
    required this.appSummary,
    required this.appsLoad,
    required this.ruleCount,
  });

  final ProtectionHealthReport? report;
  final ProtectedAppsSummary? appSummary;
  final ScoreSourceState appsLoad;
  final int? ruleCount;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DsPalette palette = context.dsColors;
    final bool dark = theme.brightness == Brightness.dark;
    final bool largeText = MediaQuery.textScalerOf(context).scale(14) > 18;

    final String appsValue = appsLoad == ScoreSourceState.loaded
        ? (appSummary?.total.toString() ?? '—')
        : '—';
    final String rulesValue = ruleCount?.toString() ?? '—';
    final String healthValue =
        report == null ? '—' : report!.issues.length.toString();

    return LayoutBuilder(builder: (context, constraints) {
      final bool rowLayout = constraints.maxWidth >= 300 && !largeText;
      // Concept: genuine values read in icy-white; unknown ("—") stays
      // muted so it never masquerades as a real zero.
      final bool appsKnown =
          appsLoad == ScoreSourceState.loaded && appSummary != null;
      final List<Widget> cells = <Widget>[
        _StatCell(
          key: const Key('home_selected_apps_count'),
          value: appsValue,
          label: 'Apps selected',
          valueColor: appsKnown ? palette.textPrimary : palette.textSecondary,
        ),
        _StatCell(
          key: const Key('home_rules_count'),
          value: rulesValue,
          label: 'Saved rules',
          valueColor:
              ruleCount != null ? palette.textPrimary : palette.textSecondary,
        ),
        _StatCell(
          key: const Key('home_health_issue_count'),
          value: healthValue,
          label: 'Health findings',
          valueColor:
              report == null ? palette.textSecondary : palette.textPrimary,
        ),
      ];
      final Widget panel = Container(
        padding: EdgeInsets.symmetric(
          horizontal: rowLayout ? 6 : 14,
          vertical: 12,
        ),
        decoration: BoxDecoration(
          // Same approved identity gradient as the hero surface.
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: dark
                ? const <Color>[PremiumTokens.card, PremiumTokens.surface]
                : const <Color>[Colors.white, Color(0xFFF2F6FC)],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: dark ? PremiumTokens.border : palette.border,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? .16 : .04),
              blurRadius: dark ? 14 : 8,
              offset: Offset(0, dark ? 4 : 2),
            ),
          ],
        ),
        child: rowLayout
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(child: cells[0]),
                  _separator(dark, palette),
                  Expanded(child: cells[1]),
                  _separator(dark, palette),
                  Expanded(child: cells[2]),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  cells[0],
                  _hSeparator(dark, palette),
                  cells[1],
                  _hSeparator(dark, palette),
                  cells[2],
                ],
              ),
      );
      return panel;
    });
  }

  static Widget _separator(bool dark, DsPalette palette) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 6),
        child: Container(
          width: 1,
          height: 44,
          color: (dark ? PremiumTokens.border : palette.border)
              .withValues(alpha: .8),
        ),
      );

  static Widget _hSeparator(bool dark, DsPalette palette) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Container(
          height: 1,
          color: (dark ? PremiumTokens.border : palette.border)
              .withValues(alpha: .8),
        ),
      );
}

class _StatCell extends StatelessWidget {
  const _StatCell({
    super.key,
    required this.value,
    required this.label,
    required this.valueColor,
  });

  final String value;
  final String label;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.fade,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
              fontSize: 26,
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
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.textTheme.bodyMedium?.color?.withValues(alpha: .8),
              fontWeight: FontWeight.w500,
              fontSize: 13,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact protected-app summary: real installed-app icons, accurate
/// overflow, an accessible Manage apps action and the security-level
/// breakdown (presentation colours only — see [AppLevelColors]).
class _ProtectedAppsCard extends StatelessWidget {
  const _ProtectedAppsCard({
    required this.summary,
    required this.apps,
    required this.repository,
  });

  final ProtectedAppsSummary summary;
  final List<ProtectedApp> apps;
  final InstalledAppsRepository repository;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DsPalette palette = context.dsColors;
    final bool dark = theme.brightness == Brightness.dark;
    final int total = summary.total;
    final int shown = total > 4 ? 4 : total;
    final int overflow = total - shown;

    final List<Widget> icons = <Widget>[
      for (int i = 0; i < shown; i++)
        Padding(
          padding: const EdgeInsets.only(right: 8, bottom: 8),
          child: SizedBox(
            width: 56,
            child: Semantics(
              label: apps[i].label.trim().isEmpty
                  ? apps[i].packageName
                  : apps[i].label,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: AppIcon(
                      packageName: apps[i].packageName,
                      repository: repository,
                      size: 44,
                    ),
                  ),
                  const SizedBox(height: 4),
                  // Approved concept: the genuine selected-app name sits
                  // directly beneath its installed-app icon.
                  Text(
                    apps[i].label.trim().isEmpty
                        ? apps[i].packageName
                        : apps[i].label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      height: 1.2,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      if (overflow > 0)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Container(
            key: const Key('home_apps_overflow'),
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: dark ? PremiumTokens.surface : palette.surfaceElevated,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: dark ? PremiumTokens.border : palette.border,
              ),
            ),
            child: Text(
              '+$overflow',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: palette.textSecondary,
              ),
            ),
          ),
        ),
    ];

    final Widget strip = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: icons,
    );

    // Approved concept: this card is purely the genuine icon strip with
    // its overflow tile; the count pill, the Manage action and the level
    // breakdown live in their own sections above/below.
    return Container(
      decoration: BoxDecoration(
        color: dark ? PremiumTokens.card : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: dark ? PremiumTokens.border : palette.border,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? .16 : .04),
            blurRadius: dark ? 14 : 8,
            offset: Offset(0, dark ? 4 : 2),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: strip,
    );
  }
}

/// Genuine recommendation card — the Security Center's first item, same
/// wording; the action opens the Security tab where it is handled.
class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({required this.rec, required this.onNavigate});

  final SecurityCenterRecommendation rec;
  final ValueChanged<int>? onNavigate;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DsPalette palette = context.dsColors;
    final bool dark = theme.brightness == Brightness.dark;
    final Color accent =
        dark ? PremiumTokens.primaryLight : PremiumTokens.primary;
    // Approved concept: one genuine recommendation row — blue icon tile,
    // title + reason, trailing chevron; the whole row opens the Security
    // tab where the recommendation is handled (same callback as before).
    return Container(
      key: const Key('home_recommendation'),
      decoration: BoxDecoration(
        color: dark ? PremiumTokens.card : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: dark ? PremiumTokens.border : palette.border,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? .16 : .04),
            blurRadius: dark ? 14 : 8,
            offset: Offset(0, dark ? 4 : 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => onNavigate?.call(3),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                PremiumIconTile(
                  icon: Icons.lightbulb_outline_rounded,
                  size: 46,
                  accent: accent,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        rec.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          fontSize: 15.5,
                          color: palette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        rec.reason,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: palette.textSecondary,
                          height: 1.35,
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right,
                  color: palette.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool dark = theme.brightness == Brightness.dark;
    final DsPalette palette = context.dsColors;
    // One uniform premium icon family: the electric-blue tile in both
    // themes (legacy multicolour accents removed for Stage 2).
    final Color accent =
        dark ? PremiumTokens.primaryLight : PremiumTokens.primary;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 76),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            decoration: BoxDecoration(
              color: dark ? PremiumTokens.card : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: dark ? PremiumTokens.border : palette.border,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                PremiumIconTile(icon: icon, size: 40, accent: accent),
                const SizedBox(height: 8),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    height: 1.2,
                    color: palette.textPrimary,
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
