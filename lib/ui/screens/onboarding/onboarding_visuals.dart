import 'package:flutter/material.dart';

import '../../widgets/premium_icon_tile.dart';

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
  Widget build(BuildContext context) =>
      PremiumIconTile(icon: icon, size: size, accent: color);
}

/// A status-coloured, non-interactive illustration, not a health indicator.
class OnboardingStatusArtwork extends StatelessWidget {
  const OnboardingStatusArtwork({
    super.key,
    required this.icon,
    required this.color,
    this.size = 112,
    this.iconSize = 60,
  });

  final IconData icon;
  final Color color;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: <Color>[
            color.withValues(alpha: 0.12),
            color.withValues(alpha: 0.035),
          ]),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Center(
          child: Container(
            width: size * .77,
            height: size * .77,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: color.withValues(alpha: .16)),
            ),
            child: Icon(icon, size: iconSize, color: color),
          ),
        ),
      ),
    );
  }
}
