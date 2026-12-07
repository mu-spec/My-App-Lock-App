import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/app.dart' show ExternalRouteGuard;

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
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: const Color(0xFF031322),
          body: Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(-.1, -.34),
                radius: 1.05,
                colors: <Color>[
                  Color(0xFF073A45),
                  Color(0xFF051D30),
                  Color(0xFF02101F),
                ],
              ),
            ),
            child: SafeArea(
              child: LayoutBuilder(builder: (context, constraints) {
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints:
                        BoxConstraints(minHeight: constraints.maxHeight),
                    child: IntrinsicHeight(
                      child: Column(
                        children: <Widget>[
                          const Spacer(flex: 3),
                          const _SplashEmblem(),
                          const SizedBox(height: 24),
                          Text('Smart\nApp Lock',
                              key: const Key('splash_title'),
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .displaySmall
                                  ?.copyWith(
                                    color: Colors.white,
                                    fontSize: 38,
                                    height: 1.04,
                                    letterSpacing: -.8,
                                    fontWeight: FontWeight.w900,
                                  )),
                          const SizedBox(height: 18),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Text(
                                'Lock your apps.\nProtect your privacy.',
                                textAlign: TextAlign.center,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyLarge
                                    ?.copyWith(
                                      color: const Color(0xFFCEDDEB),
                                      height: 1.4,
                                    )),
                          ),
                          const Spacer(flex: 2),
                          const _Horizon(),
                          const SizedBox(height: 26),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 70),
                            child: Semantics(
                              label: 'Starting Smart App Lock',
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: const LinearProgressIndicator(
                                  key: Key('splash_loading'),
                                  minHeight: 7,
                                  backgroundColor: Color(0xFF12464D),
                                  color: Color(0xFF00E1CD),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 48),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      );
}

class _SplashEmblem extends StatelessWidget {
  const _SplashEmblem();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: 178,
          height: 178,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: <Color>[
              const Color(0xFF00F2D7).withValues(alpha: .26),
              const Color(0xFF00BDB7).withValues(alpha: .08),
              Colors.transparent,
            ]),
            boxShadow: <BoxShadow>[
              BoxShadow(
                  color: const Color(0xFF00D9C4).withValues(alpha: .18),
                  blurRadius: 65,
                  spreadRadius: 10),
            ],
          ),
          child: CustomPaint(
            painter: _ShieldPainter(),
            child: const Center(
                child: Icon(Icons.lock_rounded,
                    color: Colors.white,
                    size: 61,
                    shadows: <Shadow>[
                  Shadow(color: Color(0xAA8CFFF4), blurRadius: 18)
                ])),
          ),
        ),
      );
}

class _ShieldPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * .5, size.height * .09)
      ..lineTo(size.width * .84, size.height * .24)
      ..quadraticBezierTo(size.width * .88, size.height * .26, size.width * .87,
          size.height * .33)
      ..cubicTo(size.width * .86, size.height * .66, size.width * .71,
          size.height * .82, size.width * .5, size.height * .91)
      ..cubicTo(size.width * .29, size.height * .82, size.width * .14,
          size.height * .66, size.width * .13, size.height * .33)
      ..quadraticBezierTo(size.width * .12, size.height * .26, size.width * .16,
          size.height * .24)
      ..close();
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeJoin = StrokeJoin.round
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          Color(0xFF91FFF2),
          Color(0xFF00EBD1),
          Color(0xFF00AFA9)
        ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Horizon extends StatelessWidget {
  const _Horizon();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
          height: 75,
          width: double.infinity,
          child: CustomPaint(painter: _HorizonPainter()),
        ),
      );
}

class _HorizonPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height)
      ..quadraticBezierTo(
          size.width * .5, -size.height * .5, size.width, size.height);
    final glow = Paint()
      ..color = const Color(0xFF00EBD1).withValues(alpha: .35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 15);
    canvas.drawPath(path, glow);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..shader = const LinearGradient(colors: <Color>[
        Colors.transparent,
        Color(0xFF00EBD1),
        Colors.transparent,
      ]).createShader(Offset.zero & size);
    canvas.drawPath(path, line);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _StartupError extends StatelessWidget {
  const _StartupError();

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF031322),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
                const Icon(Icons.error_outline_rounded,
                    color: Color(0xFFFFC568), size: 48),
                const SizedBox(height: 20),
                Text('Unable to start',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: Colors.white, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Text('Please close and reopen the app.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .bodyLarge
                        ?.copyWith(color: const Color(0xFFCEDDEB))),
              ]),
            ),
          ),
        ),
      );
}
