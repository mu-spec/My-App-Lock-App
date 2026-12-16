import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../data/models/protected_app.dart';
import '../../../data/repositories/smart_rule_repository.dart';
import '../../../design_system/design_system.dart';
import '../../../profiles/security_profile.dart';
import '../../../profiles/security_profile_policy.dart';
import '../../../rules/smart_rule.dart';
import '../../../rules/smart_rule_diagnostics.dart';
import '../../../services/watcher_service.dart';
import '../../../utilities/result.dart';
import 'profile_presentation.dart';
import 'profiles_screen.dart';
import 'smart_rule_change.dart';
import 'smart_rule_details.dart';
import 'smart_rule_editor_screen.dart';
import 'smart_rule_presentation.dart';
import 'smart_wide_button.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/premium_icon_tile.dart';

/// Smart tab (Phase 10 / M2, PRD 10G–10I): the Smart Rules list.
///
/// Shows each saved rule (enabled state, apps, days, time, requested
/// level) with loading, empty, error, corrupt and newer-version states,
/// and "Create Smart Rule". Rules are read only while the tab is visible
/// (never at startup by this screen); a failed read never shows an empty
/// list, and an unreadable document is never offered for editing.
///
/// The enable switch shows the STORED state: a change goes through
/// [applySmartRuleChange] and the list re-reads storage afterwards, so a
/// failed save leaves the switch where it was. Nothing here claims that a
/// rule is active right now; the only enforcement statements are native
/// acknowledgements.
///
/// Phase 10 / M3 (PRD 10K): a collapsed, read-only "Rule details" section
/// under the list ([SmartRuleDetails]) explains which rules apply now, which
/// one decides each app's calculated level, and separately whether
/// protection confirmed the saved rules.
class SmartScreen extends StatefulWidget {
  const SmartScreen({
    super.key,
    this.isActive = true,
    this.pickTime,
    this.clock,
  });

  /// The tab's description line (shown under the heading).
  static const String description = SmartRuleText.intro;

  /// Whether the Smart tab is visible (rules load on activation).
  final bool isActive;

  /// Test seam forwarded to the editor.
  final Future<TimeOfDay?> Function(BuildContext context, TimeOfDay initial)?
      pickTime;

  /// Test seam forwarded to the change flow.
  final DateTime Function()? clock;

  @override
  State<SmartScreen> createState() => _SmartScreenState();
}

class _SmartScreenState extends State<SmartScreen> {
  List<SmartRule>? _rules;
  Object? _error;
  bool _loading = false;
  Map<String, ProtectedApp> _apps = const <String, ProtectedApp>{};
  final Set<String> _busy = <String>{};
  bool _confirmingHeld = false;
  bool _started = false;
  // Phase 11 / M2: the saved profiles (null = unreadable / not loaded).
  SecurityProfileSet? _profiles;
  Object? _profileError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started && widget.isActive) {
      _started = true;
      _load();
    }
  }

  @override
  void didUpdateWidget(SmartScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _started = true;
      _load();
    }
  }

  Future<void> _load() async {
    final container = AppScope.read(context);
    if (_loading) return;
    if (container == null) {
      // No persistence wired (pure widget tests): an error state, never an
      // endless spinner or an empty list. Called before a build follows.
      _rules = null;
      _error ??= StateError('Smart Rules are unavailable.');
      return;
    }
    setState(() => _loading = true);
    final Result<List<SmartRule>> rules = await container.smartRules.getRules();
    final Result<List<ProtectedApp>> apps =
        await container.protectedApps.getProtectedApps();
    final Result<SecurityProfileSet> profiles =
        await container.securityProfiles.getProfiles();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _profiles = profiles.valueOrNull;
      _profileError = profiles.isFailure
          ? (profiles.errorOrNull ?? StateError('No profiles read.'))
          : null;
      if (rules.isFailure || rules.valueOrNull == null) {
        _rules = null;
        _error = rules.errorOrNull ?? StateError('No rules read.');
      } else {
        _rules = rules.valueOrNull;
        _error = null;
      }
      _apps = <String, ProtectedApp>{
        for (final ProtectedApp a in apps.valueOrNull ?? const <ProtectedApp>[])
          a.packageName: a,
      };
    });
  }

  void _show(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openEditor([SmartRule? rule]) async {
    if (_rules == null || _loading) return;
    final SmartRuleEditorResult? result =
        await Navigator.of(context).push<SmartRuleEditorResult>(
      MaterialPageRoute<SmartRuleEditorResult>(
        settings: const RouteSettings(name: SmartRuleEditorScreen.routeName),
        builder: (BuildContext _) => SmartRuleEditorScreen(
          initial: rule,
          pickTime: widget.pickTime,
          clock: widget.clock,
        ),
      ),
    );
    if (!mounted) return;
    await _load();
    if (!mounted || result == null) return;
    _show(SmartRuleText.outcome(result.outcome, deleting: result.deleted));
  }

  Future<void> _toggle(SmartRule rule, bool enabled) async {
    final container = AppScope.read(context);
    if (container == null || _busy.contains(rule.id)) return;
    final NavigatorState navigator = Navigator.of(context);
    setState(() => _busy.add(rule.id));
    final SmartRuleChangeOutcome outcome = await applySmartRuleChange(
      change: SmartRuleToggle(rule: rule, enabled: enabled),
      navigator: navigator,
      repository: container.smartRules,
      profiles: container.securityProfiles,
      protectedApps: container.protectedApps,
      credentials: container.auth,
      accessController: container.accessController,
      bootstrap: container.protectionBootstrap,
      clock: widget.clock,
    );
    if (!mounted) return;
    await _load();
    if (!mounted) return;
    setState(() => _busy.remove(rule.id));
    _show(SmartRuleText.outcome(outcome));
  }

  Future<void> _confirmHeld() async {
    final container = AppScope.read(context);
    if (container == null || _confirmingHeld) return;
    final NavigatorState navigator = Navigator.of(context);
    setState(() => _confirmingHeld = true);
    final Result<List<ProtectedApp>> apps =
        await container.protectedApps.getProtectedApps();
    final SmartRuleChangeOutcome outcome = apps.valueOrNull == null
        ? const SmartRuleChangeOutcome(SmartRuleChangeStatus.failed)
        : await confirmHeldRuleRelaxation(
            navigator: navigator,
            credentials: container.auth,
            bootstrap: container.protectionBootstrap,
            packages: <String>{
              for (final ProtectedApp a in apps.valueOrNull!) a.packageName,
            },
            // Phase 11 / M2: bound to the rules this screen displays.
            expectedRules: _rules,
            clock: widget.clock,
          );
    if (!mounted) return;
    setState(() => _confirmingHeld = false);
    _show(switch (outcome.status) {
      SmartRuleChangeStatus.enforced => SmartRuleText.heldConfirmed,
      SmartRuleChangeStatus.denied => SmartRuleText.denied(outcome.denial),
      // Only after native durably re-held the stricter rules.
      SmartRuleChangeStatus.savedHeld => SmartRuleText.heldNotConfirmed,
      // The saved settings changed since they were shown: nothing sent.
      SmartRuleChangeStatus.conflict => SmartRuleText.outcome(outcome),
      _ => SmartRuleText.heldUnknown,
    });
  }

  bool get _held =>
      AppScope.read(context)?.protectionBootstrap.lastPolicyAck?.ruleStatus ==
      SmartRuleSyncStatus.held;

  @override
  Widget build(BuildContext context) {
    final List<SmartRule>? rules = _rules;
    final bool canCreate = rules != null && !_loading;
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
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
          key: const Key('smart_rules_list'),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: <Widget>[
            // Approved compact header: heading and supporting description
            // on the left with the calendar artwork positioned ALONGSIDE
            // on the right — no standalone artwork block or dead space.
            Semantics(
              header: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(SmartRuleText.heading,
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(
                                  // Screen-heading role: 26-28sp / w700.
                                  fontSize: 26,
                                  fontWeight: FontWeight.w700,
                                )),
                        const SizedBox(height: 6),
                        Text(SmartScreen.description,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                    color: context.dsColors.textSecondary)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  // One-shot entrance; fully skipped when the user reduces
                  // motion (the opacity is forced to 1 from the first frame).
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOut,
                    builder:
                        (BuildContext context, double value, Widget? child) =>
                            Opacity(
                      opacity:
                          MediaQuery.disableAnimationsOf(context) ? 1 : value,
                      child: child,
                    ),
                    child: ExcludeSemantics(
                      child: Image.asset(
                        'assets/premium_3d/art_smart_rules.png',
                        height: 76,
                        width: 76,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.medium,
                        gaplessPlayback: true,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _SmartSections(
                onProfiles:
                    AppScope.read(context) == null ? null : _openProfiles),
            const SizedBox(height: 16),
            if (AppScope.read(context) != null &&
                (_profiles != null || _profileError != null)) ...<Widget>[
              _profileCard(context),
              const SizedBox(height: DsSpacing.lg),
            ],
            if (_held) ...<Widget>[
              _heldNotice(context),
              const SizedBox(height: DsSpacing.lg)
            ],
            ..._body(context),
            SmartWideButton(
              key: const Key('smart_create'),
              label: SmartRuleText.create,
              icon: Icons.add,
              onPressed: canCreate ? () => _openEditor() : null,
            ),
            const SizedBox(height: DsSpacing.lg),
            if (rules != null &&
                rules.isNotEmpty &&
                AppScope.read(context) != null)
              _details(rules),
          ],
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context) {
    final List<SmartRule>? rules = _rules;
    if (rules == null && !_loading && _error == null) {
      // Not loaded yet (the tab was never shown): nothing is in progress,
      // so no spinner (an offstage indeterminate animation never settles).
      return const <Widget>[];
    }
    if (rules == null && _loading) {
      return <Widget>[
        const Padding(
          padding: EdgeInsets.all(DsSpacing.xl),
          child: Center(
            child: CircularProgressIndicator(
              semanticsLabel: SmartRuleText.loading,
            ),
          ),
        ),
      ];
    }
    if (rules == null) {
      final Object? error = _error;
      final SmartRuleStoreErrorKind? kind =
          error is SmartRuleStoreException ? error.kind : null;
      return <Widget>[
        DsCard(
          key: Key('smart_rules_error_${kind?.name ?? 'unknown'}'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(switch (kind) {
                SmartRuleStoreErrorKind.corrupt => SmartRuleText.corrupt,
                SmartRuleStoreErrorKind.unsupportedVersion =>
                  SmartRuleText.unsupported,
                _ => SmartRuleText.loadFailed,
              }),
              if (_engineNoteWithoutRules() case final String note)
                Padding(
                  padding: const EdgeInsets.only(top: DsSpacing.xs),
                  child: Text(note, key: const Key('smart_rules_engine_note')),
                ),
              const SizedBox(height: DsSpacing.sm),
              TextButton(
                key: const Key('smart_rules_retry'),
                onPressed: _loading ? null : _load,
                child: const Text(SmartRuleText.retry),
              ),
            ],
          ),
        ),
      ];
    }
    if (rules.isEmpty) {
      return <Widget>[
        DsCard(
          key: const Key('smart_rules_empty'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: ExcludeSemantics(
                  child: Image.asset(
                    'assets/premium_3d/art_empty_rules.png',
                    height: 88,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                    gaplessPlayback: true,
                  ),
                ),
              ),
              const SizedBox(height: DsSpacing.sm),
              Text(SmartRuleText.emptyTitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: DsSpacing.xs),
              Text(SmartRuleText.emptyBody,
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: context.dsColors.textSecondary)),
            ],
          ),
        ),
        const SizedBox(height: DsSpacing.md),
      ];
    }
    return <Widget>[
      for (final SmartRule rule in rules) ...<Widget>[
        _ruleCard(context, rule),
        const SizedBox(height: DsSpacing.md),
      ],
    ];
  }

  Widget _details(List<SmartRule> rules) {
    final container = AppScope.read(context)!;
    return SmartRuleDetails(
      rules: rules,
      apps: _apps,
      clock: widget.clock,
      profiles: _profiles,
      engineState: SmartRuleDiagnostics.engineStateFor(
          container.protectionBootstrap.ruleCache, rules),
      nativeState: SmartRuleDiagnostics.nativeStateFor(
          rules, container.protectionBootstrap.lastRuleExchange),
    );
  }

  /// Phase 10 / M3: the engine note shown with a read error (only when the
  /// Dart engine is itself without current rules).
  String? _engineNoteWithoutRules() {
    final container = AppScope.read(context);
    if (container == null) return null;
    return SmartRuleDetailsText.engine(
      SmartRuleDiagnostics.engineStateWithoutSaved(
        container.protectionBootstrap.ruleCache,
      ),
    );
  }

  Future<void> _openProfiles() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: ProfilesScreen.routeName),
        builder: (BuildContext _) => ProfilesScreen(clock: widget.clock),
      ),
    );
    if (!mounted) return;
    await _load();
  }

  /// Phase 11 / M2: the active profile and what native confirmed.
  Widget _profileCard(BuildContext context) {
    final SecurityProfileSet? set = _profiles;
    final TextStyle? secondary =
        Theme.of(context).textTheme.bodySmall?.copyWith(
              color: context.dsColors.textSecondary,
            );
    final String title;
    final String detail;
    if (set == null) {
      title = ProfileText.heading;
      detail = ProfileText.loadError(_profileError);
    } else {
      final SecurityProfile active = set.active;
      title = '${ProfileText.heading}: ${active.name}';
      detail = '${ProfileText.summary(active)} · ${ProfileText.nativeStatus(
        profileNativeStatus(
          saved: set,
          record: AppScope.read(context)?.protectionBootstrap.lastRuleExchange,
          protectedPackages: _apps.keys.toSet(),
          rules: _rules,
        ),
      )}';
    }
    // Phase 11 / M3: profiles activated right now by "Apply profile" rules
    // (calculated from the saved rules; native applies them at the next
    // foreground decision).
    final DateTime now = (widget.clock ?? DateTime.now)();
    final List<String> scheduled = <String>[
      if (set != null)
        for (final SmartRule r in _rules ?? const <SmartRule>[])
          if (profileRuleMatchesAt(r, now))
            set.byId(r.profileId!)?.name ?? 'Missing profile (Critical)',
    ];
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final bool large = MediaQuery.textScalerOf(context).scale(14) >= 20;
    return DsCard(
      key: const Key('smart_profile_card'),
      color: dark ? const Color(0xFF0A1D43) : Colors.white,
      borderColor: dark ? const Color(0xFF183A70) : const Color(0xFFC5D6EC),
      padding: const EdgeInsets.all(12),
      child:
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        if (!large) ...<Widget>[
          PremiumIconTile(
              icon: Icons.layers_rounded,
              size: 44,
              accent: context.dsColors.primary),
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
              const SizedBox(height: DsSpacing.xxs),
              Text(detail,
                  key: const Key('smart_profile_detail'), style: secondary),
              if (scheduled.isNotEmpty) ...<Widget>[
                const SizedBox(height: DsSpacing.xxs),
                Text(SmartRuleText.scheduledNow(scheduled),
                    key: const Key('smart_profile_scheduled'),
                    style: secondary),
              ],
              Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    key: const Key('smart_profile_change'),
                    onPressed: _openProfiles,
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    child: const Text(ProfileText.change),
                  )),
            ])),
      ]),
    );
  }

  Widget _heldNotice(BuildContext context) => DsCard(
        key: const Key('smart_rules_held'),
        color: context.dsColors.warning.withValues(alpha: 0.10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(SmartRuleText.heldNotice),
            const SizedBox(height: DsSpacing.sm),
            TextButton(
              key: const Key('smart_rules_held_confirm'),
              onPressed: _confirmingHeld ? null : _confirmHeld,
              child: const Text(SmartRuleText.heldConfirm),
            ),
          ],
        ),
      );

  Widget _ruleCard(BuildContext context, SmartRule rule) {
    // Phase 11 / M3: a profile rule shows its profile (or that it is
    // missing, which fails closed) instead of an app list.
    final SecurityProfileSet? set = _profiles;
    final String? profileName =
        rule.isProfileRule ? set?.byId(rule.profileId!)?.name : null;
    final bool missingProfile = rule.isProfileRule &&
        set != null &&
        SecurityProfilePolicy.referencesMissingProfile(rule, set);
    final String apps = rule.isProfileRule
        ? (set == null
            ? SmartRuleText.profilesUnavailable
            : SmartRuleText.profileApps(profileName))
        : rule.targetPackages
            .map((String p) => _apps[p]?.label ?? p)
            .join(', ');
    final bool busy = _busy.contains(rule.id);
    final TextStyle? secondary =
        Theme.of(context).textTheme.bodySmall?.copyWith(
              color: context.dsColors.textSecondary,
            );
    return DsCard(
      key: Key('smart_rule_${rule.id}'),
      color: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF0A1D43)
          : Colors.white,
      borderColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF183A70)
          : const Color(0xFFC5D6EC),
      onTap: busy ? null : () => _openEditor(rule),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (MediaQuery.textScalerOf(context).scale(14) < 20) ...<Widget>[
            if (!rule.isProfileRule &&
                rule.targetPackages.length == 1 &&
                AppScope.read(context) != null)
              ExcludeSemantics(
                child: AppIcon(
                  key: Key('smart_rule_app_icon_${rule.id}'),
                  packageName: rule.targetPackages.single,
                  repository: AppScope.read(context)!.installedApps,
                  size: 48,
                ),
              )
            else
              _RuleIcon(
                  isProfile: rule.isProfileRule,
                  enabled: rule.enabled,
                  overnight: rule.time is SmartRuleWindow &&
                      (rule.time as SmartRuleWindow).crossesMidnight),
            const SizedBox(width: 12),
          ],
          Expanded(
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(rule.name,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              Text(
                  '${SmartRuleText.days(rule.days)} · ${SmartRuleText.time(rule.time)}',
                  style: secondary),
              Text(apps, style: secondary),
              Text(
                  rule.isProfileRule && set != null
                      ? SmartRuleText.profileSummary(profileName)
                      : SmartRuleText.actionSummary(rule.action),
                  key: Key('smart_rule_summary_${rule.id}'),
                  style: secondary?.copyWith(
                      color: context.dsColors.textPrimary,
                      fontWeight: FontWeight.w700)),
              if (missingProfile) ...<Widget>[
                const SizedBox(height: DsSpacing.sm),
                DsStatusPill(
                    key: Key('smart_rule_missing_${rule.id}'),
                    label: 'Profile missing',
                    tone: DsTone.warning),
              ],
            ],
          )),
          const SizedBox(width: 4),
          Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
            Semantics(
                label: '${rule.enabled ? 'Turn off' : 'Turn on'} ${rule.name}',
                child: Switch(
                    key: Key('smart_toggle_${rule.id}'),
                    value: rule.enabled,
                    activeThumbColor:
                        Theme.of(context).brightness == Brightness.dark
                            ? Colors.white
                            : null,
                    activeTrackColor: context.dsColors.primary,
                    onChanged: busy ? null : (bool v) => _toggle(rule, v))),
            ExcludeSemantics(
                child: Text(rule.enabled ? 'On' : 'Off',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: context.dsColors.textSecondary,
                        fontWeight: FontWeight.w700))),
          ]),
        ],
      ),
    );
  }
}

/// Reference-inspired navigation that opens the existing profiles flow.
class _SmartSections extends StatelessWidget {
  const _SmartSections({required this.onProfiles});
  final VoidCallback? onProfiles;
  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF0A1D43) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
            color: dark ? const Color(0xFF183A70) : const Color(0xFFC5D6EC)),
      ),
      child: Row(children: <Widget>[
        Expanded(
            child: Semantics(
                selected: true,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: LinearGradient(colors: <Color>[
                        context.dsColors.primary,
                        context.dsColors.primary.withValues(alpha: .72)
                      ])),
                  child: Text('Rules',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: context.dsColors.onPrimary,
                          // Button role: weight 600, never 800.
                          fontWeight: FontWeight.w600)),
                ))),
        Expanded(
            child: TextButton(
          key: const Key('smart_profiles_shortcut'),
          onPressed: onProfiles,
          child: Text('Profiles',
              style: TextStyle(
                  color: context.dsColors.textPrimary,
                  fontWeight: FontWeight.w600)),
        )),
      ]),
    );
  }
}

class _RuleIcon extends StatelessWidget {
  const _RuleIcon(
      {required this.isProfile,
      required this.enabled,
      required this.overnight});
  final bool isProfile;
  final bool enabled;
  final bool overnight;
  @override
  Widget build(BuildContext context) {
    final color =
        enabled ? context.dsColors.primary : context.dsColors.textSecondary;
    return ExcludeSemantics(
        child: Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(13),
          gradient: LinearGradient(colors: <Color>[
            color.withValues(alpha: .24),
            color.withValues(alpha: .07)
          ]),
          border: Border.all(color: color.withValues(alpha: .3))),
      child: Icon(
          isProfile
              ? Icons.layers_rounded
              : overnight
                  ? Icons.nights_stay_rounded
                  : Icons.schedule_rounded,
          color: color,
          size: 26),
    ));
  }
}
