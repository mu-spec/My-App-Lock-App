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

/// Shared premium illustration slot for setup screens: a locally bundled
/// PNG with a restrained one-shot entrance (fade + rise). Static under the
/// reduced-motion setting, so routes still settle deterministically — it
/// never loops. Decorative only; copy and controls remain real widgets.
class SetupIllustration extends StatelessWidget {
  const SetupIllustration({
    super.key,
    required this.asset,
    this.height = 140,
    this.aspectRatio = 1,
  });

  /// Asset path under `assets/illustrations/onboarding/`.
  final String asset;
  final double height;

  /// Width-per-height of the slot. Square (1) for the round illustrations;
  /// landscape art (e.g. unlock_methods) supplies its natural ratio so the
  /// box hugs the picture instead of reserving dead vertical space.
  final double aspectRatio;

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    // Tight box, centered: the approved (transparent, tightly cropped)
    // artwork fills its container instead of letterboxing inside a
    // full-width or square frame.
    return ExcludeSemantics(
      child: Center(
        child: SizedBox(
          height: height,
          width: height * aspectRatio,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: reduceMotion ? 1 : 0, end: 1),
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 480),
            curve: Curves.easeOutCubic,
            builder: (context, t, child) => Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, (1 - t) * 12),
                child: child,
              ),
            ),
            child: Image.asset(asset, fit: BoxFit.contain),
          ),
        ),
      ),
    );
  }
}
