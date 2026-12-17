import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';

/// Dedicated Security Center detail destination (approved organization:
/// the overview stays compact; controls live behind their own routes).
///
/// The owning screen keeps state ownership and callbacks: it passes a
/// builder over its own state plus a [listenable] that notifies whenever
/// that state changes, so toggles and status updates made on this route
/// rebuild live while the controls themselves are unchanged.
class SecurityDetailDestination extends StatelessWidget {
  const SecurityDetailDestination({
    super.key,
    required this.title,
    required this.subtitle,
    required this.listenable,
    required this.section,
  });

  /// Left-aligned page heading (board: back arrow + title).
  final String title;

  /// Supporting line beneath the heading.
  final String subtitle;

  /// Notified by the owning screen whenever its relevant state changes.
  final Listenable listenable;

  /// Builds the control section from the owning screen's state.
  final Widget Function(BuildContext context) section;

  @override
  Widget build(BuildContext context) {
    final DsPalette palette = context.dsColors;
    final ThemeData theme = Theme.of(context);
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: Text(title)),
      body: ListenableBuilder(
        listenable: listenable,
        builder: (BuildContext context, Widget? _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: <Widget>[
            Text(
              subtitle,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: palette.textSecondary),
            ),
            const SizedBox(height: 16),
            section(context),
          ],
        ),
      ),
    );
  }
}
