import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../data/models/app_entry.dart';
import '../../../data/models/protected_app.dart';
import '../../../data/models/security_recommendation.dart';
import '../../../design_system/design_system.dart';
import '../../../utilities/result.dart';
import '../../widgets/app_icon.dart';
import 'onboarding_premium_components.dart';
import 'onboarding_permission_artwork.dart';
import 'group_one_artwork.dart';
import 'classic_slate.dart';

/// An installed app suggested for protection.
class OnboardingAppSuggestion {
  const OnboardingAppSuggestion({required this.app, required this.category});

  final AppEntry app;
  final SensitiveAppCategory category;
}

/// Installed apps that appear in the reviewed Phase 8 catalog
/// ([SecurityRecommendations.catalog], exact package names only), ordered
/// by catalog category, then label. Pure: nothing is stored, logged or sent.
List<OnboardingAppSuggestion> onboardingSuggestions(List<AppEntry> installed) {
  final List<OnboardingAppSuggestion> out = <OnboardingAppSuggestion>[];
  final Set<String> seen = <String>{};
  for (final AppEntry app in installed) {
    final SensitiveAppCategory? category =
        SecurityRecommendations.catalog[app.packageName];
    if (category != null && seen.add(app.packageName)) {
      out.add(OnboardingAppSuggestion(app: app, category: category));
    }
  }
  out.sort((OnboardingAppSuggestion a, OnboardingAppSuggestion b) {
    final int byCategory = a.category.index.compareTo(b.category.index);
    return byCategory != 0
        ? byCategory
        : a.app.label.toLowerCase().compareTo(b.app.label.toLowerCase());
  });
  return out;
}

/// Phase 15 / M2 — optional suggested apps.
///
/// Suggestions start UNSELECTED. Apps are protected only when the user
/// selects them and taps the explicit "Protect" button; skipping protects
/// nothing. Onboarding only ADDS protection (at the default level, through
/// the same repository + bootstrap sync as the Apps tab); it never removes
/// or downgrades anything (removal stays behind CR-2 in the Apps tab).
/// An unreadable protection set fails closed: no suggestion is offered and
/// nothing is written. The installed-app list stays in memory only.
class OnboardingAppsStep extends StatefulWidget {
  const OnboardingAppsStep({super.key, required this.onDone});

  final VoidCallback onDone;

  static const String title = 'Protect your private apps';
  static const String subtitle =
      'Select apps and tap Protect, or skip for now.';
  static const String noneFoundText = 'Protect apps later in the Apps tab.';
  static const String loadFailedText =
      "Couldn't load apps or check existing protection. No apps were added; "
      'choose apps later in the Apps tab.';
  static const String retryLabel = 'Try again';
  static const String skipLabel = 'Skip';
  static const String continueLabel = 'Continue';
  static const String alreadyProtectedLabel = 'Protected';
  static String protectLabel(int n) =>
      n == 1 ? 'Protect 1 app' : 'Protect $n apps';
  static String partialFailure(int n) => n == 1
      ? "1 app couldn't be protected. Try again or continue."
      : "$n apps couldn't be protected. Try again or continue.";

  @override
  State<OnboardingAppsStep> createState() => _OnboardingAppsStepState();
}

enum _LoadState { loading, ready, error }

class _OnboardingAppsStepState extends State<OnboardingAppsStep> {
  _LoadState _state = _LoadState.loading;
  List<OnboardingAppSuggestion> _suggestions = <OnboardingAppSuggestion>[];
  Set<String> _protected = <String>{};
  Set<String> _selected = <String>{};
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) {
      return;
    }
    setState(() {
      _state = _LoadState.loading;
      _message = null;
    });
    final container = AppScope.read(context);
    if (container == null) {
      setState(() => _state = _LoadState.error);
      return;
    }
    final Result<List<AppEntry>> apps =
        await container.installedApps.getInstalledApps();
    final Result<List<ProtectedApp>> protected =
        await container.protectedApps.getProtectedApps();
    if (!mounted) {
      return;
    }
    // Never treat an unknown protection set as "nothing protected".
    if (apps.isFailure || protected.isFailure) {
      setState(() => _state = _LoadState.error);
      return;
    }
    setState(() {
      _suggestions = onboardingSuggestions(apps.valueOrNull!);
      _protected =
          protected.valueOrNull!.map((ProtectedApp p) => p.packageName).toSet();
      _selected = <String>{};
      _state = _LoadState.ready;
    });
  }

  void _toggle(String pkg) {
    if (_busy || _protected.contains(pkg)) {
      return;
    }
    setState(() {
      _selected.contains(pkg) ? _selected.remove(pkg) : _selected.add(pkg);
      _message = null;
    });
  }

  /// Explicit user action: protects exactly the selected apps.
  Future<void> _protectSelected() async {
    final container = AppScope.read(context);
    if (container == null || _busy || _selected.isEmpty) {
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    // Re-read the protection set right before writing; skip anything
    // already protected (never re-add / reset an existing record).
    final Result<List<ProtectedApp>> current =
        await container.protectedApps.getProtectedApps();
    if (!mounted) {
      return;
    }
    if (current.isFailure) {
      setState(() {
        _busy = false;
        _state = _LoadState.error;
      });
      return;
    }
    final Set<String> alreadyProtected =
        current.valueOrNull!.map((ProtectedApp p) => p.packageName).toSet();
    final Set<String> succeeded = <String>{};
    final Set<String> failed = <String>{};
    for (final OnboardingAppSuggestion s in _suggestions) {
      final String pkg = s.app.packageName;
      if (!_selected.contains(pkg) || alreadyProtected.contains(pkg)) {
        continue;
      }
      final Result<void> added = await container.protectedApps.add(
        ProtectedApp(
          packageName: pkg,
          label: s.app.label,
          addedAt: DateTime.now(),
        ),
      );
      added.isSuccess ? succeeded.add(pkg) : failed.add(pkg);
    }
    if (succeeded.isNotEmpty) {
      await container.protectionBootstrap.synchronize();
    }
    if (!mounted) {
      return;
    }
    if (failed.isNotEmpty) {
      setState(() {
        _protected = <String>{...alreadyProtected, ...succeeded};
        _selected = failed;
        _busy = false;
        _message = OnboardingAppsStep.partialFailure(failed.length);
      });
      return;
    }
    setState(() => _busy = false);
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DsPalette palette = context.dsColors;
    final List<Widget> body;
    List<Widget> actions = const <Widget>[];
    switch (_state) {
      case _LoadState.loading:
        body = const <Widget>[
          SizedBox(height: DsSpacing.xl),
          Center(child: PermissionSetupArtwork(kind: PermissionArtKind.apps)),
          SizedBox(height: DsSpacing.md),
          Center(child: CircularProgressIndicator()),
          SizedBox(height: DsSpacing.md),
          Center(child: Text('Finding suggested apps…')),
        ];
      case _LoadState.error:
        body = <Widget>[
          _AppsStateNotice(
              icon: Icons.search_off_rounded,
              title: 'Apps unavailable',
              message: OnboardingAppsStep.loadFailedText),
          const SizedBox(height: DsSpacing.lg),
          DsButton(
            label: OnboardingAppsStep.retryLabel,
            variant: DsButtonVariant.primary,
            expand: true,
            onPressed: _load,
          ),
          const SizedBox(height: DsSpacing.sm),
          DsButton(
            label: OnboardingAppsStep.continueLabel,
            variant: DsButtonVariant.ghost,
            expand: true,
            onPressed: widget.onDone,
          ),
        ];
      case _LoadState.ready:
        final List<OnboardingAppSuggestion> selectable = _suggestions
            .where((OnboardingAppSuggestion s) =>
                !_protected.contains(s.app.packageName))
            .toList();
        final int count = _selected.length;
        final String? message = _message;
        body = <Widget>[
          if (_suggestions.isEmpty)
            _AppsStateNotice(
                icon: Icons.apps_rounded,
                title: 'No suggestions found',
                message: OnboardingAppsStep.noneFoundText)
          else ...<Widget>[
            Padding(
                padding: const EdgeInsets.only(bottom: DsSpacing.sm),
                child: Row(children: <Widget>[
                  Expanded(
                      child: Semantics(
                          header: true,
                          child: Text('Suggested apps',
                              style: theme.textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800)))),
                  Flexible(
                    child: OnboardingStateBadge(label: '$count selected'),
                  ),
                ])),
            for (final OnboardingAppSuggestion s in _suggestions)
              _SuggestionTile(
                suggestion: s,
                protected: _protected.contains(s.app.packageName),
                selected: _selected.contains(s.app.packageName),
                enabled: !_busy,
                onTap: () => _toggle(s.app.packageName),
              ),
          ],
          if (message != null) ...<Widget>[
            const SizedBox(height: DsSpacing.md),
            Text(message, style: TextStyle(color: palette.textPrimary)),
          ],
        ];
        actions = <Widget>[
          if (selectable.isNotEmpty) ...<Widget>[
            DsButton(
              key: const Key('onboarding_protect_selected'),
              wrapLabel: true,
              label: count == 0
                  ? OnboardingAppsStep.protectLabel(0)
                  : OnboardingAppsStep.protectLabel(count),
              expand: true,
              loading: _busy,
              onPressed: count == 0 || _busy ? null : _protectSelected,
            ),
            const SizedBox(height: DsSpacing.sm),
            DsButton(
              label: OnboardingAppsStep.skipLabel,
              variant: DsButtonVariant.ghost,
              expand: true,
              onPressed: _busy ? null : widget.onDone,
            ),
          ] else
            DsButton(
              label: OnboardingAppsStep.continueLabel,
              expand: true,
              onPressed: _busy ? null : widget.onDone,
            ),
        ];
    }
    return LayoutBuilder(builder: (context, constraints) {
      // Keep actions reachable beside a long list, but let everything scroll
      // together when space is tight or text is enlarged.
      final bool stickyActions = actions.isNotEmpty &&
          constraints.maxHeight >= 560 &&
          MediaQuery.textScalerOf(context).scale(14) < 20;
      final list = ListView(
        key: const ValueKey<String>('onboarding_apps'),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: <Widget>[
          const Center(
              child: PermissionSetupArtwork(
                  kind: PermissionArtKind.apps, width: 122, height: 90)),
          const SizedBox(height: DsSpacing.sm),
          Text(OnboardingAppsStep.title,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              )),
          if (_state == _LoadState.loading ||
              (_state == _LoadState.ready &&
                  _suggestions.isNotEmpty)) ...<Widget>[
            const SizedBox(height: DsSpacing.sm),
            Text(OnboardingAppsStep.subtitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: palette.textSecondary,
                )),
          ],
          const SizedBox(height: DsSpacing.xl),
          ...body,
          if (!stickyActions && actions.isNotEmpty) ...<Widget>[
            const SizedBox(height: DsSpacing.lg),
            ...actions,
          ],
        ],
      );
      if (!stickyActions) return list;
      return Column(children: <Widget>[
        Expanded(child: list),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          decoration: BoxDecoration(
            color: ClassicSlate.card.withValues(alpha: .90),
            border: Border(
                top: BorderSide(color: palette.border.withValues(alpha: 0.35))),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: palette.primary.withValues(alpha: .05),
                blurRadius: 18,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: actions),
        ),
      ]);
    });
  }
}

class _SuggestionTile extends StatelessWidget {
  const _SuggestionTile({
    required this.suggestion,
    required this.protected,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final OnboardingAppSuggestion suggestion;
  final bool protected;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final DsPalette palette = context.dsColors;
    final String pkg = suggestion.app.packageName;
    final repository = AppScope.read(context)?.installedApps;
    final bool largeText = MediaQuery.textScalerOf(context).scale(14) >= 20;
    final String category = switch (suggestion.category) {
      SensitiveAppCategory.finance => 'Banking & payments',
      SensitiveAppCategory.passwordManager => 'Passwords',
      SensitiveAppCategory.authenticator => 'Authenticator',
      SensitiveAppCategory.privacy => 'Messages & photos',
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: DsSpacing.sm),
      child: Semantics(
        checked: selected || protected,
        enabled: enabled && !protected,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(DsRadii.lg),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: palette.primary.withValues(alpha: selected ? .10 : .035),
                blurRadius: selected ? 12 : 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: DsCard(
            key: Key('onboarding_app_$pkg'),
            color: selected
                ? palette.surfaceElevated
                : protected
                    ? ClassicSlate.background
                    : palette.surface,
            borderColor: selected
                ? palette.primary
                : palette.border.withValues(alpha: .45),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            onTap: protected || !enabled ? null : onTap,
            child: Row(
              children: <Widget>[
                if (repository != null)
                  AppIcon(
                      packageName: pkg,
                      repository: repository,
                      size: 52,
                      fallbackIcon: Icons.grid_view_rounded)
                else
                  Icon(Icons.apps_rounded, color: palette.primary, size: 32),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(suggestion.app.label,
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  )),
                      const SizedBox(height: 2),
                      Text(category,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: palette.textSecondary,
                                  )),
                      if (protected && largeText) ...<Widget>[
                        const SizedBox(height: 4),
                        Text(OnboardingAppsStep.alreadyProtectedLabel,
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: palette.success,
                                      fontWeight: FontWeight.w700,
                                    )),
                      ],
                    ],
                  ),
                ),
                if (!protected || !largeText) const SizedBox(width: 8),
                if (protected && !largeText)
                  const OnboardingStateBadge(
                    label: OnboardingAppsStep.alreadyProtectedLabel,
                    enabled: true,
                  )
                else if (!protected)
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    size: 26,
                    color: selected ? palette.primary : palette.textSecondary,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Explains empty or unreadable catalog states without implying protection.
class _AppsStateNotice extends StatelessWidget {
  const _AppsStateNotice(
      {required this.icon, required this.title, required this.message});
  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.dsColors;
    return Column(children: <Widget>[
      if (icon == Icons.search_off_rounded)
        const PinResultArtwork(success: false)
      else
        const PermissionSetupArtwork(kind: PermissionArtKind.apps),
      const SizedBox(height: DsSpacing.md),
      Text(title,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.3)),
      const SizedBox(height: DsSpacing.sm),
      Text(message,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: palette.textSecondary, height: 1.4)),
    ]);
  }
}
