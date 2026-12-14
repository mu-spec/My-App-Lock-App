import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';

/// First-run pattern and biometrics surfaces; all colors come from the
/// locked premium midnight identity (deep navy with restrained cobalt
/// depth — no Classic Slate light gradient remains on setup routes).
abstract final class GroupTwoBackground {
  static final Gradient gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[
      PremiumTokens.background,
      PremiumTokens.surface,
      Color.lerp(PremiumTokens.surface, PremiumTokens.primaryLight, .10)!,
    ],
    stops: const <double>[0, .56, 1],
  );

  /// A barely raised, non-interactive backdrop. The grid keeps its exact size.
  static BoxDecoration get patternSurface => BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            PremiumTokens.card.withValues(alpha: .55),
            PremiumTokens.surface.withValues(alpha: .40),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border:
            Border.all(color: PremiumTokens.border.withValues(alpha: .55)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: PremiumTokens.primary.withValues(alpha: .10),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      );
}

/// Paints light behind the existing artwork without changing its size,
/// semantics, hit testing or the illustration itself.
class GroupTwoAmbientGlow extends StatelessWidget {
  const GroupTwoAmbientGlow({super.key, required this.child});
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
            PremiumTokens.primaryLight.withValues(alpha: .16),
            PremiumTokens.cyanAccent.withValues(alpha: .07),
            PremiumTokens.background.withValues(alpha: 0),
          ],
          stops: const <double>[0, .52, 1],
        ).createShader(bounds),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
