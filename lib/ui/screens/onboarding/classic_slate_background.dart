import 'package:flutter/material.dart';

import 'classic_slate.dart';

/// Reusable first-run backgrounds; all colors come from Classic Slate.
abstract final class ClassicSlateBackground {
  /// Approved pattern and biometric treatment; also used for welcome and results.
  static final Gradient gradient = _slateGradient(.13);

  /// A lighter field gives PIN indicators and keypad a clean foreground.
  static final Gradient pinGradient = _slateGradient(.08);

  /// Slightly deeper backdrop separates existing permission and app surfaces.
  static final Gradient surfaceGradient = _slateGradient(.16);

  static Gradient _slateGradient(double depth) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          ClassicSlate.background,
          ClassicSlate.surface,
          Color.lerp(ClassicSlate.surface, ClassicSlate.accent, depth)!,
        ],
        stops: const <double>[0, .56, 1],
      );

  /// A barely raised, non-interactive backdrop. The grid keeps its exact size.
  static BoxDecoration get patternSurface => BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            ClassicSlate.card.withValues(alpha: .42),
            ClassicSlate.surface.withValues(alpha: .30),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: ClassicSlate.accent.withValues(alpha: .16)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: ClassicSlate.primary.withValues(alpha: .035),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      );
}

/// Paints light behind the existing artwork without changing its size,
/// semantics, hit testing or the illustration itself.
class ClassicSlateAmbientGlow extends StatelessWidget {
  const ClassicSlateAmbientGlow({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: const _AmbientGlowPainter(),
        child: child,
      );
}

class _AmbientGlowPainter extends CustomPainter {
  const _AmbientGlowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double radius = size.longestSide * .90;
    final Rect bounds = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            ClassicSlate.accent.withValues(alpha: .17),
            ClassicSlate.card.withValues(alpha: .13),
            ClassicSlate.background.withValues(alpha: 0),
          ],
          stops: const <double>[0, .52, 1],
        ).createShader(bounds),
    );
  }

  @override
  bool shouldRepaint(covariant _AmbientGlowPainter oldDelegate) => false;
}
