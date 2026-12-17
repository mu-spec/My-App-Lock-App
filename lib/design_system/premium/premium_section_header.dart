import 'package:flutter/material.dart';

import '../design_system.dart';

/// Concept-spec section header: bold 17px title with an optional
/// muted subtitle and an optional trailing control (e.g. an
/// "All apps"-style action or a count chip).
class PremiumSectionHeader extends StatelessWidget {
  const PremiumSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.padding = const EdgeInsets.only(bottom: 12),
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.dsColors;
    // Wrap (not Row): the heading keeps its own line at ordinary widths —
    // a wide trailing control (count pill + action) flows beneath instead
    // of squeezing the title into a wrap.
    return Padding(
      padding: padding,
      child: Wrap(
        spacing: 12,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  // Section-heading role: 17-18sp, weight 600.
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                  color: colors.textPrimary,
                ),
              ),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      height: 1.35,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
            ],
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}
