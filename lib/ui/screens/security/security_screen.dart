import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/app_container.dart';
import '../../../app/app_scope.dart';
import '../../../app/router.dart';
import '../../../data/repositories/lock_settings_repository.dart';
import '../../../data/storage/preferences_store.dart';
import '../../../design_system/design_system.dart';
import '../../../security/credentials/auth_type.dart';
import '../../../security/credentials/biometric_binding.dart';
import '../../../security/credentials/biometric_enablement.dart';
import '../../../security/credentials/credential_manager.dart';
import '../../../security/credentials/credential_state.dart';
import '../../../security/intruder/intruder_defense_settings.dart';
import '../../../security/intruder/intruder_evidence_service.dart';
import '../../../services/accessibility_lock_service.dart';
import '../../../services/capability_monitor.dart';
import '../../../services/installed_apps_service.dart';
import '../../../services/overlay_lock_service.dart';
import '../../../utilities/result.dart';
import '../../widgets/secure_storage_unavailable.dart';
import '../../widgets/premium_icon_tile.dart';
import 'advanced_protection_screen.dart';
import 'app_credential_verification.dart';
import 'intruder_settings_screen.dart';
import 'notification_privacy_screen.dart';
import 'security_center_section.dart';
import 'security_timeline_screen.dart';

/// Security tab — the authentication settings surface (Phase 2K).
///
/// Lets the user:
///  * set up or **change the PIN** (verify current → set new),
///  * set up or **change the pattern**,
///  * enable/disable **biometric unlock** (2J, real capability checks),
///  * configure the **randomized keypad** (2G),
///  * configure **pattern visibility** (2K).
///
/// The remaining rows (intruder selfie, ...) stay static until their
/// feature phases.
///
/// Phase 9 / M1: the tab opens with the [SecurityCenterSection] (Protection
/// Health, protected-app counts, Critical apps). It replaces the earlier
/// Phase 4 "Security status" banners, which classified health separately
/// from the Phase 7 Protection Health engine; the tab now shows one status
/// source only. The setup rows below (permissions, PIN, pattern) are
/// unchanged.
///
/// Phase 9 / M2: the Security Center also shows the Security Score; after
/// a re-lock grace change this screen bumps `settingsRevision` so the
/// score re-reads that setting.
class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key, this.isActive = true, this.onNavigate});

  /// Whether the Security tab is the visible tab (the shell keeps every tab
  /// alive). Drives the Security Center's refresh on tab return.
  final bool isActive;

  /// Main-shell tab switch, used by the Security Center's "Manage apps".
  final ValueChanged<int>? onNavigate;

  static const String description = 'Security Center';

  /// The Re-lock grace options (one definition, in the state below). Public
  /// so the Phase 9 / M3 re-lock recommendation is pinned to them by tests.
  static const List<(String, Duration)> graceOptions =
      _SecurityScreenState.graceOptions;

  /// H-3: shown when biometric hardware exists but no usable biometric is
  /// enrolled. A secure device lock alone never enables biometric unlock.
  static const String biometricNotEnrolledMessage =
      'No fingerprint or face unlock is enrolled on this device. '
      'Enroll one in Android Settings, then try again.';
  static const String biometricUnavailableMessage =
      'Biometric authentication is not available on this device.';

  /// H-3 F4: the primary app credential was not verified (Back, cancel,
  /// wrong credential, lockout) or changed before the save.
  static const String biometricNotEnabledMessage =
      'Biometric unlock was not enabled.';

  static const String randomizedTitle = 'Randomized keypad';
  static const String randomizedSubtitle =
      'Shuffle PIN digits on the unlock screen';

  static const String patternVisibilityTitle = 'Visible pattern';
  static const String patternVisibilitySubtitle =
      'Show the drawing trail while unlocking';

  static const String setPinTitle = 'Set up PIN';
  static const String changePinTitle = 'Change PIN';
  static const String setPatternTitle = 'Set up pattern';
  static const String changePatternTitle = 'Change pattern';
  static const String pinChangedMessage = 'PIN changed ✓';
  static const String patternChangedMessage = 'Pattern changed ✓';
  static const String couldNotSaveMessage = 'Could not save the setting.';

  // Phase 12 / M2: owner-only intruder defense controls.
  static const String intruderPhotoTitle = 'Intruder photo';
  static const String intruderPhotoSubtitle =
      'After repeated wrong PINs or patterns on a locked app, take one '
      'front-camera photo while the lock screen is open. Stored encrypted '
      'on this device only.';
  static const String intruderAlarmTitle = 'Intruder alarm';
  static const String intruderAlarmSubtitle =
      'Sound a 30-second alert after repeated wrong attempts. Respects Do '
      'Not Disturb and silent mode.';
  static const String intruderNotChangedMessage =
      'Not changed. Verify with your app PIN or pattern to change this.';
  static const String intruderCameraDeniedMessage =
      'Camera permission is required for intruder photos. Nothing was '
      'enabled.';
  static const String intruderUnavailableMessage =
      'Intruder protection settings could not be read on this device.';

  /// Phase 12 / M3 (R-4) — explicit consent before intruder photos are
  /// enabled (shown after owner verification, before any permission
  /// request).
  static const String intruderConsentTitle = 'Allow intruder photos?';
  static const String intruderConsentBody =
      'When someone enters the wrong PIN or pattern on a locked app the '
      'configured number of times, Smart App Lock takes ONE front-camera '
      'photo while its lock screen is open (Android shows the camera '
      'indicator). Photos are encrypted, stay on this device, are never '
      'uploaded or shared, and are deleted after 30 days. Only you can '
      'view or delete them, after verifying your app PIN or pattern. You '
      'can turn this off at any time; existing photos are kept until you '
      'delete them.';
  static const String intruderConsentDeclinedMessage =
      'Not enabled. Intruder photos stay off.';
  static const String intruderSettingsTitle = 'Intruder settings & photos';
  static const String intruderSettingsSubtitle =
      'Trigger threshold, camera permission status, stored photos';

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen>
    with WidgetsBindingObserver {
  StreamSubscription<CapabilityChange>? _capabilitySubscription;

  /// Cached settings (null while loading).
  bool? _randomized;
  bool? _patternVisible;
  bool _hasPin = false;
  // F-KEY-1 G-7: the last credential-state read failed.
  bool _credentialUnavailable = false;
  bool _hasPattern = false;
  bool _biometricEnrolled = false;

  /// Phase 12 / M2 intruder defense switches (false until loaded).
  bool _intruderPhoto = false;
  bool _intruderAlarm = false;
  bool _intruderWritable = false;
  bool _intruderBusy = false;

  /// H-3 F4: true while a biometric enable/disable is in progress, so a
  /// duplicate tap cannot start a second (stale) operation.
  bool _biometricBusy = false;

  /// Phase 4B: usage-access capability state (false until loaded).
  bool _usageAccessGranted = false;

  /// Phase 4C: accessibility fallback state (false until loaded).
  bool _accessibilityEnabled = false;

  /// Phase 4D: overlay (draw-over-apps) capability state (false until
  /// loaded).
  bool _overlayGranted = false;

  /// Phase 4 UX: persisted grant history per capability (false until the
  /// capability has been observed granted at least once). Combined with
  /// the LIVE state this distinguishes first-install setup (never
  /// granted) from revocation (previously granted, now missing).
  bool _accessibilityEverGranted = false;
  bool _overlayEverGranted = false;

  /// Phase 5L: the configured re-lock grace period in whole seconds.
  /// Zero = immediate re-lock. Null while loading.
  int? _graceSeconds;

  /// Phase 9 / M2: bumped after each grace change so the Security Center
  /// re-reads the score's settings input.
  int _settingsRevision = 0;

  /// Phase 9 / M3: a recommendation can bring an existing control into
  /// view (Authentication or Re-lock). Scrolling only; nothing changes.
  final ScrollController _scroll = ScrollController();
  final GlobalKey _authenticationKey = GlobalKey();
  final GlobalKey _relockKey = GlobalKey();
  final GlobalKey _permissionsKey = GlobalKey();

  /// Physical-device correction: the overview (assessment hero, grouped
  /// navigation, recommendation) stays compact; the detailed controls
  /// live behind an organized expandable panel. Default expanded keeps
  /// every existing destination and test flow intact — collapsing is a
  /// presentation choice only.
  bool _detailsExpanded = true;

  /// The grace options offered by the Re-lock section.
  static const List<(String, Duration)> graceOptions = <(String, Duration)>[
    ('Immediate', Duration.zero),
    ('30 seconds', Duration(seconds: 30)),
    ('1 minute', Duration(minutes: 1)),
    ('5 minutes', Duration(minutes: 5)),
  ];

  /// The current grace option's index (fallback: Immediate).
  int get _graceIndex {
    final int? seconds = _graceSeconds;
    if (seconds == null || seconds <= 0) {
      return 0;
    }
    for (int i = 0; i < graceOptions.length; i++) {
      if (graceOptions[i].$2.inSeconds == seconds) {
        return i;
      }
    }
    return 0;
  }

  /// A capability that was granted before and is now missing.
  bool get _hasRevokedCapability =>
      (!_overlayGranted && _overlayEverGranted) ||
      (!_accessibilityEnabled && _accessibilityEverGranted);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadStatus();
    // Phase 4F: a revoked capability (detected anywhere) marks the tab
    // and the next status reload reflects it.
    _capabilitySubscription =
        AppScope.read(context)?.capabilityMonitor.changes.listen(
      (change) {
        if (!mounted || change.state != CapabilityState.revoked) {
          return;
        }
        // Reload the live snapshot (permission rows and badge); the
        // Security Center re-checks Protection Health itself.
        _loadStatus();
      },
    );
  }

  @override
  void dispose() {
    _capabilitySubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    super.dispose();
  }

  /// Phase 4G repair: grants and revocations happen in the SYSTEM
  /// settings — when the app returns to the foreground the capability
  /// rows must reflect reality without an app restart. The setup flows
  /// and the capability monitor also refresh, but this keeps the
  /// Security tab itself current on every resume.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadStatus();
    }
  }

  Future<void> _loadStatus() async {
    final AppContainer? container = AppScope.read(context);
    if (container == null) {
      return; // no container in scope (pure widget tests)
    }
    final CredentialManager auth = container.auth;
    unawaited(_loadIntruderSettings(container));
    // Phase 4F repair: resolve the shared capability bridges BEFORE any
    // await — BuildContext must never be read across an async gap.
    final InstalledAppsService installedApps = container.installedAppsService;
    final AccessibilityLockService accessibility = container.accessibility;
    final OverlayLockService overlay = container.overlay;
    final PreferencesStore preferences = container.preferences;
    final LockSettingsRepository lockSettings = container.lockSettings;

    final Result<CredentialState> statusResult = await auth.status();
    if (!mounted) {
      return;
    }
    // F-KEY-1 G-7: an unreadable credential state is shown as such (never
    // as "no PIN / no pattern").
    if (_credentialUnavailable != statusResult.isFailure) {
      setState(() => _credentialUnavailable = statusResult.isFailure);
    }
    final CredentialState? state = statusResult.valueOrNull;
    if (state == null) {
      return;
    }
    // Phase 4B: usage-access capability state, read from the SAME shared
    // service the lock engine will use.
    bool usageAccessGranted = false;
    final Result<bool> usage = await installedApps.hasUsageAccess();
    usageAccessGranted = usage.isSuccess && usage.valueOrNull == true;
    // Phase 4C: accessibility fallback state from the shared bridge.
    bool accessibilityEnabled = false;
    final Result<bool> accessibilityState =
        await accessibility.isServiceEnabled();
    accessibilityEnabled =
        accessibilityState.isSuccess && accessibilityState.valueOrNull == true;
    // Phase 4D: overlay capability state from the shared bridge.
    bool overlayGranted = false;
    final Result<bool> overlayState = await overlay.canDrawOverlays();
    overlayGranted = overlayState.isSuccess && overlayState.valueOrNull == true;

    // Phase 4 UX: grant history — a capability observed granted is
    // recorded (idempotent) and counted as ever-granted; a missing
    // capability reads its persisted history to classify setup vs
    // revocation.
    if (usageAccessGranted) {
      await preferences.markCapabilityEverGranted('usageAccess');
    }
    bool accessibilityEver = accessibilityEnabled;
    if (accessibilityEnabled) {
      await preferences.markCapabilityEverGranted('accessibility');
    } else {
      accessibilityEver =
          await preferences.wasCapabilityEverGranted('accessibility');
    }
    bool overlayEver = overlayGranted;
    if (overlayGranted) {
      await preferences.markCapabilityEverGranted('overlay');
    } else {
      overlayEver = await preferences.wasCapabilityEverGranted('overlay');
    }

    // Phase 5L: the configured re-lock grace (fail-quiet: a storage
    // failure leaves the previous value in place).
    int? graceSeconds;
    final Result<Duration> grace = await lockSettings.getGracePeriod();
    if (grace.isSuccess) {
      final Duration period = grace.valueOrNull ?? Duration.zero;
      graceSeconds = period.isNegative ? 0 : period.inSeconds;
    }

    // Phase 4G: re-send the protection state to native on every load
    // (unchanged). Its health result is no longer shown here: the Security
    // Center displays the Phase 7 Protection Health report instead.
    await container.protectionBootstrap.synchronize();

    if (!mounted) {
      return;
    }
    setState(() {
      _randomized = state.randomizedKeypadEnabled;
      _patternVisible = state.patternVisibilityEnabled;
      _hasPin = state.hasEnrolled(AuthType.pin);
      _hasPattern = state.hasEnrolled(AuthType.pattern);
      _biometricEnrolled = state.hasEnrolled(AuthType.biometric);
      _usageAccessGranted = usageAccessGranted;
      _accessibilityEnabled = accessibilityEnabled;
      _overlayGranted = overlayGranted;
      _accessibilityEverGranted = accessibilityEver;
      _overlayEverGranted = overlayEver;
      if (graceSeconds != null) {
        _graceSeconds = graceSeconds;
      }
    });
  }

  // -- PIN / pattern lifecycle ----------------------------------------------

  Future<void> _onPinTap() async {
    if (!_hasPin) {
      // CR-3: adding a PIN goes through the change flow. It verifies an
      // EXISTING app credential first whenever one exists (initial
      // enrollment, with no credential at all, needs none). The setup
      // route itself would be refused by the credential manager's write
      // gate if a credential already exists.
      await Navigator.of(context).pushNamed(RouteNames.pinChange);
      // Refresh after the setup fall-through so the row flips to
      // "Change PIN" the moment a PIN now exists.
      if (mounted) {
        await _loadStatus();
      }
      return;
    }
    final bool? changed =
        await Navigator.of(context).pushNamed<bool>(RouteNames.pinChange);
    if (!mounted || changed != true) {
      return;
    }
    // Refresh credential state (e.g. a new PIN length) instead of showing
    // stale values.
    await _loadStatus();
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text(SecurityScreen.pinChangedMessage)),
    );
  }

  /// Phase 4B: opens the usage-access setup flow (detect → explain →
  /// settings → recheck), then refreshes the capability state.
  Future<void> _onUsageAccessTap() async {
    final container = AppScope.read(context);
    if (container == null) {
      return;
    }
    await Navigator.of(context).pushNamed(RouteNames.usageAccess);
    if (mounted) {
      await _loadStatus();
    }
  }

  /// Phase 4C: opens the accessibility setup flow (disclosure → system
  /// settings → recheck), then refreshes the capability state.
  Future<void> _onAccessibilityTap() async {
    final container = AppScope.read(context);
    if (container == null) {
      return;
    }
    await Navigator.of(context).pushNamed(RouteNames.accessibilitySetup);
    if (mounted) {
      await _loadStatus();
    }
  }

  /// Phase 4E: opens the centralized permission setup (Enabled / Action
  /// Required overview), then refreshes capability state.
  Future<void> _onPermissionSetupTap() async {
    final container = AppScope.read(context);
    if (container == null) {
      return;
    }
    await Navigator.of(context).pushNamed(RouteNames.permissionSetup);
    if (mounted) {
      await _loadStatus();
    }
  }

  /// Phase 4D: opens the overlay setup flow (disclosure → system
  /// settings → recheck), then refreshes the capability state.
  Future<void> _onOverlayTap() async {
    final container = AppScope.read(context);
    if (container == null) {
      return;
    }
    await Navigator.of(context).pushNamed(RouteNames.overlaySetup);
    if (mounted) {
      await _loadStatus();
    }
  }

  Future<void> _onPatternTap() async {
    if (!_hasPattern) {
      // CR-3: adding a pattern goes through the change flow. It verifies an
      // EXISTING app credential first whenever one exists (initial
      // enrollment, with no credential at all, needs none). The setup
      // route itself would be refused by the credential manager's write
      // gate if a credential already exists.
      await Navigator.of(context).pushNamed(RouteNames.patternChange);
      // Refresh after the setup fall-through so the row flips to
      // "Change pattern" the moment a pattern now exists.
      if (mounted) {
        await _loadStatus();
      }
      return;
    }
    final bool? changed =
        await Navigator.of(context).pushNamed<bool>(RouteNames.patternChange);
    if (!mounted || changed != true) {
      return;
    }
    // Refresh credential state instead of showing stale values.
    await _loadStatus();
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text(SecurityScreen.patternChangedMessage)),
    );
  }

  // -- toggles --------------------------------------------------------------

  Future<void> _loadIntruderSettings(AppContainer container) async {
    final IntruderSettingsRead read;
    try {
      read = await container.intruderDefenseSettings.read();
    } catch (_) {
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _intruderPhoto = read.settings.evidenceEnabled;
      _intruderAlarm = read.settings.alarmEnabled;
      _intruderWritable = read.writable;
    });
  }

  /// Phase 12 / M2: change an intruder option. BOTH directions require the
  /// primary app credential (H-3 F4 verification) plus a fresh re-check;
  /// enabling the photo additionally requires the CAMERA permission, which
  /// is requested only here, after the owner was verified. Nothing is
  /// saved unless every step succeeds.
  Future<void> _setIntruderOption({
    required bool photo,
    required bool value,
  }) async {
    final AppContainer? container = AppScope.read(context);
    if (container == null || _intruderBusy) {
      return;
    }
    setState(() => _intruderBusy = true);
    try {
      final CredentialManager auth = container.auth;
      final AppCredentialVerificationResult verification =
          await verifyPrimaryAppCredential(Navigator.of(context), auth);
      if (!mounted) {
        return;
      }
      if (!verification.isVerified) {
        _showBiometricMessage(SecurityScreen.intruderNotChangedMessage);
        return;
      }
      final CredentialState? fresh = (await auth.status()).valueOrNull;
      if (!mounted) {
        return;
      }
      final AuthType verifiedMethod = verification.method!;
      final DateTime? lockedUntil = fresh?.lockedOutUntil;
      if (fresh == null ||
          fresh.primary != verifiedMethod ||
          !fresh.hasEnrolled(verifiedMethod) ||
          (lockedUntil != null && DateTime.now().isBefore(lockedUntil))) {
        _showBiometricMessage(SecurityScreen.intruderNotChangedMessage);
        return;
      }
      if (photo && value) {
        // Phase 12 / M3 (R-4): explicit informed consent, after
        // verification and before the camera permission request. Declining
        // requests nothing and writes nothing.
        final bool consented = await showDialog<bool>(
              context: context,
              builder: (BuildContext ctx) => AlertDialog(
                title: const Text(SecurityScreen.intruderConsentTitle),
                content: const SingleChildScrollView(
                  child: Text(SecurityScreen.intruderConsentBody),
                ),
                actions: <Widget>[
                  TextButton(
                    key: const Key('intruder_consent_decline'),
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: const Text('Not now'),
                  ),
                  TextButton(
                    key: const Key('intruder_consent_accept'),
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: const Text('I agree'),
                  ),
                ],
              ),
            ) ??
            false;
        if (!mounted) {
          return;
        }
        if (!consented) {
          _showBiometricMessage(SecurityScreen.intruderConsentDeclinedMessage);
          return;
        }
        final IntruderEvidenceService camera =
            container.intruderEvidenceService;
        CameraPermissionState permission = await camera.cameraPermission();
        if (permission != CameraPermissionState.granted) {
          permission = await camera.requestCameraPermission();
        }
        if (!mounted) {
          return;
        }
        if (permission != CameraPermissionState.granted) {
          _showBiometricMessage(SecurityScreen.intruderCameraDeniedMessage);
          return;
        }
      }
      final IntruderDefenseSettingsStore store =
          container.intruderDefenseSettings;
      final IntruderSettingsRead current = await store.read();
      if (!mounted) {
        return;
      }
      if (!current.writable) {
        _showBiometricMessage(SecurityScreen.intruderUnavailableMessage);
        return;
      }
      final IntruderDefenseSettings next = photo
          ? current.settings.copyWith(evidenceEnabled: value)
          : current.settings.copyWith(alarmEnabled: value);
      final bool saved = await store.write(next);
      if (!mounted) {
        return;
      }
      if (!saved) {
        _showBiometricMessage(SecurityScreen.couldNotSaveMessage);
        return;
      }
      // Revoked consent takes effect at once for in-flight work (pending
      // capture aborted, alarm or pending alarm start silenced).
      container.intruderDefense.onSettingsChanged(next);
      setState(() {
        _intruderPhoto = next.evidenceEnabled;
        _intruderAlarm = next.alarmEnabled;
        _intruderWritable = true;
      });
    } finally {
      if (mounted) {
        setState(() => _intruderBusy = false);
      }
    }
  }

  /// Phase 13 / M1 — opens the owner-only Security timeline (fresh
  /// PIN/pattern verification inside [openSecurityTimeline]).
  Future<void> _openSecurityTimeline() async {
    final AppContainer? container = AppScope.read(context);
    if (container == null) {
      return;
    }
    await openSecurityTimeline(context, container);
  }

  /// Phase 14 / M1 — opens per-app notification privacy (viewing needs no
  /// verification; weakening a mode verifies freshly inside the screen).
  Future<void> _openNotificationPrivacy() async {
    final AppContainer? container = AppScope.read(context);
    if (container == null) {
      return;
    }
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(
      settings: const RouteSettings(name: notificationPrivacyRouteName),
      builder: (_) => NotificationPrivacyScreen(container: container),
    ));
  }

  /// Phase 12 / M3 — opens Intruder settings. Viewing settings needs no
  /// verification (no evidence content is shown); every change and the
  /// evidence viewer verify freshly. Re-reads the switches on return.
  Future<void> _openIntruderSettings() async {
    final AppContainer? container = AppScope.read(context);
    if (container == null) {
      return;
    }
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(
      settings: const RouteSettings(name: intruderSettingsRouteName),
      builder: (_) => IntruderSettingsScreen(container: container),
    ));
    if (!mounted) {
      return;
    }
    final IntruderSettingsRead r =
        await container.intruderDefenseSettings.read();
    if (!mounted) {
      return;
    }
    setState(() {
      _intruderPhoto = r.settings.evidenceEnabled;
      _intruderAlarm = r.settings.alarmEnabled;
      _intruderWritable = r.writable;
    });
  }

  Future<void> _setRandomized(bool value) async {
    setState(() => _randomized = value); // optimistic
    final auth = AppScope.read(context)?.auth;
    if (auth == null) {
      setState(() => _randomized = !value);
      return;
    }
    final result = await auth.setRandomizedKeypadEnabled(value);
    if (!mounted) {
      return;
    }
    if (result.isFailure) {
      setState(() => _randomized = !value); // revert
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(SecurityScreen.couldNotSaveMessage)),
      );
    }
  }

  Future<void> _setPatternVisible(bool value) async {
    setState(() => _patternVisible = value); // optimistic
    final auth = AppScope.read(context)?.auth;
    if (auth == null) {
      setState(() => _patternVisible = !value);
      return;
    }
    final result = await auth.setPatternVisibilityEnabled(value);
    if (!mounted) {
      return;
    }
    if (result.isFailure) {
      setState(() => _patternVisible = !value); // revert
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(SecurityScreen.couldNotSaveMessage)),
      );
    }
  }

  // -- Phase 9 / M3: show an existing control ---------------------------------

  /// Scrolls the (lazy) list until the target section is built, then
  /// brings it to the top. Bounded; no animation; changes nothing.
  Future<void> _showSetting(SecurityCenterTarget target) async {
    final GlobalKey key = switch (target) {
      SecurityCenterTarget.authentication => _authenticationKey,
      SecurityCenterTarget.relock => _relockKey,
    };
    await _showSection(key);
  }

  /// Navigation only: no setting or protection state is changed.
  Future<void> _showSection(GlobalKey key) async {
    // The target may sit inside the collapsed detailed-controls panel —
    // reveal it first so the jump always lands on a built section.
    if (!_detailsExpanded) {
      setState(() => _detailsExpanded = true);
      await WidgetsBinding.instance.endOfFrame;
    }
    for (int i = 0; i < 20 && key.currentContext == null; i++) {
      if (!mounted || !_scroll.hasClients) return;
      final ScrollPosition position = _scroll.position;
      if (position.pixels >= position.maxScrollExtent) break;
      _scroll.jumpTo(
        (position.pixels + position.viewportDimension * 0.8)
            .clamp(0.0, position.maxScrollExtent),
      );
      await WidgetsBinding.instance.endOfFrame;
    }
    final BuildContext? section = key.currentContext;
    if (!mounted || section == null || !section.mounted) return;
    await Scrollable.ensureVisible(section);
  }

  /// Stage 5: the Protection Health row opens the existing details route
  /// (navigation only; the same route the health card uses).
  Future<void> _openHealthDetails() async {
    final int? tab =
        await Navigator.of(context).pushNamed<int>(RouteNames.protectionHealth);
    if (!mounted || tab == null) return;
    widget.onNavigate?.call(tab);
  }

  /// Opens a separate presentation of the same owner-verified controls.
  Future<void> _openAdvancedProtection() async {
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/security/advanced-protection'),
      builder: (_) => AdvancedProtectionScreen(
        readState: () => (
          photo: _intruderPhoto,
          alarm: _intruderAlarm,
          writable: mounted && _intruderWritable,
          busy: !mounted || _intruderBusy
        ),
        changePhoto: (bool value) async {
          if (mounted) await _setIntruderOption(photo: true, value: value);
        },
        changeAlarm: (bool value) async {
          if (mounted) await _setIntruderOption(photo: false, value: value);
        },
        openIntruderSettings: () async {
          if (mounted) await _openIntruderSettings();
        },
        openTimeline: () async {
          if (mounted) await _openSecurityTimeline();
        },
        openNotificationPrivacy: () async {
          if (mounted) await _openNotificationPrivacy();
        },
        refresh: () async {
          if (!mounted) return;
          final container = AppScope.read(context);
          if (container != null) await _loadIntruderSettings(container);
        },
      ),
    ));
  }

  // -- re-lock grace (Phase 5L) ---------------------------------------------

  /// Persists the selected grace period and applies it to the shared
  /// access controller immediately — no restart needed.
  Future<void> _setGrace(Duration period) async {
    await _applyGrace(period);
    // Phase 9 / M2: the Security Score re-reads the saved setting after
    // every attempt (saved or rolled back), so it never shows a stale value.
    if (mounted) setState(() => _settingsRevision++);
  }

  Future<void> _applyGrace(Duration period) async {
    final int previousSeconds = _graceSeconds ?? 0;
    final int seconds = period.isNegative ? 0 : period.inSeconds;
    setState(() => _graceSeconds = seconds); // optimistic
    final AppContainer? container = AppScope.read(context);
    if (container == null) {
      setState(() => _graceSeconds = previousSeconds);
      return;
    }
    final result = await container.lockSettings.setGracePeriod(
      Duration(seconds: seconds),
    );
    if (!mounted) {
      return;
    }
    if (result.isFailure) {
      setState(() => _graceSeconds = previousSeconds);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(SecurityScreen.couldNotSaveMessage)),
      );
      return;
    }
    // Runtime and persisted policy advance together. A failed disk write
    // must not silently activate a grace period that disappears on restart.
    final Duration applied = Duration(seconds: seconds);
    container.accessController.setGracePeriod(applied);
    final nativeResult = await container.watcher.setGracePeriod(applied);
    if (!mounted) {
      return;
    }
    if (nativeResult.isFailure) {
      // Native early enforcement and Dart policy must never silently differ.
      final Duration previous = Duration(seconds: previousSeconds);
      container.accessController.setGracePeriod(previous);
      await container.lockSettings.setGracePeriod(previous);
      if (!mounted) {
        return;
      }
      setState(() => _graceSeconds = previousSeconds);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(SecurityScreen.couldNotSaveMessage)),
      );
    }
  }

  // -- biometric (Phase 2J) -------------------------------------------------

  Future<void> _onBiometricTap() async {
    if (_biometricBusy) {
      return;
    }
    _biometricBusy = true;
    try {
      await _toggleBiometric();
    } finally {
      _biometricBusy = false;
    }
  }

  Future<void> _toggleBiometric() async {
    final container = AppScope.read(context);
    if (container == null) {
      return;
    }
    final auth = container.auth;
    final service = container.biometrics;

    if (_biometricEnrolled) {
      final Result<void> disabled =
          await auth.updateBiometricOptions(null); // disable
      if (!mounted) {
        return;
      }
      if (disabled.isFailure) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(SecurityScreen.couldNotSaveMessage)),
        );
        return;
      }
      // Phase 18 / M1F (F18-3): biometric unlock is off (confirmed saved),
      // so its Keystore binding key is removed (best effort; re-enabling
      // creates a new one after PIN/pattern verification).
      if (service is BiometricBinding) {
        unawaited((service as BiometricBinding).deleteKey());
      }
      setState(() => _biometricEnrolled = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Biometric unlock disabled.')),
      );
      return;
    }

    // H-3 enablement (shared with onboarding, Phase 15 / M1): credential
    // present, strong biometric enrolled, PRIMARY app credential verified
    // (no CR-3 grant), fresh re-check before saving, biometric-only options.
    final BiometricEnableOutcome outcome = await enableBiometricUnlock(
      auth: auth,
      service: service,
      verifyPrimary: () async {
        final AppCredentialVerificationResult verification =
            await verifyPrimaryAppCredential(Navigator.of(context), auth);
        return verification.isVerified ? verification.method : null;
      },
      stillActive: () => mounted,
    );
    if (!mounted) {
      return;
    }
    switch (outcome) {
      case BiometricEnableOutcome.aborted:
        return;
      case BiometricEnableOutcome.storageUnavailable:
        _showBiometricMessage(SecureStorageUnavailableText.message);
      case BiometricEnableOutcome.noCredential:
        _showBiometricMessage('Set up a PIN or pattern first.');
      case BiometricEnableOutcome.unsupported:
        _showBiometricMessage(SecurityScreen.biometricUnavailableMessage);
      case BiometricEnableOutcome.notEnrolled:
        _showBiometricMessage(SecurityScreen.biometricNotEnrolledMessage);
      case BiometricEnableOutcome.notVerified:
        _showBiometricMessage(SecurityScreen.biometricNotEnabledMessage);
      case BiometricEnableOutcome.couldNotSave:
        _showBiometricMessage(SecurityScreen.couldNotSaveMessage);
      case BiometricEnableOutcome.enabled:
        setState(() => _biometricEnrolled = true);
        _showBiometricMessage('Biometric unlock enabled ✓');
    }
  }

  void _showBiometricMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DsPalette palette = context.dsColors;
    final bool dark = theme.brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const <Color>[Color(0xFF061638), Color(0xFF030D27)]
              : const <Color>[Color(0xFFF2F6FC), Color(0xFFECEFF8)],
        ),
      ),
      child: SafeArea(
        child: ListView(
          key: const Key('security_screen_list'),
          controller: _scroll,
          padding: DsInsets.screen,
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(
                SecurityScreen.description,
                style: theme.textTheme.headlineSmall?.copyWith(
                  // Screen-heading role: 26-28sp, weight 700.
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: DsSpacing.md),
            if (_credentialUnavailable) ...<Widget>[
              const SecureStorageUnavailableBanner(),
              const SizedBox(height: DsSpacing.lg),
            ],
            SecurityCenterSection(
              showIntroduction: false,
              overviewNavigation: _SecurityOverviewNav(
                onHealth: () => unawaited(_openHealthDetails()),
                onUnlock: () => unawaited(_showSection(_authenticationKey)),
                onPermissions: () => unawaited(_showSection(_permissionsKey)),
                onRelock: () => unawaited(_showSection(_relockKey)),
                onAdvanced: () => unawaited(_openAdvancedProtection()),
              ),
              isActive: widget.isActive,
              onNavigate: widget.onNavigate,
              settingsRevision: _settingsRevision,
              onShowSetting: (SecurityCenterTarget target) =>
                  unawaited(_showSetting(target)),
            ),
            const SizedBox(height: DsSpacing.xl),
            // Meaningful separation: the overview above stays compact
            // (assessment hero + grouped navigation + recommendation);
            // every detailed control lives behind this organized
            // expandable panel. Collapsed/expanded changes visibility
            // only — no control, disclosure or setting is removed.
            _SecurityDetailsToggle(
              expanded: _detailsExpanded,
              onChanged: () =>
                  setState(() => _detailsExpanded = !_detailsExpanded),
            ),
            if (_detailsExpanded) ...<Widget>[
              DsSectionTitle('Authentication', key: _authenticationKey),
              const SizedBox(height: DsSpacing.md),
              DsCard(
                padding: const EdgeInsets.symmetric(vertical: DsSpacing.xs),
                child: Column(
                  children: <Widget>[
                    SecurityStatusItem(
                      icon: Icons.lock_rounded,
                      title: _hasPin
                          ? SecurityScreen.changePinTitle
                          : SecurityScreen.setPinTitle,
                      subtitle: 'Required to open protected apps',
                      level: _hasPin
                          ? SecurityLevel.secured
                          : SecurityLevel.notSet,
                      statusLabel: _hasPin ? 'Set' : null,
                      onTap: _onPinTap,
                    ),
                    const Divider(),
                    SecurityStatusItem(
                      icon: Icons.gesture,
                      title: _hasPattern
                          ? SecurityScreen.changePatternTitle
                          : SecurityScreen.setPatternTitle,
                      subtitle: 'Alternative to PIN — draw on a 3x3 grid',
                      level: _hasPattern
                          ? SecurityLevel.secured
                          : SecurityLevel.notSet,
                      statusLabel: _hasPattern ? 'Set' : null,
                      onTap: _onPatternTap,
                    ),
                    const Divider(),
                    _SwitchRow(
                      icon: Icons.visibility_outlined,
                      title: SecurityScreen.patternVisibilityTitle,
                      subtitle: SecurityScreen.patternVisibilitySubtitle,
                      value: _patternVisible ?? true,
                      onChanged:
                          _patternVisible == null ? null : _setPatternVisible,
                    ),
                    const Divider(),
                    _SwitchRow(
                      icon: Icons.shuffle,
                      title: SecurityScreen.randomizedTitle,
                      subtitle: SecurityScreen.randomizedSubtitle,
                      value: _randomized ?? false,
                      onChanged: _randomized == null ? null : _setRandomized,
                    ),
                    const Divider(),
                    SecurityStatusItem(
                      icon: Icons.fingerprint,
                      title: 'Biometric unlock',
                      subtitle:
                          'Fingerprint / face via the Android BiometricPrompt',
                      level: _biometricEnrolled
                          ? SecurityLevel.secured
                          : SecurityLevel.notSet,
                      statusLabel: _biometricEnrolled ? 'Enabled' : null,
                      onTap: _onBiometricTap,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: DsSpacing.xl),
              Row(
                key: _permissionsKey,
                children: <Widget>[
                  DsDotBadge(show: _hasRevokedCapability),
                  const SizedBox(width: DsSpacing.xs),
                  Expanded(
                    child: DsSectionTitle(
                      'App lock permissions',
                      actionLabel: 'Set up',
                      onAction: _onPermissionSetupTap,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: DsSpacing.md),
              // Approved realistic artwork for the permission presentation.
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: DsSpacing.md),
                  child: ExcludeSemantics(
                    child: Image.asset(
                      'assets/premium_3d/art_permissions.png',
                      height: 76,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.medium,
                      gaplessPlayback: true,
                    ),
                  ),
                ),
              ),
              DsCard(
                padding: const EdgeInsets.symmetric(vertical: DsSpacing.xs),
                child: Column(
                  children: <Widget>[
                    SecurityStatusItem(
                      icon: Icons.insights,
                      title: 'Usage access',
                      subtitle: 'Slower polling fallback for recovery',
                      level: _usageAccessGranted
                          ? SecurityLevel.secured
                          : SecurityLevel.notSet,
                      statusLabel:
                          _usageAccessGranted ? 'Enabled' : 'Recommended',
                      onTap: _onUsageAccessTap,
                    ),
                    const Divider(),
                    SecurityStatusItem(
                      icon: Icons.accessibility_new,
                      title: 'Accessibility service',
                      subtitle: 'Earliest event-driven native detection',
                      level: _accessibilityEnabled
                          ? SecurityLevel.secured
                          : SecurityLevel.atRisk,
                      statusLabel:
                          _accessibilityEnabled ? 'Enabled' : 'Required',
                      onTap: _onAccessibilityTap,
                    ),
                    const Divider(),
                    SecurityStatusItem(
                      icon: Icons.layers,
                      title: 'Background lock shield',
                      subtitle:
                          'Blocks protected content during secure hand-off',
                      level: _overlayGranted
                          ? SecurityLevel.secured
                          : SecurityLevel.notSet,
                      statusLabel: _overlayGranted ? 'Enabled' : 'Required',
                      onTap: _onOverlayTap,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: DsSpacing.xl),
              // Phase 5L: re-lock grace — how long after LEAVING a protected
              // app it may be reopened without the PIN again.
              DsSectionTitle('Re-lock', key: _relockKey),
              const SizedBox(height: DsSpacing.sm),
              DsCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Grace period',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: DsSpacing.xs),
                    Text(
                      'How soon a protected app re-locks after you leave it. '
                      'The screen turning off always re-locks immediately.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: DsSpacing.md),
                    // Stage 5: premium responsive choices. Every option stays
                    // fully readable (wraps to a 2x2 grid at 320 dp or 2x
                    // text) with a 48 dp minimum target; timing semantics,
                    // security-level exceptions and immediate re-lock on
                    // screen-off are unchanged.
                    Wrap(
                      key: const Key('grace_selector'),
                      spacing: DsSpacing.sm,
                      runSpacing: DsSpacing.sm,
                      children: <Widget>[
                        for (final (String, Duration) option in graceOptions)
                          _GraceOption(
                            label: option.$1,
                            selected: graceOptions[_graceIndex].$2 == option.$2,
                            onTap: () => _setGrace(option.$2),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One re-lock grace choice: a premium card with a genuine selected state.
class _GraceOption extends StatelessWidget {
  const _GraceOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final DsPalette palette = context.dsColors;
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      container: true,
      selected: selected,
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: selected
            ? palette.primary
            : (dark ? const Color(0xFF0A1D43) : Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DsRadii.md),
          side: BorderSide(
            color: selected
                ? palette.primary
                : (dark ? const Color(0xFF183A70) : const Color(0xFFC5D6EC)),
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(DsRadii.md),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 88),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: DsSpacing.md, vertical: DsSpacing.sm),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: selected ? palette.onPrimary : palette.textPrimary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Stage 5: grouped navigation for the Security Center — Protection and
/// Access and defense sections. Rows only scroll to or open existing
/// controls; they never change a setting.
class _SecurityOverviewNav extends StatelessWidget {
  const _SecurityOverviewNav({
    required this.onHealth,
    required this.onUnlock,
    required this.onPermissions,
    required this.onRelock,
    required this.onAdvanced,
  });
  final VoidCallback onHealth;
  final VoidCallback onUnlock;
  final VoidCallback onPermissions;
  final VoidCallback onRelock;
  final VoidCallback onAdvanced;

  @override
  Widget build(BuildContext context) => Column(
        key: const Key('security_shortcuts'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const DsSectionTitle('Protection'),
          const SizedBox(height: DsSpacing.sm),
          _SecurityNavRow(
            key: const Key('security_shortcut_health'),
            icon: Icons.health_and_safety_outlined,
            label: 'Protection Health',
            detail: 'Status, issues and repair actions',
            onTap: onHealth,
          ),
          _SecurityNavRow(
            key: const Key('security_shortcut_permissions'),
            icon: Icons.verified_user_outlined,
            label: 'Permissions',
            detail: 'Usage access, accessibility, shield',
            onTap: onPermissions,
          ),
          _SecurityNavRow(
            key: const Key('security_shortcut_relock'),
            icon: Icons.lock_clock_outlined,
            label: 'Lock timing',
            detail: 'Re-lock after leaving an app',
            onTap: onRelock,
          ),
          const SizedBox(height: DsSpacing.lg),
          const DsSectionTitle('Access and defense'),
          const SizedBox(height: DsSpacing.sm),
          _SecurityNavRow(
            key: const Key('security_shortcut_unlock'),
            icon: Icons.lock_rounded,
            label: 'Unlock',
            detail: 'Authentication: PIN, pattern, biometric',
            onTap: onUnlock,
          ),
          _SecurityNavRow(
            key: const Key('security_shortcut_advanced'),
            icon: Icons.admin_panel_settings_outlined,
            label: 'Advanced protection',
            detail: 'Intruder, alarm, timeline',
            onTap: onAdvanced,
          ),
        ],
      );
}

class _SecurityNavRow extends StatelessWidget {
  const _SecurityNavRow(
      {super.key,
      required this.icon,
      required this.label,
      required this.detail,
      required this.onTap});
  final IconData icon;
  final String label;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dsColors;
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final bool large = MediaQuery.textScalerOf(context).scale(14) >= 20;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: dark ? const Color(0xFF0A1D43) : Colors.white,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
            side: BorderSide(
                color:
                    dark ? const Color(0xFF183A70) : const Color(0xFFC5D6EC))),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(15),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: <Widget>[
              if (!large) ...<Widget>[
                PremiumIconTile(icon: icon, size: 44, accent: palette.primary),
                const SizedBox(width: 12),
              ],
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                    Text(label,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600)),
                    Text(detail,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: palette.textSecondary)),
                  ])),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded, color: palette.textSecondary),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Control row with a trailing [Switch] (used for live security options).
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DsPalette palette = context.dsColors;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: DsSpacing.lg,
        vertical: DsSpacing.sm + 2,
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: palette.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(DsRadii.md),
            ),
            child: Icon(icon, size: 20, color: palette.primary),
          ),
          const SizedBox(width: DsSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: DsSpacing.sm),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: palette.primary,
          ),
        ],
      ),
    );
  }
}

/// Organized expandable separator between the compact Security Center
/// overview and the full detailed controls. Visibility only — collapsing
/// removes no control, disclosure or security behaviour.
class _SecurityDetailsToggle extends StatelessWidget {
  const _SecurityDetailsToggle(
      {required this.expanded, required this.onChanged});
  final bool expanded;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.dsColors;
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      container: true,
      button: true,
      expanded: expanded,
      label: 'Detailed controls',
      child: Material(
        color: dark ? const Color(0xFF0A1D43) : Colors.white,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
            side: BorderSide(
                color:
                    dark ? const Color(0xFF183A70) : const Color(0xFFC5D6EC))),
        child: InkWell(
          onTap: onChanged,
          borderRadius: BorderRadius.circular(15),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: <Widget>[
              Icon(Icons.tune_rounded, size: 20, color: palette.textSecondary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Detailed controls',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600)),
                    Text('Authentication, permissions and lock timing',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: palette.textSecondary)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AnimatedRotation(
                turns: expanded ? 0.5 : 0,
                duration: const Duration(milliseconds: 180),
                child: Icon(Icons.expand_more_rounded,
                    color: palette.textSecondary),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
