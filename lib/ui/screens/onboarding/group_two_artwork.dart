import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';

/// Static, decorative example only; it never displays a user's pattern.
///
/// Phase 2: renders the approved premium 3D pattern illustration (the
/// public widget type and semantics are unchanged for existing callers
/// and tests).
class PatternSetupArtwork extends StatelessWidget {
  const PatternSetupArtwork({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
          // Same footprint as the original vector artwork so the pattern
          // entry layout (and its gesture geometry) is unchanged.
          width: 158,
          height: 104,
          child: Image.asset(
            'assets/illustrations/onboarding/pattern_security.png',
            fit: BoxFit.contain,
          ),
        ),
      );
}

/// The visual never asserts availability; the caller supplies real state and
/// accompanying text. The icon itself is decorative.
///
/// Phase 2: the premium fingerprint-scanner illustration with a genuine
/// unavailable overlay — the slash appears only when the caller's real
/// availability state says so, never as decoration. When availability is
/// real, a single scanning sweep plays once on entry (it never loops, so
/// routes settle deterministically) and is static under reduced motion.
class BiometricSetupArtwork extends StatelessWidget {
  const BiometricSetupArtwork({super.key, required this.unavailable});
  final bool unavailable;

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    final DsPalette palette = context.dsColors;
    return ExcludeSemantics(
      child: SizedBox(
        width: 184,
        height: 184,
        child: Stack(alignment: Alignment.center, children: <Widget>[
          Padding(
            padding: EdgeInsets.all(6),
            child: Image.asset(
              'assets/illustrations/onboarding/fingerprint_scanner.png',
              fit: BoxFit.contain,
            ),
          ),
          if (!unavailable && !reduceMotion)
            const Positioned.fill(
              child: Padding(
                padding: EdgeInsets.all(6),
                child: _BiometricScanSweep(),
              ),
            ),
          // Refined, unmistakable unavailable marker: a small tinted
          // error medallion in the corner — no heavy slash across the
          // artwork. The caller's real state copy remains authoritative.
          if (unavailable)
            Positioned(
              right: 14,
              bottom: 18,
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: palette.background.withValues(alpha: 0.92),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: palette.danger.withValues(alpha: 0.55),
                    width: 1.4,
                  ),
                ),
                child: Icon(
                  Icons.error_outline_rounded,
                  size: 21,
                  color: palette.danger,
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// One-shot scanning light band: animates from top to bottom once when
/// first built, then paints nothing (progress completes at 1).
class _BiometricScanSweep extends StatefulWidget {
  const _BiometricScanSweep();

  @override
  State<_BiometricScanSweep> createState() => _BiometricScanSweepState();
}

class _BiometricScanSweepState extends State<_BiometricScanSweep>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
  );

  @override
  void initState() {
    super.initState();
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          painter: _ScanSweepPainter(progress: _controller.value),
        ),
      );
}

class _ScanSweepPainter extends CustomPainter {
  const _ScanSweepPainter({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) {
      return;
    }
    final double y = size.height * (0.14 + progress * 0.72);
    final Rect band =
        Rect.fromLTWH(size.width * .16, y - 1.6, size.width * .68, 3.2);
    final double fade = progress < .15
        ? progress / .15
        : progress > .85
            ? (1 - progress) / .15
            : 1.0;
    canvas.drawRect(
      band,
      Paint()
        ..shader = LinearGradient(
          colors: <Color>[
            PremiumTokens.cyanAccent.withValues(alpha: 0),
            PremiumTokens.cyanAccent.withValues(alpha: .85 * fade),
            PremiumTokens.cyanAccent.withValues(alpha: 0),
          ],
        ).createShader(band),
    );
  }

  @override
  bool shouldRepaint(covariant _ScanSweepPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _UnavailableSlashPainter extends CustomPainter {
  const _UnavailableSlashPainter();
  @override
  void paint(Canvas canvas, Size size) {
    const start = Offset(56, 132), end = Offset(132, 54);
    canvas.drawLine(
      start,
      end,
      Paint()
        ..color = PremiumTokens.background
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      start,
      end,
      Paint()
        ..color = PremiumTokens.danger
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
