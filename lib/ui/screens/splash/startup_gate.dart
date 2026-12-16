import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/app.dart' show ExternalRouteGuard;
import '../../../design_system/design_system.dart';

/// Displays startup artwork only while the real initialization is pending.
/// It never constructs the protected app before its dependencies are ready.
class StartupGate extends StatefulWidget {
  const StartupGate({super.key, required this.initialize});

  final Future<Widget> Function() initialize;

  @override
  State<StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<StartupGate> {
  /// Approved minimum on-screen window for the COMPLETE branded splash:
  /// the shield emblem, holographic rings, title and indicator animation
  /// must be visibly presented before handoff. Startup work runs in
  /// parallel the whole time — this only pads when initialization finishes
  /// earlier, and never extends a slower start.
  static const Duration _minSplashVisible = Duration(milliseconds: 1800);

  late final Future<Widget> _app;
  final ExternalRouteGuard _routeGuard = ExternalRouteGuard();
  final Stopwatch _splashClock = Stopwatch()..start();
  Timer? _revealTimer;
  bool _revealApp = false;

  @override
  void initState() {
    super.initState();
    // Keep platform route pushes ignored even before the real app mounts.
    WidgetsBinding.instance.addObserver(_routeGuard);
    // Captures synchronous throws as well as asynchronous failures.
    _app = Future<Widget>.sync(widget.initialize);
  }

  @override
  void dispose() {
    _revealTimer?.cancel();
    WidgetsBinding.instance.removeObserver(_routeGuard);
    super.dispose();
  }

  void _scheduleReveal(Duration remaining) {
    if (_revealTimer != null || _revealApp || remaining <= Duration.zero) {
      return;
    }
    _revealTimer = Timer(remaining, () {
      if (mounted) setState(() => _revealApp = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    // Smooth branded crossfade into the real app instead of an abrupt
    // swap; zero duration when the user prefers reduced motion.
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    return FutureBuilder<Widget>(
      future: _app,
      builder: (context, snapshot) => AnimatedSwitcher<Widget>(
        duration:
            reduceMotion ? Duration.zero : const Duration(milliseconds: 450),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        child: _branch(snapshot),
      ),
    );
  }

  Widget _branch(AsyncSnapshot<Widget> snapshot) {
    if (snapshot.connectionState != ConnectionState.done) {
      return KeyedSubtree(
        key: const ValueKey<String>('splash'),
        child: const _StartupFrame(child: SplashScreen()),
      );
    }
    if (snapshot.hasError || !snapshot.hasData) {
      // Do not fall through to Home or onboarding on failed startup.
      // Errors surface immediately — the minimum splash window never
      // delays a fail-closed report.
      return KeyedSubtree(
        key: const ValueKey<String>('startup-error'),
        child: const _StartupFrame(child: _StartupError()),
      );
    }
    final Duration elapsed = _splashClock.elapsed;
    if (!_revealApp && elapsed < _minSplashVisible) {
      _scheduleReveal(_minSplashVisible - elapsed);
      return KeyedSubtree(
        key: const ValueKey<String>('splash'),
        child: const _StartupFrame(child: SplashScreen()),
      );
    }
    return KeyedSubtree(
      key: const ValueKey<String>('app'),
      child: snapshot.requireData,
    );
  }
}

class _StartupFrame extends StatelessWidget {
  const _StartupFrame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => MaterialApp(
        key: ValueKey<Type>(child.runtimeType),
        debugShowCheckedModeBanner: false,
        // Ignore the platform-provided initial route, just like the real app.
        onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => child),
        onGenerateInitialRoutes: (_) => <Route<dynamic>>[
          MaterialPageRoute<void>(builder: (_) => child),
        ],
      );
}

/// Premium midnight-navy brand splash — the restored 3D shield emblem with
/// holographic rings, sweeping backdrop curves and the approved rounded
/// blue-to-cyan loading indicator.
///
/// Brand artwork, not a protection-health indicator. The real startup gate
/// still decides when this screen appears and disappears. Initialization
/// runs in parallel with this presentation; the gate only guarantees a
/// minimum visible window so the approved emblem and indicator animation
/// are shown to completion before the handoff (never extending a start
/// that was already slower than that window).
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: PremiumTokens.background,
          body: Stack(children: <Widget>[
            const Positioned.fill(
                child: ExcludeSemantics(
                    child: CustomPaint(painter: _SplashBackdrop()))),
            SafeArea(
                child: LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                          child: ConstrainedBox(
                              constraints: BoxConstraints(
                                  minHeight: constraints.maxHeight),
                              child: IntrinsicHeight(
                                  child: Column(children: <Widget>[
                                const Spacer(flex: 3),
                                const _PremiumEmblem(),
                                const SizedBox(height: 26),
                                const _SplashTitle(),
                                const SizedBox(height: 14),
                                Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 24),
                                    child: Text('Your Privacy. Protected.',
                                        textAlign: TextAlign.center,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyLarge
                                            ?.copyWith(
                                                color:
                                                    PremiumTokens.textSecondary,
                                                letterSpacing: .2))),
                                const Spacer(flex: 2),
                                Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 72),
                                    child: Semantics(
                                        label: 'Starting Smart App Lock',
                                        child: const _RoundedLoadIndicator())),
                                const SizedBox(height: 96),
                              ]))),
                        ))),
          ]),
        ),
      );
}

/// Two-tone brand title: Smart in white, App Lock in cyan — one line when
/// space permits, stacked on narrow screens or at large text scales.
class _SplashTitle extends StatelessWidget {
  const _SplashTitle();

  // fontFamily is explicit: the single-line measurement must use the real
  // typeface everywhere (the test-font environment falls back to blocky
  // glyphs for family-less styles, which would force a spurious wrap).
  // On device the default family is Roboto anyway — identical rendering.
  static const TextStyle _style = TextStyle(
      fontFamily: 'Roboto',
      fontSize: 36,
      height: 1.04,
      letterSpacing: -.6,
      fontWeight: FontWeight.w900);

  @override
  Widget build(BuildContext context) {
    // Measured against the screen width (MediaQuery, not LayoutBuilder:
    // this widget sits inside IntrinsicHeight, which cannot compute
    // intrinsics through a layout callback).
    final double available = MediaQuery.sizeOf(context).width -
        MediaQuery.paddingOf(context).horizontal -
        40;
    final TextPainter probe = TextPainter(
        text: const TextSpan(text: 'Smart App Lock', style: _style),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context))
      ..layout();
    final bool oneLine = probe.width <= available;
    probe.dispose();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Text.rich(
        TextSpan(children: <InlineSpan>[
          const TextSpan(
              text: 'Smart',
              style: TextStyle(color: PremiumTokens.textPrimary)),
          TextSpan(
              text: oneLine ? ' App Lock' : '\nApp Lock',
              style: const TextStyle(color: PremiumTokens.cyanAccent)),
        ]),
        key: const Key('splash_title'),
        textAlign: TextAlign.center,
        style: _style,
      ),
    );
  }
}

/// The restored stylized 3D shield artwork with gentle float, breathing
/// glow and slow holographic ring pulse. All motion pauses under the
/// reduced-motion setting and when the route is not visible (ticker mode).
class _PremiumEmblem extends StatefulWidget {
  const _PremiumEmblem();

  @override
  State<_PremiumEmblem> createState() => _PremiumEmblemState();
}

class _PremiumEmblemState extends State<_PremiumEmblem>
    with TickerProviderStateMixin {
  late final AnimationController _float;
  late final AnimationController _pulse;
  late final Animation<double> _floatDy;
  late final Animation<double> _pulseWave;
  bool _reduceMotion = false;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    _float =
        AnimationController(vsync: this, duration: const Duration(seconds: 3));
    _pulse =
        AnimationController(vsync: this, duration: const Duration(seconds: 3));
    _floatDy = CurvedAnimation(parent: _float, curve: Curves.easeInOutSine)
        .drive(Tween<double>(begin: -4, end: 4));
    _pulseWave = CurvedAnimation(parent: _pulse, curve: Curves.easeInOut);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _float.stop();
      _pulse.stop();
      _float.value = .5;
      _pulse.value = .5;
    } else if (!_running) {
      _running = true;
      _float.repeat(reverse: true);
      _pulse.repeat(reverse: true);
    } else if (!_float.isAnimating) {
      _float.repeat(reverse: true);
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _float.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double viewportWidth = MediaQuery.sizeOf(context).width;
    // ~241 dp shield at the 390 dp reference width (the shield occupies
    // roughly 74% of the artwork), with responsive clamps.
    final double width = (viewportWidth * .84).clamp(230.0, 330.0);
    final double height = width * 768 / 740;
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: <Widget>[
              // Concentrated atmospheric lighting behind the emblem.
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _pulseWave,
                  builder: (context, child) => Opacity(
                    opacity: _reduceMotion ? .6 : .45 + .3 * _pulseWave.value,
                    child: child,
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: <Color>[
                        PremiumTokens.cyanAccent.withValues(alpha: .16),
                        PremiumTokens.primaryLight.withValues(alpha: .07),
                        Colors.transparent,
                      ], stops: const <double>[
                        0,
                        .45,
                        1
                      ]),
                    ),
                  ),
                ),
              ),
              // Lightweight holographic rings floating beneath the shield.
              Positioned(
                left: width * .07,
                right: width * .07,
                bottom: height * .015,
                height: width * .24,
                child: AnimatedBuilder(
                  animation: _pulseWave,
                  builder: (context, child) => CustomPaint(
                    painter: _HoloRingsPainter(
                        phase: _reduceMotion ? .35 : _pulseWave.value),
                  ),
                ),
              ),
              // The 3D shield emblem (floats ±4 dp).
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _floatDy,
                  builder: (context, child) => Transform.translate(
                      offset: Offset(0, _floatDy.value), child: child),
                  child: Image.asset(
                    'assets/illustrations/shield_padlock_hero.png',
                    width: width,
                    height: height,
                    fit: BoxFit.contain,
                    scale: 1,
                  ),
                ),
              ),
            ]),
      ),
    );
  }
}

/// Concentric, perspective-flattened holographic rings with a slow
/// staggered pulse: luminous cyan/electric-blue strokes with soft fading
/// edges and a restrained central atmospheric glow. The shield floats
/// above — never a physical pedestal or metallic platform.
class _HoloRingsPainter extends CustomPainter {
  const _HoloRingsPainter({required this.phase});

  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);

    // Restrained central atmospheric glow between shield and rings.
    final Paint fill = Paint()
      ..shader = RadialGradient(colors: <Color>[
        PremiumTokens.cyanAccent.withValues(alpha: .12),
        PremiumTokens.primaryLight.withValues(alpha: .05),
        PremiumTokens.cyanAccent.withValues(alpha: 0),
      ]).createShader(Rect.fromCenter(
          center: center, width: size.width, height: size.height));
    canvas.drawOval(
      Rect.fromCenter(
          center: center, width: size.width * .92, height: size.height * .92),
      fill,
    );

    for (int i = 0; i < 3; i++) {
      final double stagger = (phase - i * .18) % 1.0;
      final double wave = .5 + .5 * math.sin(stagger * math.pi * 2);
      final double scale = 1 - i * .17 + .045 * wave;
      final Rect ring = Rect.fromCenter(
          center: center,
          width: size.width * scale,
          height: size.height * scale);
      final Color base =
          Color.lerp(PremiumTokens.primary, PremiumTokens.cyanAccent, i / 2)!;

      // Soft fading edge (wide, blurred underlay)…
      canvas.drawOval(
        ring,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5.5
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4)
          ..color = base.withValues(alpha: (.10 + .12 * wave) * (1 - i * .18)),
      );
      // …above a luminous core line.
      canvas.drawOval(
        ring,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4 + (2 - i) * .4
          ..color = base.withValues(alpha: (.34 + .30 * wave) * (1 - i * .18)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HoloRingsPainter oldDelegate) =>
      oldDelegate.phase != phase;
}

/// The approved rounded blue-to-cyan loading indicator. Under reduced
/// motion it holds a static midpoint instead of animating.
class _RoundedLoadIndicator extends StatefulWidget {
  const _RoundedLoadIndicator();

  @override
  State<_RoundedLoadIndicator> createState() => _RoundedLoadIndicatorState();
}

class _RoundedLoadIndicatorState extends State<_RoundedLoadIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sweep;
  bool _reduceMotion = false;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    _sweep = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1700));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _sweep.stop();
      _sweep.value = .5;
    } else if (!_running) {
      _running = true;
      _sweep.repeat(reverse: true);
    } else if (!_sweep.isAnimating) {
      _sweep.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Animation<Color?> sweep = _sweep.drive(TweenSequence<Color?>(
      <TweenSequenceItem<Color?>>[
        TweenSequenceItem<Color?>(
            tween: ColorTween(
                    begin: PremiumTokens.primary,
                    end: PremiumTokens.primaryLight)
                .chain(CurveTween(curve: Curves.easeInOut)),
            weight: 1),
        TweenSequenceItem<Color?>(
            tween: ColorTween(
                    begin: PremiumTokens.primaryLight,
                    end: PremiumTokens.cyanAccent)
                .chain(CurveTween(curve: Curves.easeInOut)),
            weight: 1),
      ],
    ));
    return SizedBox(
      height: 7,
      child: LinearProgressIndicator(
        key: const Key('splash_loading'),
        value: _reduceMotion ? .5 : null,
        minHeight: 7,
        borderRadius: const BorderRadius.all(Radius.circular(100)),
        backgroundColor: PremiumTokens.card,
        valueColor: _reduceMotion
            ? const AlwaysStoppedAnimation<Color>(PremiumTokens.cyanAccent)
            : sweep,
      ),
    );
  }
}

/// Atmospheric backdrop: a deep radial glow anchor plus thin, softly
/// blurred sweeping light curves that fade cobalt-to-transparent with a
/// restrained cyan highlight. Calm and visually subordinate to the shield —
/// no flat decorative wave bands.
class _SplashBackdrop extends CustomPainter {
  const _SplashBackdrop();

  @override
  void paint(Canvas canvas, Size size) {
    // Deep atmospheric lighting concentrated around the emblem position.
    final Rect glow = Rect.fromCenter(
        center: Offset(size.width * .5, size.height * .38),
        width: size.width * 1.45,
        height: size.width * 1.45);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(colors: <Color>[
          PremiumTokens.primary.withValues(alpha: .16),
          PremiumTokens.primaryLight.withValues(alpha: .06),
          PremiumTokens.cyanAccent.withValues(alpha: .02),
          const Color(0x00000000),
        ], stops: const <double>[
          0,
          .35,
          .6,
          1
        ]).createShader(glow),
    );

    // Thin sweeping light curves with soft, fading edges. Each stroke is
    // gradient-faded along its length and gently blurred so it reads as
    // atmospheric lighting rather than a graphic band.
    final List<(double, double, double, Color)> curves =
        <(double, double, double, Color)>[
      (.68, 3.0, 5, PremiumTokens.primary.withValues(alpha: .20)),
      (.77, 2.2, 5, PremiumTokens.primaryLight.withValues(alpha: .15)),
      (.85, 2.6, 6, PremiumTokens.cyanAccent.withValues(alpha: .11)),
      (.93, 1.6, 4, PremiumTokens.primaryLight.withValues(alpha: .09)),
    ];
    for (final (double yFactor, double strokeWidth, double blur, Color color)
        in curves) {
      final Path path = Path()
        ..moveTo(-size.width * .1, size.height * (yFactor + .09))
        ..cubicTo(
            size.width * .26,
            size.height * (yFactor - .14),
            size.width * .58,
            size.height * (yFactor + .14),
            size.width * 1.1,
            size.height * (yFactor - .06));
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur)
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: <Color>[Colors.transparent, color, Colors.transparent],
          ).createShader(Offset.zero & size),
      );
    }

    // A single restrained upper arc for balance — soft, thin, fading.
    final Path arc = Path()
      ..moveTo(size.width * .55, -size.height * .04)
      ..cubicTo(size.width * .78, size.height * .05, size.width * .95,
          size.height * .16, size.width * 1.06, size.height * .30);
    canvas.drawPath(
      arc,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6)
        ..shader = LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: <Color>[
            Colors.transparent,
            PremiumTokens.primary.withValues(alpha: .16),
            Colors.transparent,
          ],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _StartupError extends StatelessWidget {
  const _StartupError();

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: PremiumTokens.background,
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child:
                    Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
                  const Icon(Icons.error_outline_rounded,
                      color: PremiumTokens.warning, size: 48),
                  const SizedBox(height: 20),
                  Text('Unable to start',
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(
                              color: PremiumTokens.textPrimary,
                              fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  Text('Please close and reopen the app.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context)
                          .textTheme
                          .bodyLarge
                          ?.copyWith(color: PremiumTokens.textSecondary)),
                ]),
              ),
            ),
          ),
        ),
      );
}
