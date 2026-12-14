import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/app_scope.dart';
import '../../../app/router.dart';
import '../../../design_system/design_system.dart';
import '../../../security/credentials/auth_type.dart';
import '../../../security/credentials/biometric_enablement.dart';
import '../../../security/credentials/biometric_options.dart';
import '../../../security/credentials/credential_manager.dart';
import '../../../security/credentials/credential_state.dart';
import '../../../services/biometric_service.dart';
import '../../../utilities/result.dart';
import '../../widgets/secure_storage_unavailable.dart';
import '../pattern/pattern_setup_screen.dart';
import '../pin/pin_setup_screen.dart';
import '../security/app_credential_verification.dart';
import 'group_one_artwork.dart';
import 'group_two_artwork.dart';
import 'group_two_background.dart';
import 'onboarding_apps_step.dart';
import 'onboarding_health_step.dart';
import 'onboarding_permissions_step.dart';
import 'onboarding_theme.dart';
import 'onboarding_visuals.dart';
import 'premium_setup.dart';

/// Onboarding steps: M1 (welcome, authentication, biometric), M2
/// (permissions, apps) and M3 (health check + completion).
enum OnboardingStep {
  welcome,
  authentication,
  biometric,
  permissions,
  apps,
  health,
}

/// First-launch onboarding (Phase 15 / Milestones 1–3):
/// Welcome → PIN/pattern setup → optional biometric activation →
/// permission education and guided setup → optional suggested apps →
/// initial Protection Health check and completion.
///
/// Security rules:
///  * Shown only when no credential exists (see `shouldStartOnboarding`).
///    It is the app's sole initial route, built directly — there is no
///    named route, so no external route name can open it (Phase 6 / M1).
///  * Authentication setup reuses [PinSetupScreen] / [PatternSetupScreen]
///    unchanged (CR-3: initial enrollment only while no credential exists).
///    Their `pop(true)` is NEVER trusted (Phase 5I: enrollment is not
///    authentication); progress is decided by re-reading the credential
///    state.
///  * Biometric activation uses the shared H-3 [enableBiometricUnlock]
///    path: a strong enrolled biometric plus verification of the primary
///    app credential that was just created; device credential never counts.
///  * Permissions and apps (M2) come only after a credential exists; they
///    reuse the existing setup flows and only ADD protection on explicit
///    user selection (see [OnboardingPermissionsStep], [OnboardingAppsStep]).
///  * The completion step (M3) shows "You're Protected" only when the shared
///    Protection Health monitor confirms SECURE in a fresh snapshot; missing
///    setup and unknown status are shown as such (see
///    [classifyOnboardingCompletion]). The outcome never gates leaving.
///  * The onboarding flag is written on completion as a UX record only.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  static const String welcomeTitle = 'Your Apps. Your Privacy.';
  static const String getStartedLabel = 'Get started';
  static const String authTitle = 'Choose Your Lock';
  static const String pinOptionTitle = 'PIN';
  static const String patternOptionTitle = 'Pattern';
  static const String authNotSetMessage =
      'Your PIN or pattern was not saved. Please try again.';
  static const String biometricTitle = 'Unlock with biometrics';
  static const String enableBiometricLabel = 'Enable biometric unlock';
  static const String notNowLabel = 'Not now';
  static const String continueLabel = 'Continue';
  static const String biometricUnavailableText =
      'Biometric unlock isn\'t available on this device right now. You can '
      'turn it on later in Security.';
  static const String biometricNotEnrolledText =
      'No fingerprint or face is enrolled on this device. You can turn on '
      'biometric unlock later in Security after adding one in Android '
      'settings.';
  static const String biometricNotEnabledMessage =
      'Biometric unlock was not enabled.';
  static const String couldNotSaveMessage = 'Could not save. Please try again.';

  /// The onboarding route. Built directly (never via a route name).
  static Route<void> route() => MaterialPageRoute<void>(
        builder: (BuildContext context) => const OnboardingScreen(),
      );

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

/// Biometric step availability.
enum _BiometricAvailability { checking, available, unsupported, notEnrolled }

class _OnboardingScreenState extends State<OnboardingScreen> {
  OnboardingStep _step = OnboardingStep.welcome;
  bool _busy = false;
  String? _message;
  _BiometricAvailability _biometric = _BiometricAvailability.checking;

  CredentialManager? get _auth => AppScope.read(context)?.auth;

  // -- navigation -----------------------------------------------------------

  Future<void> _start() async {
    setState(() {
      _step = OnboardingStep.authentication;
      _message = null;
    });
    // A credential may already exist (e.g. created in another instance);
    // never offer enrollment over it.
    await _advanceIfCredentialExists();
  }

  /// Re-reads the credential state (Phase 5I: never trust a setup pop).
  /// Returns true and moves to the biometric step when a PIN or pattern
  /// now exists.
  Future<bool> _advanceIfCredentialExists() async {
    final CredentialManager? auth = _auth;
    if (auth == null) {
      return false;
    }
    final Result<CredentialState> status = await auth.status();
    if (!mounted) {
      return false;
    }
    final CredentialState? state = status.valueOrNull;
    if (state == null) {
      setState(() => _message = SecureStorageUnavailableText.message);
      return false;
    }
    if (!state.hasAnyCredential) {
      return false;
    }
    setState(() {
      _step = OnboardingStep.biometric;
      _message = null;
      _biometric = _BiometricAvailability.checking;
    });
    await _checkBiometricAvailability();
    return true;
  }

  Future<void> _setUp(AuthType type) async {
    if (_busy) {
      return;
    }
    final CredentialManager? auth = _auth;
    if (auth == null) {
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      // Refuse to open setup if a credential already exists.
      if (await _advanceIfCredentialExists() || !mounted) {
        return;
      }
      if (_message != null) {
        return; // state unreadable: fail closed, no enrollment
      }
      await Navigator.of(context).push<Object?>(
        MaterialPageRoute<Object?>(
          builder: (BuildContext context) => Theme(
            data: onboardingTheme,
            child: type == AuthType.pin
                ? PinSetupScreen(credentialManager: auth, onboardingStyle: true)
                : PatternSetupScreen(
                    credentialManager: auth, onboardingStyle: true),
          ),
        ),
      );
      if (!mounted) {
        return;
      }
      // The pop result is ignored; only the stored state counts.
      final bool advanced = await _advanceIfCredentialExists();
      if (!advanced && mounted && _message == null) {
        setState(() => _message = OnboardingScreen.authNotSetMessage);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _checkBiometricAvailability() async {
    final BiometricService? service = AppScope.read(context)?.biometrics;
    _BiometricAvailability result = _BiometricAvailability.unsupported;
    if (service != null) {
      final Result<bool> supported = await service.isSupported();
      if (supported.valueOrNull == true) {
        final Result<Set<BiometricKind>> kinds = await service.availableKinds();
        final Set<BiometricKind>? available = kinds.valueOrNull;
        if (available != null) {
          result = available.contains(BiometricKind.strong)
              ? _BiometricAvailability.available
              : _BiometricAvailability.notEnrolled;
        }
      }
    }
    if (mounted) {
      setState(() => _biometric = result);
    }
  }

  Future<void> _enableBiometric() async {
    if (_busy) {
      return;
    }
    final container = AppScope.read(context);
    if (container == null) {
      return;
    }
    final CredentialManager auth = container.auth;
    setState(() {
      _busy = true;
      _message = null;
    });
    BiometricEnableOutcome outcome = BiometricEnableOutcome.aborted;
    try {
      outcome = await enableBiometricUnlock(
        auth: auth,
        service: container.biometrics,
        verifyPrimary: () async {
          final AppCredentialVerificationResult verification =
              await verifyPrimaryAppCredential(Navigator.of(context), auth);
          return verification.isVerified ? verification.method : null;
        },
        stillActive: () => mounted,
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
    if (!mounted) {
      return;
    }
    switch (outcome) {
      case BiometricEnableOutcome.enabled:
        _goTo(OnboardingStep.permissions);
      case BiometricEnableOutcome.aborted:
        return;
      case BiometricEnableOutcome.unsupported:
        setState(() => _biometric = _BiometricAvailability.unsupported);
      case BiometricEnableOutcome.notEnrolled:
        setState(() => _biometric = _BiometricAvailability.notEnrolled);
      case BiometricEnableOutcome.storageUnavailable:
        setState(() => _message = SecureStorageUnavailableText.message);
      case BiometricEnableOutcome.noCredential:
      case BiometricEnableOutcome.notVerified:
        setState(
          () => _message = OnboardingScreen.biometricNotEnabledMessage,
        );
      case BiometricEnableOutcome.couldNotSave:
        setState(() => _message = OnboardingScreen.couldNotSaveMessage);
    }
  }

  void _goTo(OnboardingStep step) {
    setState(() {
      _step = step;
      _message = null;
    });
  }

  void _toPermissions() => _goTo(OnboardingStep.permissions);

  /// Leaves onboarding for the main shell. Reachable only after the
  /// biometric step, i.e. after a credential was confirmed in storage.
  Future<void> _finish() async {
    final container = AppScope.read(context);
    // UX record only (best effort); never read as a security decision.
    try {
      await container?.preferences.setOnboardingCompleted(true);
    } catch (_) {
      // Non-fatal: launch is decided by credential state.
    }
    if (!mounted) {
      return;
    }
    await Navigator.of(context).pushAndRemoveUntil<dynamic>(
      AppRouter.onGenerateRoute(const RouteSettings(name: RouteNames.home))!,
      (Route<dynamic> route) => false,
    );
  }

  void _back() {
    // Back from authentication returns to welcome and from apps to
    // permissions. The biometric and permission steps have no way back:
    // the credential already exists.
    if (_busy) {
      return;
    }
    if (_step == OnboardingStep.authentication) {
      _goTo(OnboardingStep.welcome);
    } else if (_step == OnboardingStep.apps) {
      _goTo(OnboardingStep.permissions);
    }
  }

  // -- build ----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    // Keep the visual treatment scoped to onboarding and its enrollment
    // routes. The app's chosen theme is not changed.
    return Theme(
      data: onboardingTheme,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        key: const ValueKey<String>('onboarding_status_bar'),
        // Every onboarding surface is premium midnight navy, so the light
        // status-icon treatment applies to the whole journey.
        value: SystemUiOverlayStyle.light,
        child: Builder(builder: (BuildContext context) {
          return PopScope(
            canPop: _step == OnboardingStep.welcome,
            onPopInvokedWithResult: (bool didPop, Object? result) {
              if (!didPop) {
                _back();
              }
            },
            child: Scaffold(
              appBar: _step == OnboardingStep.authentication ||
                      _step == OnboardingStep.apps
                  ? AppBar(
                      leading: BackButton(onPressed: _busy ? null : _back),
                    )
                  : null,
              body: DecoratedBox(
                decoration: _step == OnboardingStep.welcome
                    // Phase 1 premium identity: the welcome surface only.
                    ? const BoxDecoration(color: PremiumTokens.background)
                    : _step == OnboardingStep.biometric
                        // Premium depth gradient behind the scanner scene.
                        ? BoxDecoration(
                            gradient: GroupTwoBackground.gradient)
                        : const BoxDecoration(
                            color: PremiumTokens.background),
                child: Stack(children: <Widget>[
                  if (_step == OnboardingStep.welcome)
                    const Positioned.fill(
                      child: ExcludeSemantics(
                        child: CustomPaint(painter: _WelcomeAtmosphere()),
                      ),
                    )
                  else
                    const Positioned.fill(
                      child: ExcludeSemantics(
                        child: CustomPaint(painter: _SetupGlow()),
                      ),
                    ),
                  SafeArea(
                    child: Column(
                    children: <Widget>[
                      if (_step != OnboardingStep.welcome)
                        _SetupProgress(step: _step),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 240),
                          child: switch (_step) {
                            OnboardingStep.welcome => _buildWelcome(context),
                            OnboardingStep.authentication =>
                              _buildAuthentication(context),
                            OnboardingStep.biometric =>
                              _buildBiometric(context),
                            OnboardingStep.permissions =>
                              OnboardingPermissionsStep(
                                key: const ValueKey<String>(
                                    'onboarding_permissions_step'),
                                onContinue: () => _goTo(OnboardingStep.apps),
                              ),
                            OnboardingStep.apps => OnboardingAppsStep(
                                key: const ValueKey<String>(
                                    'onboarding_apps_step'),
                                onDone: () => _goTo(OnboardingStep.health),
                              ),
                            OnboardingStep.health => OnboardingHealthStep(
                                key: const ValueKey<String>(
                                    'onboarding_health_step'),
                                onFinish: _finish,
                                onReviewSetup: _toPermissions,
                                onReviewApps: () => _goTo(OnboardingStep.apps),
                              ),
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                ]),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildWelcome(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return _WelcomeLayout(
      illustration: const _WelcomeIllustration(),
      content: <Widget>[
        Text(
          OnboardingScreen.welcomeTitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineMedium?.copyWith(
            fontFamily: 'Roboto',
            color: PremiumTokens.textPrimary,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            height: 1.12,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Lock and protect your personal apps.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontFamily: 'Roboto',
            color: PremiumTokens.textSecondary,
            fontSize: 16,
            height: 1.4,
          ),
        ),
      ],
      action: _PremiumCta(
        label: OnboardingScreen.getStartedLabel,
        onPressed: _start,
      ),
    );
  }

  Widget _buildAuthentication(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String? message = _message;
    return _OnboardingPage(
      pageKey: const ValueKey<String>('onboarding_authentication'),
      children: <Widget>[
        const SizedBox(height: 8),
        const SetupIllustration(
          asset: 'assets/illustrations/onboarding/unlock_methods.png',
          height: 170,
        ),
        const SizedBox(height: 12),
        Text(
          OnboardingScreen.authTitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            height: 1.18,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Choose how to unlock your protected apps.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: context.dsColors.textSecondary),
        ),
        if (message != null) ...<Widget>[
          const SizedBox(height: DsSpacing.lg),
          _Notice(message: message),
        ],
        const SizedBox(height: 32),
        _UnlockOption(
          title: OnboardingScreen.pinOptionTitle,
          subtitle: 'Use a 4- or 6-digit code',
          glyph: GroupOneGlyph.pin,
          prominent: true,
          onTap: _busy ? null : () => _setUp(AuthType.pin),
        ),
        const SizedBox(height: 12),
        _UnlockOption(
          title: OnboardingScreen.patternOptionTitle,
          subtitle: 'Connect at least 4 dots',
          glyph: GroupOneGlyph.pattern,
          onTap: _busy ? null : () => _setUp(AuthType.pattern),
        ),
        const SizedBox(height: 24),
        // Informational only: a primary credential is always established first.
        Container(
          key: const Key('onboarding_biometrics_information'),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          decoration: BoxDecoration(
            color: PremiumSetup.palette.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
                color: PremiumSetup.palette.border.withValues(alpha: .7)),
          ),
          child: Row(children: <Widget>[
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    PremiumSetup.palette.surfaceElevated,
                    PremiumSetup.palette.surface,
                  ],
                ),
                borderRadius: BorderRadius.circular(17),
                border: Border.all(
                    color: PremiumSetup.palette.border.withValues(alpha: .6)),
              ),
              child: const GroupOneIcon(
                glyph: GroupOneGlyph.biometric,
                size: 36,
                color: PremiumSetup.accent,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                  Text('Biometrics',
                      style: theme.textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text('You can also set up biometrics next, if available.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                          color: PremiumSetup.palette.textSecondary)),
                ])),
          ]),
        ),
      ],
    );
  }

  Widget _buildBiometric(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DsPalette palette = context.dsColors;
    final String? message = _message;
    final List<Widget> actions;
    final String body;
    switch (_biometric) {
      case _BiometricAvailability.checking:
        body = 'Checking biometric availability…';
        actions = const <Widget>[
          Center(child: CircularProgressIndicator()),
        ];
      case _BiometricAvailability.available:
        body = 'Use a strong fingerprint or face to unlock. Confirm your PIN '
            'or pattern once to turn it on.';
        actions = <Widget>[
          DsButton(
            label: OnboardingScreen.enableBiometricLabel,
            expand: true,
            wrapLabel: true,
            loading: _busy,
            onPressed: _busy ? null : _enableBiometric,
          ),
          const SizedBox(height: DsSpacing.sm),
          DsButton(
            label: OnboardingScreen.notNowLabel,
            variant: DsButtonVariant.ghost,
            expand: true,
            onPressed: _busy ? null : _toPermissions,
          ),
        ];
      case _BiometricAvailability.unsupported:
      case _BiometricAvailability.notEnrolled:
        body = _biometric == _BiometricAvailability.unsupported
            ? OnboardingScreen.biometricUnavailableText
            : OnboardingScreen.biometricNotEnrolledText;
        actions = <Widget>[
          DsButton(
            label: OnboardingScreen.continueLabel,
            expand: true,
            wrapLabel: true,
            onPressed: _busy ? null : _toPermissions,
          ),
        ];
    }
    return _BiometricLayout(
      content: <Widget>[
        Center(
          child: GroupTwoAmbientGlow(
            child: BiometricSetupArtwork(
              unavailable: _biometric == _BiometricAvailability.unsupported ||
                  _biometric == _BiometricAvailability.notEnrolled,
            ),
          ),
        ),
        const SizedBox(height: DsSpacing.xl),
        Center(
          child: Text('OPTIONAL',
              style: theme.textTheme.labelSmall?.copyWith(
                  color: PremiumSetup.cyan,
                  letterSpacing: 1.4,
                  fontWeight: FontWeight.w700)),
        ),
        const SizedBox(height: DsSpacing.sm),
        Text(
          OnboardingScreen.biometricTitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: DsSpacing.md),
        Text(
          body,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: palette.textSecondary,
            fontSize: 16,
            height: 1.4,
          ),
        ),
        if (message != null) ...<Widget>[
          const SizedBox(height: DsSpacing.lg),
          _Notice(message: message),
        ],
      ],
      actions: actions,
    );
  }
}

/// Shows the current stage, not a claim that earlier steps were completed.
class _SetupProgress extends StatelessWidget {
  const _SetupProgress({required this.step});
  final OnboardingStep step;

  @override
  Widget build(BuildContext context) {
    final (int position, String name) = switch (step) {
      OnboardingStep.welcome => (1, 'Unlock'),
      OnboardingStep.authentication => (1, 'Unlock'),
      OnboardingStep.biometric => (2, 'Biometrics'),
      OnboardingStep.permissions => (3, 'Permissions'),
      OnboardingStep.apps => (4, 'Choose apps'),
      OnboardingStep.health => (5, 'Protection check'),
    };
    return Semantics(
      label: 'Setup step $position of 5: $name',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('SETUP  $position OF 5  ·  ${name.toUpperCase()}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: context.dsColors.textSecondary,
                          letterSpacing: 1.1,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Row(
                      children: List<Widget>.generate(
                          5,
                          (int i) => Expanded(
                                child: Container(
                                  height: 4,
                                  margin:
                                      EdgeInsets.only(right: i == 4 ? 0 : 5),
                                  decoration: BoxDecoration(
                                    gradient: i == position - 1
                                        ? const LinearGradient(
                                            colors: <Color>[
                                              PremiumSetup.accent,
                                              PremiumSetup.cyan,
                                            ],
                                          )
                                        : null,
                                    color: i == position - 1
                                        ? null
                                        : context.dsColors.border,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Keeps the decision in reach while allowing text and errors to scroll.
class _BiometricLayout extends StatelessWidget {
  const _BiometricLayout({required this.content, required this.actions});
  final List<Widget> content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          key: const ValueKey<String>('onboarding_biometric'),
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 420,
                minHeight:
                    (constraints.maxHeight - 48).clamp(0, double.infinity),
              ),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Spacer(flex: 2),
                    ...content,
                    const Spacer(flex: 3),
                    const SizedBox(height: DsSpacing.xl),
                    ...actions,
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

/// Delicate atmospheric lighting behind the welcome artwork: upper cobalt
/// illumination, faint angular circuit outlines extending past the art,
/// restrained cyan patches and carefully controlled vertical light
/// curtains — all fading smoothly into midnight navy above the copy so
/// text never sits on bright decoration.
class _WelcomeAtmosphere extends CustomPainter {
  const _WelcomeAtmosphere();

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Rect bounds = Offset.zero & size;

    // Upper cobalt illumination.
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.9),
          radius: 1.15,
          colors: <Color>[
            PremiumTokens.primary.withValues(alpha: .12),
            PremiumTokens.primaryLight.withValues(alpha: .045),
            Colors.transparent,
          ],
          stops: const <double>[0, .45, 1],
        ).createShader(bounds),
    );

    // Faint atmospheric cyan lighting flanking the artwork.
    for (final (double cx, double cy) in <(double, double)>[
      (.10, .30),
      (.90, .34),
    ]) {
      canvas.drawRect(
        bounds,
        Paint()
          ..shader = RadialGradient(
            center: Alignment(cx * 2 - 1, cy * 2 - 1),
            radius: .45,
            colors: <Color>[
              PremiumTokens.cyanAccent.withValues(alpha: .05),
              Colors.transparent,
            ],
          ).createShader(bounds),
      );
    }

    // Delicate angular circuit outlines extending beyond the artwork.
    final Paint circuit = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    const List<List<Offset>> traces = <List<Offset>>[
      <Offset>[Offset(.06, .16), Offset(.06, .30), Offset(.16, .30), Offset(.16, .40), Offset(.26, .40)],
      <Offset>[Offset(.94, .14), Offset(.94, .28), Offset(.84, .28), Offset(.84, .38), Offset(.74, .38)],
      <Offset>[Offset(.12, .46), Offset(.22, .46), Offset(.22, .52), Offset(.34, .52)],
      <Offset>[Offset(.88, .44), Offset(.78, .44), Offset(.78, .50), Offset(.66, .50)],
      <Offset>[Offset(.30, .10), Offset(.30, .18), Offset(.40, .18)],
      <Offset>[Offset(.70, .09), Offset(.70, .17), Offset(.60, .17)],
    ];
    int idx = 0;
    for (final List<Offset> trace in traces) {
      final Path path = Path()
        ..moveTo(trace.first.dx * w, trace.first.dy * h);
      for (final Offset p in trace.skip(1)) {
        path.lineTo(p.dx * w, p.dy * h);
      }
      circuit.color = idx.isEven
          ? PremiumTokens.primary.withValues(alpha: .10)
          : PremiumTokens.cyanAccent.withValues(alpha: .08);
      canvas.drawPath(path, circuit);
      idx++;
    }

    // Carefully controlled vertical light curtains (thin, upper field).
    final Paint curtain = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          PremiumTokens.primaryLight.withValues(alpha: .12),
          PremiumTokens.cyanAccent.withValues(alpha: .05),
          Colors.transparent,
        ],
        stops: const <double>[0, .4, 1],
      ).createShader(Rect.fromLTWH(0, 0, w, h * .52));
    for (final double x in <double>[.20, .315, .685, .80]) {
      canvas.drawRect(Rect.fromLTWH(x * w - 1.1, 0, 2.2, h * .52), curtain);
    }

    // Smooth fade into midnight navy above the copy zone.
    final Rect fadeRect = Rect.fromLTWH(0, h * .50, w, h * .50);
    canvas.drawRect(
      fadeRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            PremiumTokens.background.withValues(alpha: 0),
            PremiumTokens.background.withValues(alpha: .85),
            PremiumTokens.background,
          ],
          stops: const <double>[0, .55, 1],
        ).createShader(fadeRect),
    );
  }

  @override
  bool shouldRepaint(covariant _WelcomeAtmosphere oldDelegate) => false;
}

/// Restrained atmospheric lighting for every non-welcome setup step: a
/// soft upper cobalt glow and two faint cyan patches — no curtains, no
/// circuits (those belong to the welcome screen), nothing behind copy
/// strong enough to compete with text.
class _SetupGlow extends CustomPainter {
  const _SetupGlow();

  @override
  void paint(Canvas canvas, Size size) {
    final Rect bounds = Offset.zero & size;
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -1),
          radius: 1.05,
          colors: <Color>[
            PremiumSetup.deepPrimary.withValues(alpha: .13),
            PremiumSetup.accent.withValues(alpha: .045),
            Colors.transparent,
          ],
          stops: const <double>[0, .42, 1],
        ).createShader(bounds),
    );
    for (final (double cx, double cy) in <(double, double)>[
      (.08, .62),
      (.92, .58),
    ]) {
      canvas.drawRect(
        bounds,
        Paint()
          ..shader = RadialGradient(
            center: Alignment(cx * 2 - 1, cy * 2 - 1),
            radius: .4,
            colors: <Color>[
              PremiumSetup.cyan.withValues(alpha: .04),
              Colors.transparent,
            ],
          ).createShader(bounds),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SetupGlow oldDelegate) => false;
}

/// Responsive welcome layout for the premium midnight-navy identity.
///
/// Preferred composition (standard phones): the illustration starts at
/// ~17.5% of the usable height, occupies ~41.5%, and the headline begins
/// at ~65% — the approved welcome proportions. Compact screens and large
/// text fall back to a scrolling flex layout with the same content.
class _WelcomeLayout extends StatelessWidget {
  const _WelcomeLayout({
    required this.illustration,
    required this.content,
    required this.action,
  });

  final Widget illustration;
  final List<Widget> content;
  final Widget action;

  Widget _eyebrow(BuildContext context) => Text(
        'SMART APP LOCK',
        textAlign: TextAlign.center,
        // fontFamily is made explicit: ThemeData.copyWith(textTheme:)
        // drops the baseline's 'Roboto' family, which only shows up in
        // widget tests (test-font environment). On device the default is
        // Roboto anyway, so production rendering is unchanged.
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontFamily: 'Roboto',
              color: PremiumTokens.cyanAccent,
              letterSpacing: 2.4,
              fontWeight: FontWeight.w700,
            ),
      );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final bool bounded = constraints.maxHeight.isFinite;
      final double usable = bounded ? constraints.maxHeight - 40 : 0;
      final double scale = MediaQuery.textScalerOf(context).scale(1);
      final bool compose = bounded &&
          usable >= 690 &&
          constraints.maxWidth >= 360 &&
          scale <= 1.3;

      if (compose) {
        // Fixed-height proportional composition: exact spec positions.
        return SingleChildScrollView(
          key: const ValueKey<String>('onboarding_welcome'),
          padding: const EdgeInsets.fromLTRB(0, 16, 0, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 440, minHeight: usable),
              child: SizedBox(
                height: usable,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                  Positioned(
                    top: usable * .045,
                    left: 24,
                    right: 24,
                    child: _eyebrow(context),
                  ),
                  // Slight horizontal bleed + higher top: the illustration
                  // reads ~8% larger and the eyebrow-to-art gap shrinks.
                  Positioned(
                    top: usable * .14,
                    left: -16,
                    right: -16,
                    height: usable * .412,
                    child: illustration,
                  ),
                  Positioned(
                    top: usable * .63,
                    left: 24,
                    right: 24,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: content,
                    ),
                  ),
                  Positioned(
                    left: 24,
                    right: 24,
                    bottom: 0,
                    child: action,
                  ),
                ],
                ),
              ),
            ),
          ),
        );
      }

      // Compact / large-text fallback: the same content scrolls.
      return SingleChildScrollView(
        key: const ValueKey<String>('onboarding_welcome'),
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 420,
              minHeight: usable.clamp(0, double.infinity),
            ),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _eyebrow(context),
                  const Spacer(flex: 3),
                  SizedBox(height: usable * .44, child: illustration),
                  const SizedBox(height: 24),
                  ...content,
                  const Spacer(flex: 4),
                  const SizedBox(height: 28),
                  action,
                ],
              ),
            ),
          ),
        ),
      );
    });
  }
}

/// The approved isometric phone artwork with a restrained entrance motion
/// (fade + rise). Static under the reduced-motion setting; it never loops,
/// so routes settle deterministically.
class _WelcomeIllustration extends StatelessWidget {
  const _WelcomeIllustration();

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: reduceMotion ? 1 : 0, end: 1),
      duration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 550),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 16),
          child: child,
        ),
      ),
      child: ExcludeSemantics(
        child: Image.asset(
          'assets/illustrations/welcome_isometric_phone.png',
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}

/// Premium blue gradient call-to-action with restrained dimensional
/// highlights (inner hairline + soft brand glow).
class _PremiumCta extends StatelessWidget {
  const _PremiumCta({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  static const Radius _radius = Radius.circular(28);

  @override
  Widget build(BuildContext context) {
    // The glow lives on an unclipped outer layer: Ink decorations are
    // painted on the Material's rectangular ink canvas, which used to cut
    // the old shadow into an awkward edge below the button. Gradient,
    // border, surface and shadow now share one rounded geometry.
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(_radius),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: PremiumTokens.primary.withValues(alpha: .38),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                PremiumTokens.primaryLight,
                PremiumTokens.primary,
              ],
            ),
            borderRadius: const BorderRadius.all(_radius),
            border: Border.all(
              color: Colors.white.withValues(alpha: .16),
              width: 1.2,
            ),
          ),
          child: InkWell(
            borderRadius: const BorderRadius.all(_radius),
            onTap: onPressed,
            child: SizedBox(
              height: 56,
              child: Center(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Roboto',
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .2,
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

/// A bounded, scrollable layout that remains usable at large text sizes.
class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({required this.pageKey, required this.children});

  final Key pageKey;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ListView(
      key: pageKey,
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      children: <Widget>[
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ],
    );
  }
}

class _UnlockOption extends StatelessWidget {
  const _UnlockOption({
    required this.title,
    required this.subtitle,
    required this.glyph,
    required this.onTap,
    this.prominent = false,
  });

  final String title;
  final String subtitle;
  final GroupOneGlyph glyph;
  final VoidCallback? onTap;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final DsPalette palette = context.dsColors;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(22),
      child: Ink(
        decoration: BoxDecoration(
          color: prominent
              ? PremiumSetup.palette.surfaceElevated
              : PremiumSetup.palette.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
              color: prominent
                  ? PremiumSetup.accent.withValues(alpha: .75)
                  : PremiumSetup.palette.border.withValues(alpha: .75)),
          boxShadow: <BoxShadow>[
            if (prominent)
              BoxShadow(
                  color: PremiumSetup.deepPrimary.withValues(alpha: .28),
                  blurRadius: 18,
                  offset: const Offset(0, 8))
            else
              BoxShadow(
                  color: Colors.black.withValues(alpha: .18),
                  blurRadius: 14,
                  offset: const Offset(0, 5)),
          ],
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Padding(
            padding: EdgeInsets.symmetric(
                horizontal: 18, vertical: prominent ? 20 : 18),
            child: Row(children: <Widget>[
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  gradient: prominent
                      ? const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: <Color>[
                            PremiumSetup.accent,
                            PremiumSetup.deepPrimary,
                          ],
                        )
                      : const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: <Color>[
                            PremiumSetup.palette.surfaceElevated,
                            PremiumSetup.palette.surface,
                          ],
                        ),
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(
                      color: prominent
                          ? Colors.white.withValues(alpha: .22)
                          : PremiumSetup.palette.border.withValues(alpha: .6)),
                ),
                child: GroupOneIcon(
                    glyph: glyph,
                    size: 36,
                    color: prominent
                        ? Colors.white
                        : PremiumSetup.accent),
              ),
              const SizedBox(width: 16),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                    Text(title,
                        style: text.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: PremiumSetup.palette.textPrimary)),
                    const SizedBox(height: 4),
                    Text(subtitle,
                        style: text.bodyMedium?.copyWith(
                            color: PremiumSetup.palette.textSecondary)),
                  ])),
              const SizedBox(width: 8),
              Icon(Icons.arrow_forward_rounded,
                  size: 23,
                  color: prominent
                      ? PremiumSetup.accent
                      : PremiumSetup.palette.textSecondary),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DsPalette palette = context.dsColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: palette.warning.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(DsRadii.md),
        border: Border.all(color: palette.warning.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.info_outline, size: 18, color: palette.warning),
          const SizedBox(width: DsSpacing.sm),
          Expanded(
            child: Text(message, style: theme.textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
