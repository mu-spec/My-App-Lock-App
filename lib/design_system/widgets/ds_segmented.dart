import 'package:flutter/material.dart';

import '../ds_context.dart';
import '../ds_palette.dart';

/// One option of a [DsSegmented] filter.
class DsSegment<T> {
  const DsSegment({required this.value, this.label, this.count});

  final T value;

  /// The segment word (kept as its own text node so exact-label lookups
  /// and semantics stay stable).
  final String? label;

  /// Optional genuine count rendered as a separate "(N)" text node
  /// beside [label] (Stage 3: "All (44)" without changing the label).
  final int? count;
}

/// Generic single-select segmented control (Phase 3D).
///
/// Wraps Material 3's [SegmentedButton] with the design-system palette so
/// screens never style raw Material components themselves. Used by the
/// Apps tab filters (All / Protected / Unprotected) and reusable for
/// future filter bars.
class DsSegmented<T> extends StatelessWidget {
  const DsSegmented({
    super.key,
    required this.segments,
    required this.selected,
    required this.onSelected,
    this.style,
  });

  final List<DsSegment<T>> segments;
  final T selected;
  final ValueChanged<T> onSelected;
  final ButtonStyle? style;

  @override
  Widget build(BuildContext context) {
    final DsPalette palette = context.dsColors;
    return SegmentedButton<T>(
      showSelectedIcon: false,
      segments: <ButtonSegment<T>>[
        for (final DsSegment<T> segment in segments)
          ButtonSegment<T>(
            value: segment.value,
            label: segment.label == null && segment.count == null
                ? const SizedBox.shrink()
                : segment.count == null
                    ? Text(segment.label!)
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(segment.label!),
                          const SizedBox(width: 3),
                          Text('(${segment.count})'),
                        ],
                      ),
          ),
      ],
      selected: <T>{selected},
      onSelectionChanged: (Set<T> selection) => onSelected(selection.first),
      // Palette defaults first; a caller-provided style wins where set
      // (Stage 3: the Apps filter bar overrides the concept colors).
      style: ButtonStyle(
        visualDensity: VisualDensity.compact,
        // Approved concept: the selected segment is solid electric blue
        // with readable WHITE text (never deep blue on blue); unselected
        // segments use icy ink on the surface track.
        backgroundColor: WidgetStateProperty.resolveWith<Color?>(
          (Set<WidgetState> states) => states.contains(WidgetState.selected)
              ? palette.primary
              : palette.surface,
        ),
        foregroundColor: WidgetStateProperty.resolveWith<Color?>(
          (Set<WidgetState> states) => states.contains(WidgetState.selected)
              ? palette.onPrimary
              : palette.textPrimary,
        ),
        side: WidgetStatePropertyAll<BorderSide>(
          BorderSide(color: palette.border.withValues(alpha: 0.6)),
        ),
        textStyle: WidgetStatePropertyAll<TextStyle?>(
          Theme.of(context).textTheme.labelMedium?.copyWith(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
        ),
      ).merge(style ?? const ButtonStyle()),
    );
  }
}
