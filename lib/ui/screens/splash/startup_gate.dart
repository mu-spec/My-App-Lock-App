import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/app.dart' show ExternalRouteGuard;
import '../onboarding/classic_slate.dart';
import '../onboarding/classic_slate_background.dart';

/// Displays startup artwork only while the real initialization is pending.
/// It never constructs the protected app before its dependencies are ready.
class StartupGate extends StatefulWidget {
  const StartupGate({super.key, required this.initialize});

  final Future<Widget> Function() initialize;

  @override
  State<StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<StartupGate> {
  late final Future<Widget> _app;
  final ExternalRouteGuard _routeGuard = ExternalRouteGuard();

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
    WidgetsBinding.instance.removeObserver(_routeGuard);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Widget>(
        future: _app,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const _StartupFrame(child: SplashScreen());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            // Do not fall through to Home or onboarding on failed startup.
            return const _StartupFrame(child: _StartupError());
          }
          return snapshot.requireData;
        },
      );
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

/// Brand artwork, not a protection-health indicator.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          body: Stack(children: <Widget>[
            Positioned.fill(
              child: DecoratedBox(
                decoration:
                    BoxDecoration(gradient: ClassicSlateBackground.gradient),
              ),
            ),
            const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 120,
                child: ExcludeSemantics(
                    child: CustomPaint(painter: _SlateWaves()))),
            SafeArea(
                child: LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                          child: ConstrainedBox(
                              constraints: BoxConstraints(
                                  minHeight: constraints.maxHeight),
                              child: IntrinsicHeight(
                                  child: Column(children: <Widget>[
                                const Spacer(flex: 3),
                                const ClassicSlateAmbientGlow(
                                    child: _SplashEmblem()),
                                const SizedBox(height: 18),
                                Text('Smart\nApp Lock',
                                    key: const Key('splash_title'),
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .displaySmall
                                        ?.copyWith(
                                            color: const Color(0xFF0F172A),
                                            fontSize: 38,
                                            height: 1.04,
                                            letterSpacing: -.8,
                                            fontWeight: FontWeight.w900)),
                                const SizedBox(height: 18),
                                Text('Your Privacy. Protected.',
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyLarge
                                        ?.copyWith(
                                            color: const Color(0xFF475569))),
                                const Spacer(flex: 2),
                                Padding(
                                    padding:
                                        EdgeInsets.symmetric(horizontal: 80),
                                    child: Semantics(
                                        label: 'Starting Smart App Lock',
                                        child: LinearProgressIndicator(
                                            value:
                                                MediaQuery.disableAnimationsOf(
                                                        context)
                                                    ? .5
                                                    : null,
                                            key: const Key('splash_loading'),
                                            minHeight: 4,
                                            backgroundColor:
                                                const Color(0xFFF1F5F9),
                                            color: const Color(0xFF475569)))),
                                const SizedBox(height: 110),
                              ]))),
                        ))),
          ]),
        ),
      );
}

class _SplashEmblem extends StatelessWidget {
  const _SplashEmblem();
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
          child: SizedBox(
        width: 150,
        height: 150,
        child: Stack(alignment: Alignment.center, children: <Widget>[
          const Positioned.fill(child: CustomPaint(painter: _ShieldPainter())),
          // The lock is the actual Android launcher foreground, not a substitute icon.
          Image.asset('assets/branding/launcher_foreground.png',
              width: 230,
              height: 230,
              fit: BoxFit.none,
              alignment: Alignment.center,
              scale: 1.8),
        ]),
      ));
}

class _ShieldPainter extends CustomPainter {
  const _ShieldPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * .5, size.height * .08)
      ..lineTo(size.width * .85, size.height * .23)
      ..cubicTo(size.width * .86, size.height * .61, size.width * .72,
          size.height * .81, size.width * .5, size.height * .92)
      ..cubicTo(size.width * .28, size.height * .81, size.width * .14,
          size.height * .61, size.width * .15, size.height * .23)
      ..close();
    canvas.drawPath(
        path,
        Paint()
          ..shader = const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[Color(0xFF64748B), Color(0xFF475569)])
              .createShader(Offset.zero & size));
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFF94A3B8));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SlateWaves extends CustomPainter {
  const _SlateWaves();
  @override
  void paint(Canvas canvas, Size size) {
    for (final (double offset, Color color) in <(double, Color)>[
      (.32, ClassicSlate.surface.withValues(alpha: .8)),
      (.55, ClassicSlate.accent.withValues(alpha: .35)),
      (.75, ClassicSlate.accent.withValues(alpha: .55))
    ]) {
      final path = Path()
        ..moveTo(0, size.height * offset)
        ..cubicTo(
            size.width * .28,
            size.height * (offset - .25),
            size.width * .55,
            size.height * (offset + .52),
            size.width,
            size.height * (offset - .05))
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(path, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _StartupError extends StatelessWidget {
  const _StartupError();

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
                const Icon(Icons.error_outline_rounded,
                    color: Color(0xFFF59E0B), size: 48),
                const SizedBox(height: 20),
                Text('Unable to start',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: const Color(0xFF0F172A),
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Text('Please close and reopen the app.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .bodyLarge
                        ?.copyWith(color: const Color(0xFF64748B))),
              ]),
            ),
          ),
        ),
      );
}
