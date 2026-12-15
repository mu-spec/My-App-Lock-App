import 'package:flutter/material.dart';

import '../design_system.dart';

/// The shared premium card surface from the approved concept boards:
/// a soft diagonal gradient over the identity palette, a hairline
/// `#183A70`-family border, and a deep ambient shadow (plus an optional
/// electric-blue glow for hero cards). Used by every screen family so
/// cards never drift apart.
class PremiumCard extends StatelessWidget {
  const PremiumCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.borderRadius = DsRadii.lg,
    this.onTap,
    this.showGlow = false,
  });

  /// Card content.
  final Widget child;

  /// Inner padding around [child].
  final EdgeInsetsGeometry padding;

  /// Optional outer margin (keeps gutters consistent when nested).
  final EdgeInsetsGeometry? margin;

  /// Corner radius (defaults to the design-system `lg` step).
  final double borderRadius;

  /// Optional tap handler; when null the card is a plain surface.
  final VoidCallback? onTap;

  /// Adds the subtle electric-blue glow used on hero/emphasis cards.
  final bool showGlow;

  @override
  Widget build(BuildContext context) {
    final colors = context.dsColors;
    final bool isDark = colors.brightness == Brightness.dark;

    final Widget card = Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const <Color>[Color(0xFF0A1D43), Color(0xFF071431)]
              : const <Color>[Color(0xFFFFFFFF), Color(0xFFF6F9FF)],
        ),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: colors.border.withValues(alpha: isDark ? 0.85 : 1.0),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: isDark
                ? const Color(0xFF020817).withValues(alpha: 0.45)
                : const Color(0xFF1D3A7A).withValues(alpha: 0.10),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
          if (showGlow && isDark)
            BoxShadow(
              color: colors.primary.withValues(alpha: 0.18),
              blurRadius: 28,
              offset: const Offset(0, 4),
            ),
        ],
      ),
      child: child,
    );

    if (onTap == null) {
      return card;
    }
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: card,
    );
  }
}
