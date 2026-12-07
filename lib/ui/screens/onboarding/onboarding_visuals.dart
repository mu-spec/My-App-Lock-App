import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';

/// Decorative icon tile used by first-run setup cards.
class OnboardingIcon extends StatelessWidget {
  const OnboardingIcon({
    super.key,
    required this.icon,
    this.color,
    this.size = 40,
  });

  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final Color accent = color ?? context.dsColors.primary;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              accent.withValues(alpha: 0.24),
              accent.withValues(alpha: 0.08),
            ],
          ),
          border: Border.all(color: accent.withValues(alpha: 0.28)),
          borderRadius: BorderRadius.circular(12),
          boxShadow: <BoxShadow>[
            BoxShadow(color: accent.withValues(alpha: 0.08), blurRadius: 12),
          ],
        ),
        child: Icon(icon, color: accent, size: size * 0.54),
      ),
    );
  }
}

/// A status-coloured, non-interactive illustration, not a health indicator.
class OnboardingStatusArtwork extends StatelessWidget {
  const OnboardingStatusArtwork({
    super.key,
    required this.icon,
    required this.color,
  });

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: 112,
        height: 112,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: <Color>[
            color.withValues(alpha: 0.20),
            color.withValues(alpha: 0.04),
          ]),
          border: Border.all(color: color.withValues(alpha: 0.35)),
          boxShadow: <BoxShadow>[
            BoxShadow(color: color.withValues(alpha: 0.10), blurRadius: 30),
          ],
        ),
        child: Icon(icon, size: 48, color: color),
      ),
    );
  }
}
