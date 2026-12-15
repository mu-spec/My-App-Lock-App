import 'package:flutter/material.dart';

import '../design_system.dart';

/// Concept-spec status chip: a fully-rounded pill with a leading dot,
/// tinted background and matching ink. Used for level chips
/// (Standard / Sensitive / Critical), Active/Inactive states and
/// compact counters across the app.
class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.label,
    required this.color,
    this.filled = true,
  });

  final String label;

  /// The chip's semantic color (level color, success, etc.).
  final Color color;

  /// `true` = tinted pill with colored ink (default, concept style);
  /// `false` = solid pill with white ink (for dense emphasis).
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final Color background = filled ? color.withValues(alpha: 0.15) : color;
    final Color ink = filled ? color : Colors.white;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(DsRadii.pill),
        border:
            filled ? Border.all(color: color.withValues(alpha: 0.45)) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: ink,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              height: 1.1,
              letterSpacing: 0.2,
              color: ink,
            ),
          ),
        ],
      ),
    );
  }
}
