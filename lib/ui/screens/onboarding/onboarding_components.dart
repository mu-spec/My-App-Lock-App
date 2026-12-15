import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';
import 'group_one_artwork.dart';
import 'onboarding_typography.dart';
import 'premium_setup.dart';

/// Reusable onboarding spacing and geometry targets (Phase 2.3A).
///
/// Standard horizontal margins are 20–24dp and compact margins ~16dp;
/// cards use 14–18dp padding with 10–14dp spacing on a 4/8dp rhythm.
abstract final class OnboardingSpace {
  /// Page gutter: 24dp normally, 16dp on compact widths (<360dp).
  static EdgeInsets page(BuildContext context) {
    final double gutter = MediaQuery.sizeOf(context).width < 360 ? 16 : 24;
    return EdgeInsets.fromLTRB(gutter, 8, gutter, 28);
  }

  static const double cardPad = 16;
  static const double cardGap = 12;
  static const double sectionGap = 20;
}

/// Compact onboarding card: consistent corners, subtle border, restrained
/// depth, aligned content — no heavy or rectangular shadows.
class OnboardingCard extends StatelessWidget {
  const OnboardingCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(OnboardingSpace.cardPad),
    this.elevated = false,
    this.prominent = false,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool elevated;
  final bool prominent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final DsPalette palette = context.dsColors;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: Ink(
        decoration: BoxDecoration(
          color: elevated || prominent
              ? PremiumSetup.palette.surfaceElevated
              : PremiumSetup.palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: prominent
                ? PremiumSetup.accent.withValues(alpha: 0.7)
                : palette.border.withValues(alpha: 0.7),
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.14),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Aligned icon container for unlock options and information cards.
class OnboardingIconTile extends StatelessWidget {
  const OnboardingIconTile({
    super.key,
    required this.glyph,
    this.size = 48,
    this.prominent = false,
  });

  final GroupOneGlyph glyph;
  final double size;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: prominent
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  PremiumSetup.accent,
                  PremiumSetup.deepPrimary,
                ],
              )
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  PremiumSetup.palette.surfaceElevated,
                  PremiumSetup.palette.surface,
                ],
              ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: prominent
              ? Colors.white.withValues(alpha: 0.22)
              : PremiumSetup.palette.border.withValues(alpha: 0.6),
        ),
      ),
      child: Center(
        child: GroupOneIcon(
          glyph: glyph,
          color: prominent ? Colors.white : PremiumSetup.accent,
          size: size * 0.56,
        ),
      ),
    );
  }
}

/// Small pill badge for eyebrows and status labels.
class OnboardingBadge extends StatelessWidget {
  const OnboardingBadge({
    super.key,
    required this.label,
    this.color,
  });

  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final Color tint = color ?? PremiumSetup.cyan;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tint.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: OnboardingType.badge(context).copyWith(color: tint),
      ),
    );
  }
}
