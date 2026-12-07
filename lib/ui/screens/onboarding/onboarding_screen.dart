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
import '../../widgets/premium_icon_tile.dart';
import '../pattern/pattern_setup_screen.dart';
import '../pin/pin_setup_screen.dart';
import '../security/app_credential_verification.dart';
import 'onboarding_apps_step.dart';
import 'onboarding_health_step.dart';
import 'onboarding_permissions_step.dart';
import 'onboarding_theme.dart';
import 'onboarding_visuals.dart';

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

  static const String welcomeTitle = 'Keep your apps private';
  static const String getStartedLabel = 'Get started';
  static const String authTitle = 'Choose how you unlock';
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
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[Color(0xFF0A2035), Color(0xFF071222)],
                  ),
                ),
                child: SafeArea(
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
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            height: 1.12,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Choose the apps you want to lock. Your PIN or pattern stays on this device.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: const Color(0xFFB2C4D2),
            height: 1.5,
          ),
        ),
      ],
      action: _OnboardingAction(
        label: OnboardingScreen.getStartedLabel,
        onPressed: _start,
        icon: Icons.arrow_forward_rounded,
      ),
    );
  }

  Widget _buildAuthentication(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String? message = _message;
    return _OnboardingPage(
      pageKey: const ValueKey<String>('onboarding_authentication'),
      children: <Widget>[
        const SizedBox(height: 28),
        Text(
          OnboardingScreen.authTitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
            height: 1.18,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Tap an option to set it up. You’ll use it to open protected apps.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: const Color(0xFFB2C4D2)),
        ),
        if (message != null) ...<Widget>[
          const SizedBox(height: DsSpacing.lg),
          _Notice(message: message),
        ],
        const SizedBox(height: 32),
        _UnlockOption(
          title: OnboardingScreen.pinOptionTitle,
          subtitle: 'Use a 4- or 6-digit code',
          icon: Icons.dialpad_rounded,
          onTap: _busy ? null : () => _setUp(AuthType.pin),
        ),
        const SizedBox(height: 12),
        _UnlockOption(
          title: OnboardingScreen.patternOptionTitle,
          subtitle: 'Connect at least 4 dots',
          icon: Icons.pattern_rounded,
          onTap: _busy ? null : () => _setUp(AuthType.pattern),
        ),
        const SizedBox(height: 24),
        // This is information, not a third selectable unlock method.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Icon(Icons.fingerprint_rounded,
                    size: 23, color: Color(0xFF5DDBCA)),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                      Text('Biometrics',
                          style: theme.textTheme.titleSmall?.copyWith(
                              color: const Color(0xFFD4F7F1),
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 3),
                      Text('You can also set up biometrics next, if available.',
                          style: theme.textTheme.bodySmall?.copyWith(
                              color: const Color(0xFFB2C4D2), height: 1.4)),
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
        body = '';
        actions = const <Widget>[
          Center(child: CircularProgressIndicator()),
        ];
      case _BiometricAvailability.available:
        body = 'Use a strong fingerprint or face to unlock. Confirm your PIN '
            'or pattern once to turn it on.';
        actions = <Widget>[
          _OnboardingAction(
            label: OnboardingScreen.enableBiometricLabel,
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
          _OnboardingAction(
            label: OnboardingScreen.continueLabel,
            onPressed: _busy ? null : _toPermissions,
          ),
        ];
    }
    return _BiometricLayout(
      content: <Widget>[
        const _HeroMark(icon: Icons.fingerprint_rounded),
        const SizedBox(height: DsSpacing.xl),
        Center(
          child: Text('OPTIONAL',
              style: theme.textTheme.labelSmall?.copyWith(
                  color: const Color(0xFF7EDFD3),
                  letterSpacing: 1.4,
                  fontWeight: FontWeight.w700)),
        ),
        const SizedBox(height: DsSpacing.sm),
        Text(
          OnboardingScreen.biometricTitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: DsSpacing.md),
        Text(
          body,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: palette.textSecondary),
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
                          color: const Color(0xFF9DB9C8),
                          letterSpacing: 1.1,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Row(
                      children: List<Widget>.generate(
                          5,
                          (int i) => Expanded(
                                child: Container(
                                  height: 3,
                                  margin:
                                      EdgeInsets.only(right: i == 4 ? 0 : 5),
                                  decoration: BoxDecoration(
                                    color: i == position - 1
                                        ? const Color(0xFF31D6C0)
                                        : const Color(0xFF284355),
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

/// Responsive welcome layout: a single illustration, message, and action.
/// On a short screen or with large text the same content scrolls instead.
class _WelcomeLayout extends StatelessWidget {
  const _WelcomeLayout({
    required this.illustration,
    required this.content,
    required this.action,
  });

  final Widget illustration;
  final List<Widget> content;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      return SingleChildScrollView(
        key: const ValueKey<String>('onboarding_welcome'),
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 420,
              minHeight: (constraints.maxHeight - 40).clamp(0, double.infinity),
            ),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'SMART APP LOCK',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: const Color(0xFF76D8CE),
                          letterSpacing: 2.4,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const Spacer(flex: 2),
                  illustration,
                  const SizedBox(height: 22),
                  ...content,
                  const Spacer(flex: 3),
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

/// Original vector artwork: no network, additional packages, or image assets.
class _WelcomeIllustration extends StatelessWidget {
  const _WelcomeIllustration();

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: reduceMotion ? 1 : 0.96, end: 1),
        duration:
            reduceMotion ? Duration.zero : const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
        builder: (context, scale, child) =>
            Transform.scale(scale: scale, child: child),
        child: Center(
          child: SizedBox(
            width: 240,
            height: 238,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                const Positioned.fill(
                    child: CustomPaint(painter: _PhoneArtwork())),
                Positioned(
                  right: 25,
                  bottom: 20,
                  child: Container(
                    width: 70,
                    height: 70,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: <Color>[Color(0xFF45F1D9), Color(0xFF00AFA8)],
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: const Color(0xFF80FFF0).withValues(alpha: .6)),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                            color:
                                const Color(0xFF00EAC9).withValues(alpha: .3),
                            blurRadius: 26),
                        BoxShadow(
                            color: Colors.black.withValues(alpha: .35),
                            blurRadius: 16,
                            offset: const Offset(0, 7)),
                      ],
                    ),
                    child: const Icon(Icons.lock_rounded,
                        color: Color(0xFF043239), size: 35),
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

class _PhoneArtwork extends CustomPainter {
  const _PhoneArtwork();

  @override
  void paint(Canvas canvas, Size size) {
    final Rect area = Offset.zero & size;
    canvas.drawCircle(
      const Offset(120, 120),
      110,
      Paint()
        ..shader = const RadialGradient(
          colors: <Color>[Color(0x5532E3CE), Color(0x0020C8B9)],
        ).createShader(area),
    );
    final Path ribbon = Path()
      ..moveTo(8, 109)
      ..cubicTo(24, 69, 52, 83, 95, 119)
      ..cubicTo(132, 150, 175, 162, 230, 112)
      ..cubicTo(219, 162, 185, 185, 138, 173)
      ..cubicTo(90, 161, 35, 128, 8, 130)
      ..close();
    canvas.drawPath(
      ribbon,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0x9921E6C6),
            Color(0x5523CFC2),
            Color(0x0015BCA8),
          ],
        ).createShader(area),
    );
    canvas.save();
    canvas.translate(110, 115);
    canvas.rotate(0.13);
    const Rect device = Rect.fromLTWH(-64, -99, 128, 198);
    final RRect shell =
        RRect.fromRectAndRadius(device, const Radius.circular(24));
    canvas.drawRRect(
        shell,
        Paint()
          ..color = const Color(0xFF18394E)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14));
    canvas.drawRRect(
        shell,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[Color(0xFF436F87), Color(0xFF0B263A)],
          ).createShader(device));
    canvas.drawRRect(
        shell,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = const Color(0xFF7ABCD2));
    const Rect screen = Rect.fromLTWH(-58, -93, 116, 186);
    canvas.drawRRect(
        RRect.fromRectAndRadius(screen, const Radius.circular(19)),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[Color(0xFF133F58), Color(0xFF071A2B)],
          ).createShader(screen));
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(-18, -86, 36, 4), const Radius.circular(2)),
        Paint()..color = const Color(0xFF507B8D));
    for (var row = 0; row < 3; row++) {
      for (var column = 0; column < 2; column++) {
        final Rect tile =
            Rect.fromLTWH(-43 + column * 46, -67 + row * 47, 35, 35);
        canvas.drawRRect(
            RRect.fromRectAndRadius(tile, const Radius.circular(8)),
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: (row == 1 && column == 0)
                    ? const <Color>[Color(0xFF32DDC8), Color(0xFF0B8F92)]
                    : const <Color>[Color(0xFF376B84), Color(0xFF204257)],
              ).createShader(tile));
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PhoneArtwork oldDelegate) => false;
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

/// Decorative identity artwork. It conveys no security state.
class _HeroMark extends StatelessWidget {
  const _HeroMark({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final bool reducedMotion = MediaQuery.disableAnimationsOf(context);
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: reducedMotion ? 1 : 0.94, end: 1),
        duration:
            reducedMotion ? Duration.zero : const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
        builder: (BuildContext context, double value, Widget? child) =>
            Transform.scale(scale: value, child: child),
        child: Center(
          child: Container(
            width: 154,
            height: 154,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: <Color>[
                  const Color(0xFF14D9C2).withValues(alpha: 0.20),
                  const Color(0xFF14D9C2).withValues(alpha: 0.02),
                ],
              ),
              border: Border.all(
                  color: const Color(0xFF2DD4BF).withValues(alpha: 0.20)),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: const Color(0xFF14D9C2).withValues(alpha: 0.09),
                  blurRadius: 35,
                  spreadRadius: 3,
                ),
              ],
            ),
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Container(
                  width: 126,
                  height: 126,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFF35EAD2).withValues(alpha: .18),
                    ),
                  ),
                ),
                Icon(icon,
                    size: 76,
                    color: const Color(0xFF2DD4BF),
                    shadows: const <Shadow>[
                      Shadow(color: Color(0x8835EAD2), blurRadius: 18),
                    ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UnlockOption extends StatelessWidget {
  const _UnlockOption({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[Color(0xFF173C51), Color(0xFF0B2538)]),
          border: Border.all(color: const Color(0xFF345F70)),
          boxShadow: const <BoxShadow>[
            BoxShadow(
                color: Color(0x33000000), blurRadius: 16, offset: Offset(0, 6)),
          ],
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            child: Row(children: <Widget>[
              PremiumIconTile(icon: icon, size: 52),
              const SizedBox(width: 16),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                    Text(title,
                        style: text.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(subtitle,
                        style: text.bodyMedium
                            ?.copyWith(color: const Color(0xFFB2C4D2))),
                  ])),
              const SizedBox(width: 8),
              const Icon(Icons.arrow_forward_ios_rounded,
                  size: 17, color: Color(0xFF9DB5C5)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _OnboardingAction extends StatelessWidget {
  const _OnboardingAction({
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null && !loading;
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: enabled
                ? const <Color>[Color(0xFF35E1C8), Color(0xFF0DB9AE)]
                : const <Color>[Color(0xFF426A68), Color(0xFF365756)],
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Colors.transparent,
            disabledBackgroundColor: Colors.transparent,
            foregroundColor: const Color(0xFF062B32),
            disabledForegroundColor: const Color(0xFFB7CCC8),
            shadowColor: Colors.transparent,
            minimumSize: const Size(0, 54),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          onPressed: enabled ? onPressed : null,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (loading) ...<Widget>[
                const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(width: 10),
              ],
              Flexible(
                  child: Text(label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w700))),
              if (icon != null) ...<Widget>[
                const SizedBox(width: 10),
                Icon(icon, size: 19),
              ],
            ],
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
