import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../data/models/app_entry.dart';
import '../../../data/models/app_security_level.dart';
import '../../../data/models/protected_app.dart';
import '../../../data/models/security_recommendation.dart';
import '../../../design_system/design_system.dart';
import '../../../design_system/security/app_level_colors.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/premium_icon_tile.dart';
import 'security_level_sheet.dart';
import 'unprotect_gate.dart';

/// Filter groups of the Apps tab (Phase 3D).
enum AppsFilter {
  all('All'),
  protected('Protected'),
  unprotected('Unprotected');

  const AppsFilter(this.label);

  final String label;
}

/// Apps tab — the installed-apps list with search (3C) and filters (3D).
///
/// Shows every app that is appropriate for App Lock selection with its
/// launcher icon, name, and current protection status. The search field
/// filters by name; the segmented control groups the list into
/// All / Protected / Unprotected. Data flows through the shared container
/// (Phase 3A): the discovery repository for the catalog and the
/// protected-apps repository for the status.
class AppsScreen extends StatefulWidget {
  const AppsScreen({super.key, this.isActive = true});

  /// Whether the Apps tab is the visible tab (the shell keeps every tab
  /// alive). Phase 9 / M3: a level suggestion can also be dismissed in the
  /// Security Center, so the dismissed set is re-read on tab return.
  final bool isActive;

  /// Shown as the screen subtitle (also asserted by the navigation tests).
  static const String description = 'Tap a protected app to change its level.';

  static const String title = 'Apps';
  static const String protectedLabel = 'Locked';
  static const String unlockedLabel = 'Unlocked';
  static const String errorTitle = 'Could not load apps';
  static const String retryLabel = 'Retry';
  static const String emptyTitle = 'No apps found';
  static const String emptyMessage =
      'No lockable apps were found on this device.';
  static const String unavailableMessage = 'App discovery is unavailable.';
  static const String searchHint = 'Search apps by name';
  static const String noMatchTitle = 'No apps match';
  static const String noMatchMessage = 'Try a different name.';
  static const String clearSearchLabel = 'Clear search';
  static const String noProtectedTitle = 'No protected apps';
  static const String noProtectedMessage = 'Protect apps to see them here.';
  static const String allProtectedTitle = 'All apps are protected';
  static const String allProtectedMessage = 'Nothing is left unlocked.';
  static const String showAllLabel = 'Show all';
  static const String protectedSnack = ' protected ✓';
  static const String unprotectedSnack = ' unprotected';
  static const String updateFailedMessage = 'Could not update protection.';
  static const String selectLabel = 'Select';
  static const String cancelLabel = 'Cancel';
  static const String selectAllLabel = 'Select all';
  static const String protectBulkLabel = 'Protect';
  static const String unprotectBulkLabel = 'Unprotect';
  static String selectedCount(int n) => '$n selected';
  static String bulkProtected(int n) =>
      n == 1 ? '1 app protected ✓' : '$n apps protected ✓';
  static String bulkUnprotected(int n) =>
      n == 1 ? '1 app unprotected' : '$n apps unprotected';
  static String bulkPartialFailure(int n) =>
      'Could not update $n ${n == 1 ? 'app' : 'apps'}.';

  // Phase 8 — per-app security level (M1 stores it; M2 enforces it).
  static String levelSuffix(AppSecurityLevel level) => ' · ${level.label}';
  static const String levelSavingSuffix = ' · Saving…';
  static const String levelTapHint = 'change security level';
  static String levelSaved(String app, AppSecurityLevel level) =>
      '$app: ${level.label} saved';
  static String levelSaveFailed(AppSecurityLevel kept) =>
      'Could not save the security level. It is still ${kept.label}.';
  static const String levelNotProtectedMessage =
      'This app is no longer protected. Nothing was saved.';

  // Phase 8 / M2 — enforcement status and suggestions.
  /// Row hint: native still enforces a stricter level than the saved one.
  static String levelHeldSuffix(AppSecurityLevel enforced) =>
      ' · ${enforced.label} still enforced';

  /// Upgrade saved, but native did not confirm it.
  static String levelSavedNotConfirmed(String app, AppSecurityLevel level) =>
      '$app: ${level.label} saved, but Smart App Lock could not confirm it '
      'is active everywhere yet. The earlier level may still apply in some '
      'cases until it is.';

  /// Downgrade saved, but native still enforces the stricter level.
  static String levelLowerNotApplied(
    String app,
    AppSecurityLevel level,
    AppSecurityLevel enforced,
  ) =>
      '$app: ${level.label} saved, but ${enforced.label} is still enforced '
      'until the change is confirmed. Try again to apply it.';

  static const String levelLowerNotConfirmedMessage =
      'Security level unchanged. Confirm with your PIN or pattern to lower '
      'it.';
  static const String levelLowerNoCredentialMessage =
      'Set up a PIN or pattern in Security before lowering a security level.';
  static const String levelLowerUnavailableMessage =
      'Could not verify your identity. Security level unchanged.';

  /// Maps a CR-2 denial of a downgrade to its user-facing message.
  static String levelLowerDeniedMessage(UnprotectDenial denial) =>
      switch (denial) {
        UnprotectDenial.notAuthenticated => levelLowerNotConfirmedMessage,
        UnprotectDenial.noAppCredential => levelLowerNoCredentialMessage,
        UnprotectDenial.credentialUnavailable => levelLowerUnavailableMessage,
      };

  static String suggestionSemantics(AppSecurityLevel level) =>
      'Suggested level: ${level.label}';
  static const String suggestionDismissedMessage =
      'Suggestion hidden. The security level was not changed.';

  /// CR-2: shown when an unprotect was not confirmed with the app
  /// credential. Protection is unchanged.
  static const String unprotectNotConfirmedMessage =
      'Protection unchanged. Confirm with your PIN or pattern to remove it.';
  static const String unprotectNoCredentialMessage =
      'Set up a PIN or pattern in Security before removing protection.';
  static const String unprotectUnavailableMessage =
      'Could not verify your identity. Protection unchanged.';

  /// Maps a CR-2 denial to its user-facing message.
  static String unprotectDeniedMessage(UnprotectDenial denial) =>
      switch (denial) {
        UnprotectDenial.notAuthenticated => unprotectNotConfirmedMessage,
        UnprotectDenial.noAppCredential => unprotectNoCredentialMessage,
        UnprotectDenial.credentialUnavailable => unprotectUnavailableMessage,
      };

  @override
  State<AppsScreen> createState() => _AppsScreenState();
}

enum _LoadState { loading, ready, error }

/// Additional filters combine with search and the existing status filter.
/// Levels describe the saved per-app level, not temporary profile/rule raises.
enum _ExtraFilter {
  all('All apps'),
  newApps('New apps to review'),
  standard('Saved level: Standard'),
  sensitive('Saved level: Sensitive'),
  critical('Saved level: Critical');

  const _ExtraFilter(this.label);
  final String label;
}

class _AppsScreenState extends State<AppsScreen> with WidgetsBindingObserver {
  _LoadState _state = _LoadState.loading;
  List<AppEntry> _apps = <AppEntry>[];
  Set<String> _protected = <String>{};
  int _fetchGeneration = 0;

  /// Phase 8 / M1: stored level per protected package, as last read from
  /// (or confirmed by) the repository. Never set optimistically.
  Map<String, AppSecurityLevel> _levels = <String, AppSecurityLevel>{};

  /// Packages whose level write is in flight (further taps are ignored).
  final Set<String> _levelSaving = <String>{};

  /// One level picker at a time.
  bool _levelSheetOpen = false;

  /// Phase 8 / M2 (8F): suggestions the user dismissed (`pkg@level`).
  Set<String> _dismissedSuggestions = <String>{};

  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  AppsFilter _filter = AppsFilter.all;
  _ExtraFilter _extraFilter = _ExtraFilter.all;
  Set<String> _reviewedApps = <String>{};
  bool _reviewAvailable = false;
  bool _reviewCatalogUnverified = true;
  bool _reviewBusy = false;

  // Phase 3G — bulk selection state.
  bool _selectionMode = false;
  bool _selectionFiltersExpanded = false;
  Set<String> _selected = <String>{};
  bool _bulkBusy = false;

  /// CR-2: true while an unprotect confirmation is on screen. Further
  /// toggles are ignored so two confirmations can never interleave.
  bool _unprotectConfirming = false;

  /// Memoized visible list (Phase 3H). Recomputed ONLY when the catalog,
  /// query, filter or protection set changes — never during scroll builds,
  /// so large installed-app lists stay responsive.
  List<AppEntry> _visible = <AppEntry>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void didUpdateWidget(covariant AppsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _refreshDismissedSuggestions();
      if (_canRefreshCatalog) _load(refreshCatalog: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    super.dispose();
  }

  /// "Don't suggest again" (Phase 8 / M2). Phase 9 / M3: the hint is hidden
  /// only after the dismissal is saved, so it stays hidden after a restart
  /// and matches the Security Center. On a failed save the hint stays and a
  /// message offers Try again. Never changes a level.
  Future<void> _dismissSuggestion(SecurityRecommendation suggestion) async {
    final container = AppScope.read(context);
    if (container == null) return;
    try {
      await container.preferences
          .dismissSecurityRecommendation(suggestion.dismissalKey);
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text(SecurityRecommendations.dismissNotSavedMessage),
            action: SnackBarAction(
              label: SecurityRecommendations.dismissRetryLabel,
              onPressed: () {
                if (mounted) _dismissSuggestion(suggestion);
              },
            ),
          ),
        );
      return;
    }
    if (!mounted) return;
    setState(() => _dismissedSuggestions = <String>{
          ..._dismissedSuggestions,
          suggestion.dismissalKey,
        });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text(AppsScreen.suggestionDismissedMessage)),
      );
  }

  /// Phase 9 / M3: picks up suggestions dismissed elsewhere (Security
  /// Center). Additive only, so a failed read never brings a hint back.
  /// Advisory state only: no level, protection or policy is touched.
  Future<void> _refreshDismissedSuggestions() async {
    final Set<String> dismissed = await _readDismissedSuggestions();
    if (!mounted || dismissed.every(_dismissedSuggestions.contains)) return;
    setState(() => _dismissedSuggestions = <String>{
          ..._dismissedSuggestions,
          ...dismissed,
        });
  }

  /// Phase 3F: when the app resumes (after suspension, backgrounding, or a
  /// process hand-off), re-read the protected set from the persisted store
  /// so the list always reflects what survived on disk.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshProtection();
      if (widget.isActive && _canRefreshCatalog) {
        _load(refreshCatalog: true);
      }
    }
  }

  bool get _canRefreshCatalog =>
      _state == _LoadState.ready &&
      !_selectionMode &&
      !_bulkBusy &&
      !_reviewBusy &&
      !_levelSheetOpen &&
      !_unprotectConfirming &&
      _levelSaving.isEmpty;

  /// Re-reads ONLY the protection set (the catalog itself changes rarely
  /// and is cached by the repository).
  Future<void> _refreshProtection() async {
    final container = AppScope.read(context);
    if (container == null) {
      return;
    }
    final result = await container.protectedApps.getProtectedApps();
    if (!mounted || result.isFailure) {
      return;
    }
    setState(() {
      _protected = result.valueOrNull!.map((app) => app.packageName).toSet();
      _levels = _levelsOf(result.valueOrNull!);
      _recomputeVisible();
    });
  }

  static Map<String, AppSecurityLevel> _levelsOf(List<ProtectedApp> apps) =>
      <String, AppSecurityLevel>{
        for (final ProtectedApp app in apps) app.packageName: app.securityLevel,
      };

  /// Phase 8 / M2 (8F): advisory only; a read failure shows no hints.
  Future<Set<String>> _readDismissedSuggestions() async {
    final container = AppScope.read(context);
    if (container == null) return <String>{};
    try {
      return await container.preferences.getDismissedSecurityRecommendations();
    } on Object {
      return <String>{};
    }
  }

  /// Phase 8 / M2: the level native last confirmed when it is STRICTER than
  /// the saved one (e.g. a downgrade not yet confirmed), else null.
  AppSecurityLevel? _heldLevel(String pkg) {
    final AppSecurityLevel? stored = _levels[pkg];
    final AppSecurityLevel? native =
        AppScope.read(context)?.protectionBootstrap.nativeLevelFor(pkg);
    if (stored == null || native == null) return null;
    return native.isStricterThan(stored) ? native : null;
  }

  /// Phase 8 / M2 (8F): the advisory suggestion for a protected row.
  SecurityRecommendation? _suggestionFor(String pkg) {
    final AppSecurityLevel? stored = _levels[pkg];
    if (stored == null) return null;
    return SecurityRecommendations.forApp(
      pkg,
      _heldLevel(pkg) ?? stored,
      dismissed: _dismissedSuggestions,
    );
  }

  /// Phase 8 (PRD 8B; M2 8C–8F): lets the user pick the security level of
  /// a protected app. Not optimistic: the row changes only after the
  /// repository confirms the write.
  ///
  ///  * Raising the level saves it, ends any unlock window or grace of the
  ///    app at once, then sends one snapshot to native (which also revokes
  ///    its authorization). No confirmation is needed.
  ///  * Lowering it (relative to the level actually ENFORCED, i.e. the
  ///    stricter of saved and native) first requires the CR-2 credential
  ///    gate; cancel or failure changes nothing. Only then is it saved and
  ///    sent to native with that package marked as a confirmed downgrade.
  ///  * If native does not confirm, the message says which level still
  ///    applies; a weaker level is never reported as active.
  ///
  /// Never grants a session, extends grace, clears a challenge or resets
  /// lockout.
  Future<void> _changeLevel(AppEntry app) async {
    final container = AppScope.read(context);
    final String pkg = app.packageName;
    final AppSecurityLevel? stored = _levels[pkg];
    if (container == null ||
        stored == null ||
        !_protected.contains(pkg) ||
        _levelSheetOpen ||
        _levelSaving.contains(pkg) ||
        _unprotectConfirming ||
        _bulkBusy ||
        _selectionMode) {
      return;
    }
    final AppSecurityLevel? held = _heldLevel(pkg);
    final AppSecurityLevel enforced = held ?? stored;
    final SecurityRecommendation? suggestion = _suggestionFor(pkg);
    _levelSheetOpen = true;
    final SecurityLevelSheetResult? picked;
    try {
      picked = await showSecurityLevelSheet(
        context,
        appLabel: app.label,
        current: stored,
        enforced: held,
        recommendation: suggestion,
      );
    } finally {
      _levelSheetOpen = false;
    }
    if (!mounted || picked == null) {
      return;
    }
    if (picked.dismissRecommendation) {
      if (suggestion == null) return;
      await _dismissSuggestion(suggestion);
      return;
    }
    final AppSecurityLevel chosen = picked.level!;
    if (chosen == stored && chosen == enforced) {
      return;
    }
    if (!_protected.contains(pkg)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AppsScreen.levelNotProtectedMessage)),
      );
      return;
    }
    final bool lowering = enforced.isStricterThan(chosen);
    UnprotectAuthorization? authorization;
    if (lowering) {
      final NavigatorState navigator = Navigator.of(context);
      _unprotectConfirming = true;
      final UnprotectRequestResult request;
      try {
        request = await requestUnprotectAuthorization(
          navigator: navigator,
          credentials: container.auth,
          packages: <String>{pkg},
          title: lowerLevelConfirmTitle,
        );
      } finally {
        _unprotectConfirming = false;
      }
      if (!mounted) {
        return; // torn down: nothing was changed
      }
      authorization = request.authorization;
      if (authorization == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppsScreen.levelLowerDeniedMessage(request.denial!)),
          ),
        );
        return;
      }
      if (!_protected.contains(pkg)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(AppsScreen.levelNotProtectedMessage)),
        );
        return;
      }
    }
    setState(() => _levelSaving.add(pkg));
    final result = lowering
        ? await lowerSecurityLevelWith(
            authorization!,
            container.protectedApps,
            pkg,
            chosen,
          )
        : await container.protectedApps.setSecurityLevel(pkg, chosen);
    if (!mounted) {
      return;
    }
    if (result.isFailure) {
      setState(() => _levelSaving.remove(pkg));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _protected.contains(pkg)
                ? AppsScreen.levelSaveFailed(enforced)
                : AppsScreen.levelNotProtectedMessage,
          ),
        ),
      );
      return;
    }
    if (!lowering) {
      // An older, more permissive unlock window never outlives an upgrade.
      await container.accessController.revokeImmediately(pkg);
    }
    final sync = await container.protectionBootstrap.synchronize(
      authorizedDowngrades: lowering ? <String>{pkg} : const <String>{},
    );
    if (!mounted) {
      return;
    }
    final AppSecurityLevel? native =
        container.protectionBootstrap.nativeLevelFor(pkg);
    final bool confirmed = sync.isSuccess && native == chosen;
    setState(() {
      _levelSaving.remove(pkg);
      _levels = <String, AppSecurityLevel>{..._levels, pkg: chosen};
      _recomputeVisible();
    });
    final String message;
    if (confirmed) {
      message = AppsScreen.levelSaved(app.label, chosen);
    } else if (lowering) {
      message = AppsScreen.levelLowerNotApplied(
        app.label,
        chosen,
        native != null && native.isStricterThan(chosen) ? native : enforced,
      );
    } else {
      message = AppsScreen.levelSavedNotConfirmed(app.label, chosen);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _onSearchChanged(String value) {
    setState(() {
      _query = value.trim();
      _recomputeVisible();
    });
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() {
      _query = '';
      _recomputeVisible();
    });
  }

  void _setFilter(AppsFilter filter) {
    setState(() {
      _filter = filter;
      _recomputeVisible();
    });
  }

  void _showAll() {
    _searchController.clear();
    setState(() {
      _query = '';
      _filter = AppsFilter.all;
      _extraFilter = _ExtraFilter.all;
      _recomputeVisible();
    });
  }

  // -- Phase 3G: bulk selection --------------------------------------------

  void _enterSelectionMode() {
    setState(() {
      _selectionMode = true;
      // Existing filters remain visible when they already limit the selection.
      _selectionFiltersExpanded = _isFiltered || _query.isNotEmpty;
      _selected = <String>{};
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _selectionMode = false;
      _selected = <String>{};
    });
  }

  void _toggleSelected(String packageName) {
    setState(() {
      _selected.contains(packageName)
          ? _selected.remove(packageName)
          : _selected.add(packageName);
    });
  }

  /// Selects every currently visible row (honors the active filter and
  /// search query).
  void _selectAllVisible() {
    setState(() {
      _selected = _visible.map((AppEntry app) => app.packageName).toSet();
    });
  }

  /// Marks every selected app protected (skips apps already protected).
  Future<void> _bulkProtect() async {
    final container = AppScope.read(context);
    if (container == null || _selected.isEmpty || _bulkBusy) {
      return;
    }
    setState(() => _bulkBusy = true);

    int changed = 0;
    final Set<String> failed = <String>{};
    final Set<String> succeeded = <String>{};
    for (final String packageName in _selected) {
      if (_protected.contains(packageName)) {
        continue; // already protected — sensible no-op
      }
      AppEntry? app;
      for (final AppEntry candidate in _apps) {
        if (candidate.packageName == packageName) {
          app = candidate;
          break;
        }
      }
      if (app == null) {
        failed.add(packageName);
        continue;
      }
      final result = await container.protectedApps.add(
        ProtectedApp(
          packageName: app.packageName,
          label: app.label,
          addedAt: DateTime.now(),
        ),
      );
      if (result.isSuccess) {
        changed++;
        succeeded.add(packageName);
      } else {
        failed.add(packageName);
      }
    }

    if (changed > 0) {
      await container.protectionBootstrap.synchronize();
    }

    if (!mounted) {
      return;
    }
    // Phase 8 / M1: show the stored level of every newly protected app.
    if (changed > 0) {
      final levels = await container.protectedApps.getProtectedApps();
      if (!mounted) {
        return;
      }
      _levels = levels.isSuccess
          ? _levelsOf(levels.valueOrNull!)
          : (Map<String, AppSecurityLevel>.of(_levels)
            ..removeWhere((String p, _) => succeeded.contains(p)));
    }
    if (failed.isNotEmpty) {
      setState(() {
        _protected = <String>{..._protected, ...succeeded};
        _recomputeVisible();
        _bulkBusy = false;
        _selected = failed; // keep only the failed ones selected
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppsScreen.bulkPartialFailure(failed.length))),
      );
      return;
    }

    // Refresh the protection set and leave selection mode.
    setState(() {
      _protected = <String>{
        ..._protected,
        ..._selected,
      };
      _recomputeVisible();
      _bulkBusy = false;
      _selectionMode = false;
      _selected = <String>{};
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppsScreen.bulkProtected(changed))),
    );
  }

  /// Marks every selected app unprotected (skips apps already unlocked).
  ///
  /// CR-2: the selected PROTECTED apps are removed only after the user
  /// confirms with the Smart App Lock PIN or pattern. One confirmation
  /// covers exactly the selection snapshot. Denial changes nothing.
  Future<void> _bulkUnprotect() async {
    final container = AppScope.read(context);
    if (container == null ||
        _selected.isEmpty ||
        _bulkBusy ||
        _unprotectConfirming) {
      return;
    }
    // Snapshot: only apps that are protected now can lose protection, and
    // the confirmation covers exactly this set.
    final Set<String> targets = _selected.where(_protected.contains).toSet();
    final NavigatorState navigator = Navigator.of(context);
    setState(() => _bulkBusy = true);

    UnprotectAuthorization? authorization;
    if (targets.isNotEmpty) {
      _unprotectConfirming = true;
      final UnprotectRequestResult request;
      try {
        request = await requestUnprotectAuthorization(
          navigator: navigator,
          credentials: container.auth,
          packages: targets,
        );
      } finally {
        _unprotectConfirming = false;
      }
      if (!mounted) {
        return; // torn down: nothing was removed
      }
      authorization = request.authorization;
      if (authorization == null) {
        setState(() => _bulkBusy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppsScreen.unprotectDeniedMessage(request.denial!)),
          ),
        );
        return;
      }
    }

    int changed = 0;
    final Set<String> failed = <String>{};
    final Set<String> succeeded = <String>{};
    for (final String packageName in targets) {
      final result = await removeProtectionWith(
        authorization!,
        container.protectedApps,
        packageName,
      );
      if (result.isSuccess) {
        changed++;
        succeeded.add(packageName);
      } else {
        failed.add(packageName);
      }
    }

    if (changed > 0) {
      await container.protectionBootstrap.synchronize();
    }

    if (!mounted) {
      return;
    }
    _levels = Map<String, AppSecurityLevel>.of(_levels)
      ..removeWhere((String p, _) => succeeded.contains(p));
    if (failed.isNotEmpty) {
      setState(() {
        _protected = _protected.difference(succeeded);
        _recomputeVisible();
        _bulkBusy = false;
        _selected = failed;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppsScreen.bulkPartialFailure(failed.length))),
      );
      return;
    }

    setState(() {
      _protected = _protected.difference(targets);
      _recomputeVisible();
      _bulkBusy = false;
      _selectionMode = false;
      _selected = <String>{};
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppsScreen.bulkUnprotected(changed))),
    );
  }

  /// Phase 3E: marks one application Protected or Unprotected through the
  /// protected-apps repository (persisted; no locking yet).
  ///
  /// Optimistic: the list updates immediately and reverts with a snackbar
  /// when the repository rejects the change.
  ///
  /// CR-2: turning protection OFF first requires confirmation with the
  /// Smart App Lock PIN or pattern. The switch does not move until the
  /// credential is verified. Denial leaves the app protected. Turning
  /// protection ON needs no confirmation.
  Future<void> _toggleProtection(AppEntry app) async {
    final container = AppScope.read(context);
    if (container == null || _unprotectConfirming) {
      return;
    }
    final bool wasProtected = _protected.contains(app.packageName);
    UnprotectAuthorization? authorization;
    if (wasProtected) {
      final NavigatorState navigator = Navigator.of(context);
      _unprotectConfirming = true;
      final UnprotectRequestResult request;
      try {
        request = await requestUnprotectAuthorization(
          navigator: navigator,
          credentials: container.auth,
          packages: <String>{app.packageName},
        );
      } finally {
        _unprotectConfirming = false;
      }
      if (!mounted) {
        return; // torn down: nothing was removed
      }
      authorization = request.authorization;
      if (authorization == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppsScreen.unprotectDeniedMessage(request.denial!)),
          ),
        );
        return;
      }
      if (!_protected.contains(app.packageName)) {
        return; // already unprotected meanwhile: nothing to remove
      }
    }
    setState(() {
      wasProtected
          ? _protected.remove(app.packageName)
          : _protected.add(app.packageName);
      _recomputeVisible();
    });

    final result = wasProtected
        ? await removeProtectionWith(
            authorization!,
            container.protectedApps,
            app.packageName,
          )
        : await container.protectedApps.add(
            ProtectedApp(
              packageName: app.packageName,
              label: app.label,
              addedAt: DateTime.now(),
            ),
          );
    if (!mounted) {
      return;
    }
    if (result.isFailure) {
      setState(() {
        wasProtected
            ? _protected.add(app.packageName)
            : _protected.remove(app.packageName);
        _recomputeVisible();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AppsScreen.updateFailedMessage)),
      );
      return;
    }
    await container.protectionBootstrap.synchronize();
    if (!mounted) {
      return;
    }
    // Phase 8 / M1: an unprotected app's level is retired with its record;
    // a newly protected app shows its stored level (Standard when new).
    if (wasProtected) {
      setState(() => _levels = Map<String, AppSecurityLevel>.of(_levels)
        ..remove(app.packageName));
    } else {
      await _refreshProtection();
      if (!mounted) {
        return;
      }
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          wasProtected
              ? '${app.label}${AppsScreen.unprotectedSnack}'
              : '${app.label}${AppsScreen.protectedSnack}',
        ),
      ),
    );
  }

  /// Recomputes the visible list: the name query first, then the group
  /// filter. O(n) but only on user actions / data changes, never per frame.
  void _recomputeVisible() {
    List<AppEntry> base;
    if (_query.isEmpty) {
      base = _apps;
    } else {
      final String needle = _query.toLowerCase();
      base = _apps
          .where(
            (AppEntry app) => app.label.toLowerCase().contains(needle),
          )
          .toList(growable: false);
    }
    switch (_filter) {
      case AppsFilter.all:
        _visible = base;
      case AppsFilter.protected:
        _visible = base
            .where((AppEntry a) => _protected.contains(a.packageName))
            .toList(growable: false);
      case AppsFilter.unprotected:
        _visible = base
            .where((AppEntry a) => !_protected.contains(a.packageName))
            .toList(growable: false);
    }
    if (_extraFilter != _ExtraFilter.all) {
      _visible = _visible.where((AppEntry app) {
        final String pkg = app.packageName;
        return switch (_extraFilter) {
          _ExtraFilter.all => true,
          _ExtraFilter.newApps =>
            _reviewAvailable && !_reviewedApps.contains(pkg),
          _ExtraFilter.standard => _protected.contains(pkg) &&
              _levels[pkg] == AppSecurityLevel.standard,
          _ExtraFilter.sensitive => _protected.contains(pkg) &&
              _levels[pkg] == AppSecurityLevel.sensitive,
          _ExtraFilter.critical => _protected.contains(pkg) &&
              _levels[pkg] == AppSecurityLevel.critical,
        };
      }).toList(growable: false);
    }
  }

  /// Name-only filtered list — used solely by the filter-empty state to
  /// decide whether the QUERY (not the group) produced the empty result.
  List<AppEntry> get _nameFiltered {
    if (_query.isEmpty) {
      return _apps;
    }
    final String needle = _query.toLowerCase();
    return _apps
        .where(
          (AppEntry app) => app.label.toLowerCase().contains(needle),
        )
        .toList(growable: false);
  }

  bool get _isFiltered =>
      _query.isNotEmpty ||
      _filter != AppsFilter.all ||
      _extraFilter != _ExtraFilter.all;

  int get _newAppCount => _reviewAvailable
      ? _apps
          .where((AppEntry app) => !_reviewedApps.contains(app.packageName))
          .length
      : 0;

  /// Genuine per-segment counts (Stage 3: the approved filter chips show
  /// "All (44)" / "Protected (4)" / "Unprotected (40)"). Only rendered
  /// once the catalog is ready, so these are always real.
  int _countFor(AppsFilter filter) => switch (filter) {
        AppsFilter.all => _apps.length,
        AppsFilter.protected => _apps
            .where((AppEntry app) => _protected.contains(app.packageName))
            .length,
        AppsFilter.unprotected => _apps
            .where((AppEntry app) => !_protected.contains(app.packageName))
            .length,
      };

  Future<void> _load({bool refreshCatalog = false}) async {
    final int generation = ++_fetchGeneration;
    setState(() => _state = _LoadState.loading);

    final container = AppScope.read(context);
    if (container == null) {
      if (!mounted || generation != _fetchGeneration) {
        return;
      }
      setState(() => _state = _LoadState.error);
      return;
    }

    if (refreshCatalog) {
      final refreshed = await container.installedApps.refresh();
      if (!mounted || generation != _fetchGeneration) return;
      if (refreshed.isFailure) {
        setState(() => _state = _LoadState.error);
        return;
      }
    }
    final appsResult = await container.installedApps.getInstalledApps();
    if (!mounted || generation != _fetchGeneration) {
      return;
    }
    if (appsResult.isFailure) {
      setState(() => _state = _LoadState.error);
      return;
    }

    final protectedResult = await container.protectedApps.getProtectedApps();
    if (!mounted || generation != _fetchGeneration) {
      return;
    }
    if (protectedResult.isFailure) {
      // Never render an unknown protection set as "nothing protected".
      // That misrepresents persisted security state and lets subsequent
      // optimistic actions build on a false baseline.
      setState(() => _state = _LoadState.error);
      return;
    }
    final Set<String> protected =
        protectedResult.valueOrNull!.map((app) => app.packageName).toSet();
    final Set<String> dismissed = await _readDismissedSuggestions();
    if (!mounted || generation != _fetchGeneration) return;
    Set<String> reviewed = <String>{};
    bool reviewAvailable = false;
    // No Android package query can attest completeness, including when it
    // returns a valid-looking list. Only the controlled in-memory test source
    // is verified; never initialize or modify review state for unknown scans.
    final bool reviewCatalogUnverified =
        !container.reviewCatalogIsVerifiedForTesting;
    if (!reviewCatalogUnverified) {
      try {
        reviewed = await container.preferences.reviewedApps(
          appsResult.valueOrNull!
              .map((AppEntry app) => app.packageName)
              .toSet(),
          isCurrent: () => mounted && generation == _fetchGeneration,
        );
        reviewAvailable = true;
      } on Object {
        // Review is advisory: leave protection and the normal app list usable.
      }
    }
    if (!mounted || generation != _fetchGeneration) {
      return;
    }

    setState(() {
      _dismissedSuggestions = dismissed;
      _reviewedApps = reviewed;
      _reviewAvailable = reviewAvailable;
      _reviewCatalogUnverified = reviewCatalogUnverified;
      _apps = appsResult.valueOrNull!;
      _protected = protected;
      _levels = _levelsOf(protectedResult.valueOrNull!);
      _recomputeVisible();
      _state = _LoadState.ready;
    });
  }

  Future<void> _markVisibleReviewed() async {
    final container = AppScope.read(context);
    if (container == null ||
        !_reviewAvailable ||
        !container.reviewCatalogIsVerifiedForTesting ||
        _state != _LoadState.ready ||
        _reviewBusy ||
        _extraFilter != _ExtraFilter.newApps) {
      return;
    }
    // Acknowledge only the visible rows, never hidden search/filter results.
    final Set<String> packages =
        _visible.map((AppEntry a) => a.packageName).toSet();
    if (packages.isEmpty) return;
    final int generation = _fetchGeneration;
    setState(() => _reviewBusy = true);
    try {
      await container.preferences.markAppsReviewed(
        packages,
        isCurrent: () => mounted && generation == _fetchGeneration,
      );
      if (!mounted || generation != _fetchGeneration) return;
      setState(() {
        _reviewedApps = <String>{..._reviewedApps, ...packages};
        _recomputeVisible();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${packages.length} apps marked as reviewed.')),
      );
    } on Object {
      if (!mounted || generation != _fetchGeneration) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not save review status. Please try again.'),
      ));
    } finally {
      if (mounted) setState(() => _reviewBusy = false);
    }
  }

  /// Switches the list to the genuine "new apps to review" filter with
  /// the search cleared (shared by the header badge and the Stage-3
  /// review section — same behavior, no new capability).
  void _openReviewFilter() {
    if (_selectionMode) return;
    setState(() {
      _extraFilter = _ExtraFilter.newApps;
      _filter = AppsFilter.all;
      _searchController.clear();
      _query = '';
      _recomputeVisible();
    });
  }

  /// Stage 3 §7: compact premium presentation of the pending review work
  /// (genuine counts only; shown while anything is unreviewed).
  Widget _reviewSection(bool dark) {
    final Color accent =
        dark ? const Color(0xFF60A5FA) : const Color(0xFF0B48E8);
    return Container(
      key: const Key('apps_review_section'),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF0A1D43) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border:
            Border.all(color: context.dsColors.border.withValues(alpha: .7)),
      ),
      child: Row(
        children: <Widget>[
          PremiumIconTile(
            icon: Icons.new_releases_outlined,
            size: 40,
            accent: accent,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'New Apps to Review',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 15.5,
                        color: context.dsColors.textPrimary,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  _newAppCount == 1
                      ? '1 app waiting for review'
                      : '$_newAppCount apps waiting for review',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: context.dsColors.textSecondary,
                      ),
                ),
              ],
            ),
          ),
          TextButton(
            key: const Key('apps_review_section_action'),
            onPressed: _openReviewFilter,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 48),
              foregroundColor: accent,
              textStyle:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            child: const Text('Review'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final bool motion = !MediaQuery.disableAnimationsOf(context);
    final int visibleCount = _visible.length;
    final String countLabel = _isFiltered
        ? '$visibleCount / ${_apps.length}'
        : '${_apps.length} apps';
    // On large accessibility text the controls can exceed the viewport.
    // Keep them in their own vertical scroll area while retaining a lazy,
    // independently scrollable app list and never shrinking system text.
    final bool largeText = MediaQuery.textScalerOf(context).scale(14) >= 20;
    // Approved filters: the segmented control fits comfortably from 372dp
    // up; below that (360dp phones, 320dp) the three filters — counts
    // included — wrap onto their own rows so nothing is clipped.
    final bool useChips = largeText || MediaQuery.sizeOf(context).width < 372;
    final List<Widget> controls = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(
          DsSpacing.lg,
          DsSpacing.sm + 2,
          DsSpacing.lg,
          0,
        ),
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool stacked = constraints.maxWidth < 360 &&
                MediaQuery.textScalerOf(context).scale(14) > 17;
            // Stage 3 §10: lightweight cross-fade between the screen title
            // and the selection counter (distinct subtree keys, so no two
            // keyed titles ever coexist; skipped under reduced motion).
            final Widget titleContent = Semantics(
              header: true,
              child: Text(
                _selectionMode
                    ? AppsScreen.selectedCount(_selected.length)
                    : AppsScreen.title,
                key: _selectionMode ? const Key('apps_selection_title') : null,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      // Screen-heading role: 26-28sp, weight 700.
                      fontWeight: FontWeight.w700,
                      fontSize: 26,
                      color: context.dsColors.textPrimary,
                    ),
                textAlign: TextAlign.start,
              ),
            );
            final Widget title = motion
                ? AnimatedSwitcher(
                    // Left-aligned page heading: this SDK's
                    // AnimatedSwitcher exposes no alignment parameter — it
                    // stacks transition children centered by default. A
                    // layout stack anchored to the start keeps the short
                    // "Apps" heading (and its crossfade) left-aligned.
                    layoutBuilder:
                        (Widget? currentChild, List<Widget> previousChildren) =>
                            Stack(
                      alignment: Alignment.centerLeft,
                      children: <Widget>[
                        ...previousChildren,
                        if (currentChild != null) currentChild,
                      ],
                    ),
                    duration: const Duration(milliseconds: 150),
                    switchInCurve: Curves.easeOut,
                    switchOutCurve: Curves.easeIn,
                    child: KeyedSubtree(
                      key: ValueKey<String>(_selectionMode
                          ? 'apps_mode_selection'
                          : 'apps_mode_header'),
                      child: titleContent,
                    ),
                  )
                : titleContent;
            final List<Widget> actions = <Widget>[
              if (_selectionMode)
                IconButton(
                  key: const Key('apps_selection_filters'),
                  tooltip: _selectionFiltersExpanded
                      ? 'Hide filters'
                      : 'Show filters',
                  onPressed: () => setState(() =>
                      _selectionFiltersExpanded = !_selectionFiltersExpanded),
                  icon: Icon(_selectionFiltersExpanded
                      ? Icons.filter_list_off_rounded
                      : Icons.tune_rounded),
                ),
              if (_state == _LoadState.ready) ...<Widget>[
                TextButton(
                  key: const Key('apps_select_button'),
                  onPressed:
                      _selectionMode ? _exitSelectionMode : _enterSelectionMode,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    foregroundColor: dark
                        ? const Color(0xFF60A5FA)
                        : const Color(0xFF0B48E8),
                    textStyle: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  child: Text(_selectionMode
                      ? AppsScreen.cancelLabel
                      : AppsScreen.selectLabel),
                ),
              ],
            ];
            if (stacked && actions.isNotEmpty) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  title,
                  if (largeText)
                    Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: actions,
                    )
                  else
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: actions,
                    ),
                ],
              );
            }
            return Row(children: <Widget>[Expanded(child: title), ...actions]);
          },
        ),
      ),
      if (!_selectionMode)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            DsSpacing.lg,
            DsSpacing.xs,
            DsSpacing.lg,
            DsSpacing.sm,
          ),
          child: Text(
            AppsScreen.description,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: context.dsColors.textSecondary,
                ),
          ),
        ),
      if (!_selectionMode || _selectionFiltersExpanded) ...<Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(
            DsSpacing.lg,
            DsSpacing.sm,
            DsSpacing.lg,
            DsSpacing.sm,
          ),
          child: DsTextField(
            key: const Key('apps_search_field'),
            controller: _searchController,
            borderRadius: 24,
            fillColor: dark ? const Color(0xFF0A1D43) : Colors.white,
            hint: AppsScreen.searchHint,
            leadingIcon: Icon(Icons.search,
                color: context.dsColors.textSecondary, size: 20),
            trailingIcon: _query.isEmpty
                ? null
                : IconButton(
                    key: const Key('apps_search_clear'),
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close),
                    onPressed: _clearSearch,
                  ),
            onChanged: _onSearchChanged,
          ),
        ),
        if (_state == _LoadState.ready)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              DsSpacing.lg,
              0,
              DsSpacing.lg,
              DsSpacing.sm,
            ),
            child: useChips
                ? Wrap(
                    spacing: DsSpacing.xs,
                    runSpacing: DsSpacing.xs,
                    children: <Widget>[
                      for (final AppsFilter filter in AppsFilter.values)
                        ChoiceChip(
                          key: Key('apps_status_${filter.name}'),
                          showCheckmark: false,
                          // Readable selected foreground: solid electric
                          // blue fill with white label (never blue-on-blue).
                          selectedColor: const Color(0xFF0B48E8),
                          backgroundColor:
                              dark ? const Color(0xFF0A1D43) : Colors.white,
                          side: BorderSide(
                              color: context.dsColors.border
                                  .withValues(alpha: .7)),
                          label: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                filter.label,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: _filter == filter
                                      ? Colors.white
                                      : context.dsColors.textPrimary,
                                ),
                              ),
                              const SizedBox(width: 3),
                              Text(
                                '(${_countFor(filter)})',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: _filter == filter
                                      ? Colors.white
                                      : context.dsColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                          selected: _filter == filter,
                          onSelected: (_) => _setFilter(filter),
                        ),
                    ],
                  )
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DsSegmented<AppsFilter>(
                      segments: <DsSegment<AppsFilter>>[
                        for (final AppsFilter filter in AppsFilter.values)
                          DsSegment<AppsFilter>(
                            value: filter,
                            label: filter.label,
                            count: _countFor(filter),
                          ),
                      ],
                      selected: _filter,
                      onSelected: _setFilter,
                      // Approved concept: solid electric-blue selection on
                      // a navy track; icy ink on the unselected segments.
                      style: ButtonStyle(
                        padding:
                            const WidgetStatePropertyAll<EdgeInsetsGeometry>(
                                EdgeInsets.symmetric(horizontal: 10)),
                        textStyle: WidgetStatePropertyAll<TextStyle?>(
                          // Fits All/Protected/Unprotected with counts on a
                          // 360dp screen without clipping; button role
                          // weight (600), never 800.
                          Theme.of(context).textTheme.labelLarge?.copyWith(
                              fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        backgroundColor:
                            WidgetStateProperty.resolveWith<Color?>((states) =>
                                states.contains(WidgetState.selected)
                                    ? const Color(0xFF0B48E8)
                                    : (dark
                                        ? const Color(0xFF0A1D43)
                                        : Colors.white)),
                        foregroundColor:
                            WidgetStateProperty.resolveWith<Color?>((states) =>
                                states.contains(WidgetState.selected)
                                    ? Colors.white
                                    : context.dsColors.textPrimary),
                        side: WidgetStateProperty.resolveWith<BorderSide?>(
                            (states) => BorderSide(
                                  color: context.dsColors.border
                                      .withValues(alpha: .7),
                                )),
                      ),
                    ),
                  ),
          ),
        if (_state == _LoadState.ready)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: DsSpacing.lg),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: dark ? const Color(0xFF0A1D43) : Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                          color: context.dsColors.border.withValues(alpha: .7)),
                    ),
                    child: DropdownButtonHideUnderline(
                        child: DropdownButton<_ExtraFilter>(
                      key: const Key('apps_extra_filter'),
                      isExpanded: true,
                      itemHeight: largeText ? null : kMinInteractiveDimension,
                      value: _extraFilter,
                      items: <DropdownMenuItem<_ExtraFilter>>[
                        for (final _ExtraFilter filter in _ExtraFilter.values)
                          DropdownMenuItem<_ExtraFilter>(
                            value: filter,
                            child: Text(
                              filter.label,
                              overflow:
                                  largeText ? null : TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: _selectionMode
                          ? null
                          : (filter) {
                              if (filter == null) return;
                              setState(() {
                                _extraFilter = filter;
                                _recomputeVisible();
                              });
                            },
                    )),
                  ),
                ),
                if (!largeText &&
                    (_isFiltered || _searchController.text.isNotEmpty))
                  Tooltip(
                    message: 'Reset all filters',
                    child: TextButton(
                      key: const Key('apps_reset_filters'),
                      onPressed: _selectionMode || _bulkBusy || _reviewBusy
                          ? null
                          : _showAll,
                      child: const Text('Reset'),
                    ),
                  ),
                if (_newAppCount > 0 && _extraFilter != _ExtraFilter.newApps)
                  IconButton(
                    key: const Key('apps_new_badge'),
                    tooltip: 'Review $_newAppCount new apps',
                    onPressed: _selectionMode ? null : _openReviewFilter,
                    icon: Badge(
                      label: Text('$_newAppCount'),
                      child: const Icon(Icons.new_releases_outlined),
                    ),
                  ),
                IconButton(
                  key: const Key('apps_refresh'),
                  tooltip: 'Refresh installed apps',
                  onPressed: _canRefreshCatalog
                      ? () => _load(refreshCatalog: true)
                      : null,
                  // Stage 3: the approved circular refresh control.
                  style: IconButton.styleFrom(
                    backgroundColor:
                        dark ? const Color(0xFF0A1D43) : Colors.white,
                    foregroundColor: context.dsColors.textPrimary,
                    side: BorderSide(
                      color: context.dsColors.border.withValues(alpha: .7),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.refresh, size: 20),
                ),
              ],
            ),
          ),
      ],
      if (_selectionMode && _isFiltered && !_selectionFiltersExpanded)
        Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: DsSpacing.lg, vertical: DsSpacing.xs),
          child: Text(
            'Filters active · $visibleCount of ${_apps.length} shown',
            key: const Key('apps_selection_filter_summary'),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: context.dsColors.textSecondary,
                ),
          ),
        ),
      // Stage 3: the same honest summary outside selection mode, so an
      // active search/filter combination is always visible (spec §4).
      if (!_selectionMode && _state == _LoadState.ready && _isFiltered)
        Padding(
          padding: const EdgeInsets.fromLTRB(
              DsSpacing.lg, 0, DsSpacing.lg, DsSpacing.xs),
          child: Text(
            'Filters active · $visibleCount of ${_apps.length} shown',
            key: const Key('apps_filter_summary'),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: context.dsColors.textSecondary,
                ),
          ),
        ),
      if ((largeText || (_selectionMode && !_selectionFiltersExpanded)) &&
          (_isFiltered || _searchController.text.isNotEmpty))
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: DsSpacing.lg),
          child: Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              key: const Key('apps_reset_filters'),
              onPressed:
                  _selectionMode || _bulkBusy || _reviewBusy ? null : _showAll,
              child: const Text('Reset all filters'),
            ),
          ),
        ),
      if (_state == _LoadState.ready &&
          _extraFilter == _ExtraFilter.newApps &&
          _reviewAvailable &&
          _visible.isNotEmpty &&
          !_selectionMode)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: DsSpacing.lg),
          child: Align(
            alignment: Alignment.centerRight,
            child: largeText
                ? TextButton(
                    key: const Key('apps_mark_reviewed'),
                    onPressed: _reviewBusy ? null : _markVisibleReviewed,
                    child: const Text('Mark shown reviewed',
                        textAlign: TextAlign.end),
                  )
                : TextButton.icon(
                    key: const Key('apps_mark_reviewed'),
                    onPressed: _reviewBusy ? null : _markVisibleReviewed,
                    icon: const Icon(Icons.done_all),
                    label: const Text('Mark shown reviewed'),
                  ),
          ),
        ),
      if (largeText && _selectionMode && _state == _LoadState.ready)
        _buildBulkBar(largeText: true),
      // Stage 3 §7: compact "New Apps to Review" section when genuine
      // unreviewed apps exist (same data and actions as before).
      if (_state == _LoadState.ready &&
          !_selectionMode &&
          _reviewAvailable &&
          _newAppCount > 0 &&
          _extraFilter != _ExtraFilter.newApps)
        Padding(
          padding: const EdgeInsets.fromLTRB(
              DsSpacing.lg, DsSpacing.xs, DsSpacing.lg, DsSpacing.sm),
          child: motion
              ? AnimatedSwitcher(
                  duration: const Duration(milliseconds: 160),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder:
                      (Widget child, Animation<double> animation) =>
                          FadeTransition(
                    opacity: animation,
                    child: child,
                  ),
                  child: _reviewSection(dark),
                )
              : _reviewSection(dark),
        ),
      if (_state == _LoadState.ready && !_selectionMode)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Row(children: <Widget>[
            Expanded(
                child: Text('Your apps',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          color: context.dsColors.textPrimary,
                        ))),
            Text(countLabel,
                key: const Key('apps_visible_count'),
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: context.dsColors.textSecondary)),
          ]),
        ),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
          gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        // Stage 3: approved identity — midnight navy (dark) and the cool
        // icy-white counterpart (light). Legacy teal-navy removed.
        colors: dark
            ? const <Color>[Color(0xFF061638), Color(0xFF030D27)]
            : const <Color>[Color(0xFFF2F6FC), Color(0xFFECEFF8)],
      )),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (largeText)
              Flexible(
                flex: 3,
                child: SingleChildScrollView(
                  key: const Key('apps_controls_scroll'),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: controls,
                  ),
                ),
              )
            else
              ...controls,
            Expanded(flex: largeText ? 2 : 1, child: _buildBody(largeText)),
            if (!largeText && _selectionMode && _state == _LoadState.ready)
              _buildBulkBar(),
          ],
        ),
      ),
    );
  }

  /// Bottom action bar shown only in selection mode (Phase 3G).
  Widget _buildBulkBar({bool largeText = false}) {
    final DsPalette palette = context.dsColors;
    final bool nothingSelected = _selected.isEmpty;
    if (largeText) {
      return Padding(
        padding: const EdgeInsets.all(DsSpacing.lg),
        child: Wrap(
          spacing: DsSpacing.sm,
          runSpacing: DsSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            TextButton(
              key: const Key('apps_select_all'),
              onPressed: _bulkBusy ? null : _selectAllVisible,
              child: Text(
                  _isFiltered ? 'Select shown' : AppsScreen.selectAllLabel),
            ),
            OutlinedButton(
              key: const Key('apps_bulk_unprotect'),
              onPressed: (nothingSelected || _bulkBusy) ? null : _bulkUnprotect,
              child: const Text(AppsScreen.unprotectBulkLabel),
            ),
            FilledButton(
              key: const Key('apps_bulk_protect'),
              onPressed: (nothingSelected || _bulkBusy) ? null : _bulkProtect,
              child: const Text(AppsScreen.protectBulkLabel),
            ),
          ],
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(
          top: BorderSide(color: palette.border.withValues(alpha: 0.6)),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(
        DsSpacing.lg,
        DsSpacing.sm,
        DsSpacing.lg,
        DsSpacing.sm,
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TextButton(
                    key: const Key('apps_select_all'),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: _bulkBusy ? null : _selectAllVisible,
                    child: Text(_isFiltered
                        ? 'Select shown'
                        : AppsScreen.selectAllLabel),
                  ),
                ],
              ),
            ),
            const SizedBox(width: DsSpacing.md),
            DsButton(
              key: const Key('apps_bulk_unprotect'),
              label: AppsScreen.unprotectBulkLabel,
              variant: DsButtonVariant.outline,
              size: DsButtonSize.small,
              onPressed: (nothingSelected || _bulkBusy) ? null : _bulkUnprotect,
            ),
            const SizedBox(width: DsSpacing.sm),
            DsButton(
              key: const Key('apps_bulk_protect'),
              label: AppsScreen.protectBulkLabel,
              size: DsButtonSize.small,
              onPressed: (nothingSelected || _bulkBusy) ? null : _bulkProtect,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(bool largeText) {
    switch (_state) {
      case _LoadState.loading:
        return const Center(
          child: CircularProgressIndicator(strokeWidth: 2.5),
        );
      case _LoadState.error:
        return _MessageCard(
          icon: Icons.error_outline,
          // Stage 3 §8: corrected Stage-2 artwork for the genuine
          // failure state (warning semantics preserved).
          asset: 'assets/premium_3d/art_error.png',
          title: AppsScreen.errorTitle,
          message: AppsScreen.unavailableMessage,
          actionLabel: AppsScreen.retryLabel,
          onAction: _load,
        );
      case _LoadState.ready:
        if (_extraFilter == _ExtraFilter.newApps && !_reviewAvailable) {
          return _buildFilterEmptyState();
        }
        if (_apps.isEmpty) {
          return _MessageCard(
            icon: Icons.apps_outage,
            // Genuine "nothing to show" — the corrected Stage-2 open-box
            // illustration (solid tiles, clean transparency).
            asset: 'assets/premium_3d/art_empty_apps.png',
            title: AppsScreen.emptyTitle,
            message: AppsScreen.emptyMessage,
            actionLabel: AppsScreen.retryLabel,
            onAction: _load,
          );
        }
        final List<AppEntry> visible = _visible;
        if (visible.isEmpty) {
          return _buildFilterEmptyState();
        }
        final container = AppScope.read(context);
        final repository = container?.installedApps;
        final bool dark = Theme.of(context).brightness == Brightness.dark;
        // Stage 3: approved compact rounded-card treatment (navy card on
        // the midnight canvas; white card on the icy light canvas).
        final Color rowSurface = dark ? const Color(0xFF0A1D43) : Colors.white;
        final Color rowBorder = context.dsColors.border.withValues(alpha: .7);
        return ListView.builder(
          key: const Key('apps_catalog_list'),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, DsSpacing.xl),
          // Uniform two-line ListTile rows: a fixed extent lets the
          // list skip per-row layout during fast scrolls (Phase 3H).
          itemExtent: largeText ? null : 72,
          itemCount: visible.length,
          itemBuilder: (BuildContext context, int index) {
            final AppEntry app = visible[index];
            final bool isProtected = _protected.contains(app.packageName);

            // Selection mode: checkbox row (the protection switch is
            // hidden — bulk actions decide the new state).
            if (_selectionMode) {
              return _AppRowSurface(
                  color: rowSurface,
                  borderColor: rowBorder,
                  child: ListTile(
                    key: Key('app_row_${app.packageName}'),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                    leading: repository == null
                        ? null
                        : AppIcon(
                            packageName: app.packageName,
                            repository: repository,
                            size: 42),
                    trailing: Checkbox(
                      key: Key('app_check_${app.packageName}'),
                      value: _selected.contains(app.packageName),
                      activeColor: context.dsColors.primary,
                      onChanged: (_) => _toggleSelected(app.packageName),
                    ),
                    title: Text(
                      app.label,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            // Card-title role: 15-17sp / w600.
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                            color: context.dsColors.textPrimary,
                          ),
                      // Important app names stay readable: wrap to a
                      // second line instead of ellipsis at normal scale.
                      maxLines: largeText ? null : 2,
                      overflow: largeText ? null : TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      isProtected
                          ? AppsScreen.protectedLabel
                          : AppsScreen.unlockedLabel,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: isProtected
                                ? context.dsColors.success
                                : context.dsColors.textSecondary,
                          ),
                    ),
                    onTap: () => _toggleSelected(app.packageName),
                  ));
            }

            // Phase 8 / M1: a protected row shows its stored level and a
            // tap opens the level picker; unprotected rows are unchanged.
            final AppSecurityLevel? level =
                isProtected ? _levels[app.packageName] : null;
            final bool levelSaving = _levelSaving.contains(app.packageName);
            final AppSecurityLevel? held =
                isProtected ? _heldLevel(app.packageName) : null;
            final SecurityRecommendation? suggestion =
                isProtected ? _suggestionFor(app.packageName) : null;
            final bool canChangeLevel =
                container != null && level != null && !levelSaving;
            return _AppRowSurface(
                color: rowSurface,
                borderColor: rowBorder,
                child: Semantics(
                  onTapHint: canChangeLevel ? AppsScreen.levelTapHint : null,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                    key: Key('app_tile_${app.packageName}'),
                    onTap: canChangeLevel ? () => _changeLevel(app) : null,
                    leading: repository == null
                        ? null
                        : AppIcon(
                            packageName: app.packageName,
                            repository: repository,
                          ),
                    title: Text(
                      app.label,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            // Card-title role: 15-17sp / w600.
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                            color: context.dsColors.textPrimary,
                          ),
                      // Important app names stay readable: wrap to a
                      // second line instead of ellipsis at normal scale.
                      maxLines: largeText ? null : 2,
                      overflow: largeText ? null : TextOverflow.ellipsis,
                    ),
                    // Status text sits under the name; the trailing switch is
                    // the explicit Protected/Unprotected toggle (Phase 3E).
                    subtitle: largeText
                        ? Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              Text(
                                isProtected
                                    ? AppsScreen.protectedLabel
                                    : AppsScreen.unlockedLabel,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: isProtected
                                          ? context.dsColors.success
                                          : context.dsColors.textSecondary,
                                    ),
                              ),
                              if (isProtected && (levelSaving || level != null))
                                Text(
                                  levelSaving
                                      ? AppsScreen.levelSavingSuffix
                                      : AppsScreen.levelSuffix(level!),
                                  key: Key('app_level_${app.packageName}'),
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        // Stage 3 §5: centralized level ink
                                        // (readable in both themes) while the
                                        // exact " · Level" text is preserved.
                                        color: levelSaving
                                            ? context.dsColors.textSecondary
                                            : AppLevelColors.ink(
                                                level!,
                                                Theme.of(context).brightness,
                                              ),
                                      ),
                                ),
                              if (isProtected && !levelSaving && held != null)
                                Text(AppsScreen.levelHeldSuffix(held),
                                    key: Key(
                                        'app_level_held_${app.packageName}'),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: context.dsColors.warning,
                                        )),
                              if (isProtected &&
                                  !levelSaving &&
                                  suggestion != null)
                                Semantics(
                                  label: AppsScreen.suggestionSemantics(
                                      suggestion.level),
                                  child: Icon(Icons.tips_and_updates_outlined,
                                      key: Key(
                                          'app_suggestion_${app.packageName}'),
                                      size: 16,
                                      color: context.dsColors.primary),
                                ),
                            ],
                          )
                        : Row(
                            children: <Widget>[
                              Text(
                                isProtected
                                    ? AppsScreen.protectedLabel
                                    : AppsScreen.unlockedLabel,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: isProtected
                                          ? context.dsColors.success
                                          : context.dsColors.textSecondary,
                                    ),
                              ),
                              if (isProtected && (levelSaving || level != null))
                                Flexible(
                                  child: Text(
                                    levelSaving
                                        ? AppsScreen.levelSavingSuffix
                                        : AppsScreen.levelSuffix(level!),
                                    key: Key('app_level_${app.packageName}'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: levelSaving
                                              ? context.dsColors.textSecondary
                                              : AppLevelColors.ink(
                                                  level!,
                                                  Theme.of(context).brightness,
                                                ),
                                        ),
                                  ),
                                ),
                              if (isProtected && !levelSaving && held != null)
                                Flexible(
                                  child: Text(
                                    AppsScreen.levelHeldSuffix(held),
                                    key: Key(
                                        'app_level_held_${app.packageName}'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                            color: context.dsColors.warning),
                                  ),
                                ),
                              if (isProtected &&
                                  !levelSaving &&
                                  suggestion != null)
                                Padding(
                                  padding:
                                      const EdgeInsets.only(left: DsSpacing.xs),
                                  child: Semantics(
                                    label: AppsScreen.suggestionSemantics(
                                        suggestion.level),
                                    child: Icon(
                                      Icons.tips_and_updates_outlined,
                                      key: Key(
                                          'app_suggestion_${app.packageName}'),
                                      size: 16,
                                      color: context.dsColors.primary,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                    trailing: Switch(
                      key: Key('app_toggle_${app.packageName}'),
                      value: isProtected,
                      // Stage 3: premium electric-blue protection switch
                      // (genuine state only — never animated ahead of it).
                      activeThumbColor: context.dsColors.primary,
                      trackColor: WidgetStateProperty.resolveWith<Color?>(
                        (Set<WidgetState> states) =>
                            states.contains(WidgetState.selected)
                                ? context.dsColors.primary
                                : (dark
                                    ? const Color(0xFF26364D)
                                    : const Color(0xFFB7C3D6)),
                      ),
                      onChanged: container == null
                          ? null
                          : (_) => _toggleProtection(app),
                    ),
                  ),
                ));
          },
        );
    }
  }

  /// Distinguishes why the visible list is empty: the name query matched
  /// nothing, the query matches something but the group filter has no
  /// members, or the group filter is empty globally.
  Widget _buildFilterEmptyState() {
    if (_extraFilter == _ExtraFilter.newApps && !_reviewAvailable) {
      return _MessageCard(
        icon: Icons.error_outline,
        title: 'New apps unavailable',
        message: _reviewCatalogUnverified
            ? 'The app list cannot be verified as complete, so review is paused. '
                'Saved review data and protection are unchanged.'
            : 'Could not read or save the review list. Protection is unchanged.',
        actionLabel: _reviewCatalogUnverified ? null : AppsScreen.retryLabel,
        onAction:
            _reviewCatalogUnverified ? null : () => _load(refreshCatalog: true),
      );
    }
    if (_query.isNotEmpty && _nameFiltered.isEmpty) {
      return _MessageCard(
        icon: Icons.search_off,
        title: AppsScreen.noMatchTitle,
        message: AppsScreen.noMatchMessage,
        actionLabel: AppsScreen.clearSearchLabel,
        onAction: _clearSearch,
      );
    }
    if (_query.isNotEmpty) {
      // The query matches apps, but none of them are in the active group:
      // clear the query to see them again.
      return _MessageCard(
        icon: Icons.filter_alt_off,
        title: AppsScreen.noMatchTitle,
        message: AppsScreen.noMatchMessage,
        actionLabel: AppsScreen.clearSearchLabel,
        onAction: _clearSearch,
      );
    }
    if (_extraFilter != _ExtraFilter.all) {
      final bool isNew = _extraFilter == _ExtraFilter.newApps;
      return _MessageCard(
        icon: isNew ? Icons.new_releases_outlined : Icons.filter_alt_off,
        title: isNew ? 'No new apps to review' : 'No apps at this saved level',
        message: isNew
            ? 'Newly discovered apps appear here until you mark them reviewed.'
            : 'Only protected apps with the selected saved level are shown.',
        actionLabel: AppsScreen.showAllLabel,
        onAction: _showAll,
      );
    }
    final bool protectedFilter = _filter == AppsFilter.protected;
    return _MessageCard(
      icon: protectedFilter ? Icons.lock_outline : Icons.lock_open,
      title: protectedFilter
          ? AppsScreen.noProtectedTitle
          : AppsScreen.allProtectedTitle,
      message: protectedFilter
          ? AppsScreen.noProtectedMessage
          : AppsScreen.allProtectedMessage,
      actionLabel: AppsScreen.showAllLabel,
      onAction: _showAll,
    );
  }
}

/// Polished row container; the child keeps the original action and semantics.
class _AppRowSurface extends StatelessWidget {
  const _AppRowSurface(
      {required this.color, required this.borderColor, required this.child});
  final Color color;
  final Color borderColor;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 5),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Material(type: MaterialType.transparency, child: child),
        ),
      );
}

/// Centered message card for error and empty states.
class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.icon,
    required this.title,
    required this.message,
    this.asset,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;

  /// Optional corrected Stage-2 illustration (compact, transparent PNG)
  /// used where the state has genuine artwork; falls back to [icon].
  final String? asset;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final DsPalette palette = context.dsColors;
    return Center(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(DsSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (asset != null)
                ExcludeSemantics(
                  child: Image.asset(
                    asset!,
                    width: 132,
                    height: 132,
                    fit: BoxFit.contain,
                    cacheWidth:
                        (132 * MediaQuery.devicePixelRatioOf(context)).round(),
                    filterQuality: FilterQuality.medium,
                  ),
                )
              else
                PremiumIconTile(icon: icon, size: 64),
              const SizedBox(height: DsSpacing.lg),
              Text(
                title,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: DsSpacing.xs),
              Text(
                message,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: palette.textSecondary,
                    ),
                textAlign: TextAlign.center,
              ),
              if (actionLabel != null) ...<Widget>[
                const SizedBox(height: DsSpacing.lg),
                if (MediaQuery.textScalerOf(context).scale(14) >= 20)
                  OutlinedButton(
                    onPressed: onAction,
                    child: Text(actionLabel!, textAlign: TextAlign.center),
                  )
                else
                  DsButton(
                    label: actionLabel!,
                    variant: DsButtonVariant.outline,
                    size: DsButtonSize.small,
                    onPressed: onAction,
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
