import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../app/app_container.dart';
import '../../../rules/smart_rule.dart';
import '../../../app/developer_tools_gate.dart';
import '../../../app/router.dart';
import '../../../design_system/design_system.dart';
import '../../../protection/health/protection_health_engine.dart';
import '../health/health_presentation.dart';
import '../health/health_resume_trigger.dart';
import '../health/protection_health_controller.dart';

/// Home tab — welcome header, protection status, and quick access to the
/// other four sections. Built entirely on the design system.
///
/// Phase 7 / M2: the status card is driven by the shared Phase 7 / M1
/// Protection Health monitor. Health is refreshed (one coalesced probe)
/// when Home first appears, when the Home tab becomes visible again, when
/// the details screen closes, and on "Check again". Phase 7 / M3: also when
/// the app returns to the foreground (for example from Android Settings)
/// while Home is the visible screen. There is no polling.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.onNavigate, this.isActive = true});

  /// Tab-switch callback provided by the shell so the quick-access tiles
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
  int? _appCount;
  int? _ruleCount;
  int _summaryGeneration = 0;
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

  // Read-only configuration counts: failures remain unknown, never zero.
  // A generation guard prevents an older read replacing a newer one.
  Future<void> _refreshSummary() async {
    final int generation = ++_summaryGeneration;
    _appCount = null;
    _ruleCount = null;
    if (mounted) setState(() {});
    final AppContainer? container = _container;
    if (container == null) return;
    Future<int?> readApps() async {
      try {
        return (await container.protectedApps.count()).valueOrNull;
      } catch (_) {
        return null;
      }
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

    final List<int?> counts =
        await Future.wait(<Future<int?>>[readApps(), readRules()]);
    if (!mounted || generation != _summaryGeneration) return;
    setState(() {
      _appCount = counts[0];
      _ruleCount = counts[1];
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

  @override
  Widget build(BuildContext context) {
    final ValueChanged<int>? onNavigate = widget.onNavigate;
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const <Color>[Color(0xFF0B2234), Color(0xFF071222)]
              : const <Color>[Color(0xFFF2F8FA), Color(0xFFF3F5FB)],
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
                    _ProtectionStatusCard(
                      controller: _health,
                      onOpenDetails: _openDetails,
                      appCount: _appCount,
                      ruleCount: _ruleCount,
                      onRefreshSummary: _refreshSummary,
                    ),
                    const SizedBox(height: 20),
                    Text(HomeScreen.phaseLabel,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            )),
                    const SizedBox(height: 14),
                    LayoutBuilder(builder: (context, constraints) {
                      // Four compact actions on a normal phone; two columns
                      // at narrow widths or enlarged text. No fixed heights.
                      final bool compact = constraints.maxWidth < 340 ||
                          MediaQuery.textScalerOf(context).scale(14) > 18;
                      final int columns = compact ? 2 : 4;
                      const double gap = 10;
                      final double width =
                          (constraints.maxWidth - gap * (columns - 1)) /
                              columns;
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
                              accent: const Color(0xFF26D8C2),
                              onTap: () => onNavigate?.call(1),
                            ),
                          ),
                          SizedBox(
                            width: width,
                            child: _QuickTile(
                              key: const Key('quick_access_smart'),
                              icon: Icons.settings_suggest_rounded,
                              label: 'Smart Rules',
                              accent: const Color(0xFFB388FF),
                              onTap: () => onNavigate?.call(2),
                            ),
                          ),
                          SizedBox(
                            width: width,
                            child: _QuickTile(
                              key: const Key('quick_access_security'),
                              icon: Icons.shield_rounded,
                              label: 'Security Center',
                              accent: const Color(0xFF57B6F1),
                              onTap: () => onNavigate?.call(3),
                            ),
                          ),
                          SizedBox(
                            width: width,
                            child: _QuickTile(
                              key: const Key('quick_access_settings'),
                              icon: Icons.settings_rounded,
                              label: 'Settings',
                              accent: const Color(0xFFFFC561),
                              onTap: () => onNavigate?.call(4),
                            ),
                          ),
                        ],
                      );
                    }),
                    // The developer entry remains gated exactly as before.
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
}

/// A visual summary of the existing health presentation; no new classifier.
class _ProtectionStatusCard extends StatelessWidget {
  const _ProtectionStatusCard({
    required this.controller,
    required this.onOpenDetails,
    required this.appCount,
    required this.ruleCount,
    required this.onRefreshSummary,
  });

  final Future<void> Function() onRefreshSummary;
  final int? appCount;
  final int? ruleCount;
  final ProtectionHealthController? controller;
  final VoidCallback onOpenDetails;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DsPalette palette = context.dsColors;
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
    final Color color = status.level == SecurityLevel.secured
        ? palette.primary
        : status.level.tone.colorOf(palette);
    final IconData icon = switch (status.level) {
      SecurityLevel.secured => Icons.verified_user_rounded,
      SecurityLevel.atRisk => Icons.gpp_maybe_rounded,
      SecurityLevel.vulnerable => Icons.gpp_bad_rounded,
      SecurityLevel.notSet => Icons.shield_outlined,
    };

    return Column(
      key: const Key('home_protection_status'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text('PROTECTION STATUS',
            textAlign: TextAlign.center,
            style: theme.textTheme.labelMedium?.copyWith(
              color: palette.textSecondary,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            )),
        const SizedBox(height: 8),
        Semantics(
          container: true,
          label: 'Protection status: ${status.title}',
          child: Column(
            children: <Widget>[
              _StatusEmblem(color: color, icon: icon),
              const SizedBox(height: 8),
              Text(status.title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -.3,
                  )),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Text(status.message,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: palette.textSecondary,
                      height: 1.4,
                    )),
              ),
              if (problems.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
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
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (available)
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: <Widget>[
              if (actionLabel != null)
                TextButton(
                  onPressed: onOpenDetails,
                  child: Text(actionLabel,
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              TextButton.icon(
                key: const Key('home_check_again'),
                onPressed: checking
                    ? null
                    : () {
                        unawaited(health!.refresh(afterChange: true));
                        unawaited(onRefreshSummary());
                      },
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(checking ? 'Checking…' : 'Check again'),
              ),
            ],
          ),
        const SizedBox(height: 12),
        LayoutBuilder(builder: (context, constraints) {
          final bool largeText =
              MediaQuery.textScalerOf(context).scale(14) > 18;
          final int columns = largeText || constraints.maxWidth < 290 ? 1 : 3;
          const double gap = 8;
          final double width =
              (constraints.maxWidth - gap * (columns - 1)) / columns;
          return Wrap(spacing: gap, runSpacing: gap, children: <Widget>[
            SizedBox(
                width: width,
                child: _SummaryTile(
                    key: const Key('home_selected_apps_count'),
                    value: appCount?.toString() ?? '—',
                    label: 'Apps selected',
                    color: palette.primary)),
            SizedBox(
                width: width,
                child: _SummaryTile(
                    key: const Key('home_rules_count'),
                    value: ruleCount?.toString() ?? '—',
                    label: 'Saved rules',
                    color: palette.primary)),
            SizedBox(
                width: width,
                child: _SummaryTile(
                    key: const Key('home_health_issue_count'),
                    value:
                        report == null ? '—' : report.issues.length.toString(),
                    label: 'Health findings',
                    color: report == null ? palette.textSecondary : color)),
          ]);
        }),
      ],
    );
  }
}

/// The emblem follows the health state; it is never an independent signal.
class _StatusEmblem extends StatelessWidget {
  const _StatusEmblem({required this.color, required this.icon});
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: 156,
          height: 156,
          decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: color.withValues(alpha: .30), width: 2),
              gradient: RadialGradient(colors: <Color>[
                color.withValues(alpha: .24),
                color.withValues(alpha: .08),
                Colors.transparent,
              ]),
              boxShadow: <BoxShadow>[
                BoxShadow(
                    color: color.withValues(alpha: .24),
                    blurRadius: 40,
                    spreadRadius: 2),
              ]),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Container(
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: SweepGradient(
                      startAngle: -1.5,
                      endAngle: 4.783,
                      colors: <Color>[
                        color,
                        color.withValues(alpha: .85),
                        color.withValues(alpha: .12),
                        color.withValues(alpha: .45),
                        color
                      ]),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                        color: color.withValues(alpha: .35), blurRadius: 16),
                  ]),
              child: Padding(
                padding: const EdgeInsets.all(7),
                child: Container(
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? const Color(0xFF082334)
                          : const Color(0xFFE8F5F5)),
                  child: ShaderMask(
                    blendMode: BlendMode.srcIn,
                    shaderCallback: (rect) => LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: <Color>[
                          Color.lerp(color, Colors.white, .45)!,
                          color,
                          Color.lerp(color, Colors.black, .23)!
                        ]).createShader(rect),
                    child: Icon(icon, size: 74, color: Colors.white),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile(
      {super.key,
      required this.value,
      required this.label,
      required this.color});
  final String value;
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: dark
                ? const <Color>[Color(0xFF173A50), Color(0xFF0B2235)]
                : const <Color>[Colors.white, Color(0xFFE6F4F5)]),
        border: Border.all(color: color.withValues(alpha: .3)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
        Text(value,
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w900, color: color)),
        const SizedBox(height: 2),
        Text(label,
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .labelMedium
                ?.copyWith(fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile(
      {super.key,
      required this.icon,
      required this.label,
      required this.accent,
      required this.onTap});
  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool dark = theme.brightness == Brightness.dark;
    // Darker accents keep icon contrast on the light foundation.
    final Color iconColor = dark ? accent : theme.colorScheme.primary;
    return Semantics(
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: onTap,
          child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: dark
                        ? const <Color>[Color(0xFF183D56), Color(0xFF0D2438)]
                        : const <Color>[Colors.white, Color(0xFFE5F3F5)]),
                border: Border.all(color: iconColor.withValues(alpha: .33)),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                      color: iconColor.withValues(alpha: .1), blurRadius: 12)
                ],
              ),
              child: ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (bounds) => LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    Color.lerp(iconColor, Colors.white, .35)!,
                    iconColor,
                    Color.lerp(iconColor, Colors.black, .12)!,
                  ],
                ).createShader(bounds),
                child:
                    Icon(icon, color: Colors.white, size: 31, shadows: <Shadow>[
                  Shadow(
                      color: iconColor.withValues(alpha: .5), blurRadius: 12),
                ]),
              ),
            ),
            const SizedBox(height: 7),
            Text(label,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelLarge
                    ?.copyWith(fontWeight: FontWeight.w800)),
          ]),
        ),
      ),
    );
  }
}
