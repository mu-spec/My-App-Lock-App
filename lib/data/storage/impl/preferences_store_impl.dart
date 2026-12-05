import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import '../key_value_store.dart';
import '../preferences_store.dart';

/// [PreferencesStore] over any [KeyValueStore] (production or in-memory).
class PreferencesStoreImpl implements PreferencesStore {
  PreferencesStoreImpl(this._store);

  final KeyValueStore _store;

  @override
  Future<bool> isOnboardingCompleted() async =>
      await _store.getBool(AppPrefKeys.onboardingCompleted) ?? false;

  @override
  Future<void> setOnboardingCompleted(bool completed) =>
      _store.setBool(AppPrefKeys.onboardingCompleted, completed);

  @override
  Future<String?> getThemeMode() => _store.getString(AppPrefKeys.themeMode);

  @override
  Future<void> setThemeMode(String mode) =>
      _store.setString(AppPrefKeys.themeMode, mode);

  @override
  Future<String?> getLanguageCode() =>
      _store.getString(AppPrefKeys.languageCode);

  @override
  Future<void> setLanguageCode(String code) =>
      _store.setString(AppPrefKeys.languageCode, code);

  @override
  Future<bool> areNotificationsEnabled() async =>
      await _store.getBool(AppPrefKeys.notificationsEnabled) ?? true;

  @override
  Future<void> setNotificationsEnabled(bool enabled) =>
      _store.setBool(AppPrefKeys.notificationsEnabled, enabled);

  @override
  Future<String?> getLastActiveProfileId() =>
      _store.getString(AppPrefKeys.lastActiveProfileId);

  @override
  Future<void> setLastActiveProfileId(String profileId) =>
      _store.setString(AppPrefKeys.lastActiveProfileId, profileId);

  @override
  Future<bool> wasCapabilityEverGranted(String kindName) async =>
      await _store.getBool(AppPrefKeys.capabilityEverGranted(kindName)) ??
      false;

  @override
  Future<void> markCapabilityEverGranted(String kindName) =>
      _store.setBool(AppPrefKeys.capabilityEverGranted(kindName), true);

  @override
  Future<Set<String>> getDismissedSecurityRecommendations() async {
    final String? raw =
        await _store.getString(AppPrefKeys.dismissedSecurityRecommendations);
    if (raw == null || raw.isEmpty) return <String>{};
    return raw.split('\n').where((String k) => k.isNotEmpty).toSet();
  }

  /// Completes only once the dismissal is saved; throws otherwise.
  ///
  /// Phase 9 / M3: on a failed save the previous value is written back
  /// (best effort). Both `shared_preferences` and Android keep a value in
  /// memory even when its disk write fails; without this, the unsaved
  /// dismissal would still be read back in this process (or flushed by a
  /// later write) and then reappear, or not, after a restart.
  @override
  Future<void> dismissSecurityRecommendation(String key) async {
    if (key.isEmpty || key.contains('\n')) return;
    const String prefKey = AppPrefKeys.dismissedSecurityRecommendations;
    final String? previous = await _store.getString(prefKey);
    final Set<String> keys = await getDismissedSecurityRecommendations();
    if (!keys.add(key)) return;
    try {
      await _store.setString(prefKey, (keys.toList()..sort()).join('\n'));
    } catch (_) {
      try {
        if (previous == null) {
          await _store.remove(prefKey);
        } else {
          await _store.setString(prefKey, previous);
        }
      } catch (_) {
        // The original failure is what the caller must see.
      }
      rethrow;
    }
  }

  // Both operations are serialized on the single preferences instance. A
  // damaged or newer document is never silently replaced with a baseline.
  bool _reviewHeld = false;
  final Queue<Completer<void>> _reviewWaiters = Queue<Completer<void>>();

  Future<T> _reviewSerial<T>(Future<T> Function() action) async {
    if (_reviewHeld) {
      final Completer<void> waiter = Completer<void>();
      _reviewWaiters.add(waiter);
      await waiter.future;
    } else {
      _reviewHeld = true;
    }
    try {
      return await action();
    } finally {
      if (_reviewWaiters.isEmpty) {
        _reviewHeld = false;
      } else {
        _reviewWaiters.removeFirst().complete();
      }
    }
  }

  Set<String> _decodeReviewed(String raw) {
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map || decoded['v'] != 1 || decoded['apps'] is! List) {
      throw const FormatException('Invalid reviewed-apps record');
    }
    final List<dynamic> list = decoded['apps'] as List<dynamic>;
    if (list.length > 10000 ||
        list.any((dynamic p) => p is! String || p.isEmpty || p.length > 255)) {
      throw const FormatException('Invalid reviewed-apps list');
    }
    return list.cast<String>().toSet();
  }

  Future<void> _saveReviewed(Set<String> packages, String? previous) async {
    if (packages.length > 10000 ||
        packages.any((String p) => p.isEmpty || p.length > 255)) {
      throw const FormatException('Invalid reviewed-apps list');
    }
    final String value = jsonEncode(<String, Object>{
      'v': 1,
      'apps': packages.toList()..sort(),
    });
    try {
      await _store.setString(AppPrefKeys.reviewedApps, value);
    } catch (_) {
      // Some stores update their in-memory cache even on a failed disk write.
      try {
        if (previous == null) {
          await _store.remove(AppPrefKeys.reviewedApps);
        } else {
          await _store.setString(AppPrefKeys.reviewedApps, previous);
        }
      } catch (_) {
        // Preserve the original error.
      }
      rethrow;
    }
  }

  /// Cancellation can prevent a write from starting, but cannot revoke a
  /// key-value write once it has been handed to the underlying store.
  void _requireReviewCurrent(bool Function()? isCurrent) {
    if (isCurrent != null && !isCurrent()) {
      throw StateError('Review request is no longer current');
    }
  }

  @override
  Future<Set<String>> reviewedApps(Set<String> initialCatalog,
          {bool Function()? isCurrent}) =>
      _reviewSerial(() async {
        _requireReviewCurrent(isCurrent);
        final String? raw = await _store.getString(AppPrefKeys.reviewedApps);
        _requireReviewCurrent(isCurrent);
        if (raw != null) return _decodeReviewed(raw);
        final Set<String> initial = Set<String>.of(initialCatalog);
        await _saveReviewed(initial, null);
        return initial;
      });

  @override
  Future<void> markAppsReviewed(Set<String> packages,
          {bool Function()? isCurrent}) =>
      _reviewSerial(() async {
        _requireReviewCurrent(isCurrent);
        final String? raw = await _store.getString(AppPrefKeys.reviewedApps);
        _requireReviewCurrent(isCurrent);
        if (raw == null) throw StateError('Review baseline is unavailable');
        final Set<String> reviewed = _decodeReviewed(raw)..addAll(packages);
        await _saveReviewed(reviewed, raw);
      });

  @override
  Future<void> clearAll() => _store.clear();
}
