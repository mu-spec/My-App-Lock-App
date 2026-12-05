/// Well-known keys for the preferences tier ([KeyValueStore]).
abstract final class AppPrefKeys {
  static const String onboardingCompleted = 'pref.onboarding.completed';
  static const String themeMode = 'pref.theme.mode';
  static const String languageCode = 'pref.language.code';
  static const String notificationsEnabled = 'pref.notifications.enabled';
  static const String lastActiveProfileId = 'pref.profile.last_active_id';

  /// Prefix for the capability grant-history keys (Phase 4 UX: setup vs
  /// revocation distinction). One boolean per capability kind name.
  static const String capabilityEverGrantedPrefix =
      'pref.capability.ever_granted.';

  static String capabilityEverGranted(String kindName) =>
      '$capabilityEverGrantedPrefix$kindName';

  /// Phase 8 / M2 (8F): security-level suggestions the user dismissed,
  /// one `package@level` entry per line. Local only; never uploaded.
  static const String dismissedSecurityRecommendations =
      'pref.security_recommendation.dismissed';

  /// Package names already reviewed by the user, or present at first setup.
  /// Advisory, app-private plaintext; never used for protection decisions.
  static const String reviewedApps = 'pref.apps.reviewed';
}

/// Typed, app-level preferences facade.
///
/// Screens read/write app preferences exclusively through this interface —
/// never through raw storage keys. Preferences are lightweight, fire-and-
/// forget values (theme, onboarding, language); anything security-relevant
/// goes through [SecuritySettingsRepository] instead.
abstract interface class PreferencesStore {
  // Onboarding
  Future<bool> isOnboardingCompleted();
  Future<void> setOnboardingCompleted(bool completed);

  // Appearance
  Future<String?> getThemeMode();
  Future<void> setThemeMode(String mode);

  // Localization
  Future<String?> getLanguageCode();
  Future<void> setLanguageCode(String code);

  // Notifications
  Future<bool> areNotificationsEnabled();
  Future<void> setNotificationsEnabled(bool enabled);

  // Profiles (last used — the canonical active profile lives in the DB)
  Future<String?> getLastActiveProfileId();
  Future<void> setLastActiveProfileId(String profileId);

  // Capability grant history (Phase 4 UX). Records whether a required
  // capability was granted AT LEAST ONCE, so a currently-missing
  // capability can be classified as either first-install setup or a
  // post-grant revocation. Not sensitive — just a boolean per kind.
  Future<bool> wasCapabilityEverGranted(String kindName);
  Future<void> markCapabilityEverGranted(String kindName);

  /// Phase 8 / M2 (8F): dismissed security-level suggestions, as
  /// `package@level` keys (see `SecurityRecommendation.dismissalKey`).
  /// Advisory UI state only; it never affects how an app is locked.
  Future<Set<String>> getDismissedSecurityRecommendations();
  Future<void> dismissSecurityRecommendation(String key);

  /// Returns the reviewed baseline, initializing it from [initialCatalog].
  /// The caller must first verify the catalog is complete; a successful read
  /// alone does not establish this. Newly discovered packages stay new until
  /// explicitly reviewed.
  /// [isCurrent], when supplied, is checked after asynchronous waits and
  /// immediately before starting a baseline write.
  Future<Set<String>> reviewedApps(Set<String> initialCatalog,
      {bool Function()? isCurrent});

  /// Records packages explicitly reviewed from a verified complete catalog.
  /// The caller must enforce catalog verification. Does not change protection.
  /// [isCurrent] prevents starting a write after the caller becomes stale.
  Future<void> markAppsReviewed(Set<String> packages,
      {bool Function()? isCurrent});

  Future<void> clearAll();
}
