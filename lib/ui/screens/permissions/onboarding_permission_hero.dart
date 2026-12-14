import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';
import 'onboarding_permission_presentation.dart';

/// Presentation only: the status text is supplied by the caller's real state.
class OnboardingPermissionHero extends StatelessWidget {
  const OnboardingPermissionHero({
    super.key,
    required this.icon,
    required this.title,
    required this.status,
    required this.statusColor,
    this.recommended = false,
    this.image,
  });

  final IconData icon;
  final String title;
  final String status;
  final Color statusColor;
  final bool recommended;

  /// Optional bundled illustration for onboarding presentation.
  final String? image;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.dsColors;
    return Column(children: <Widget>[
      OnboardingPermissionArtwork(
          icon: icon, color: palette.primary, image: image),
      const SizedBox(height: DsSpacing.md),
      Text(title,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: DsSpacing.sm),
      Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: .09),
                border: Border.all(color: statusColor.withValues(alpha: .28)),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Text(status,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium?.copyWith(
                      color: statusColor, fontWeight: FontWeight.w800)),
            ),
            if (recommended)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: palette.surfaceElevated,
                  border:
                      Border.all(color: palette.border.withValues(alpha: .35)),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Text('Recommended',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelMedium?.copyWith(
                        color: palette.primary, fontWeight: FontWeight.w800)),
              ),
          ]),
    ]);
  }
}
