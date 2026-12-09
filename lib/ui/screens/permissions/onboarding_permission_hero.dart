import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';
import '../onboarding/onboarding_premium_components.dart';
import 'onboarding_permission_presentation.dart';

/// Presentation only: caller supplies the real permission status.
class OnboardingPermissionHero extends StatelessWidget {
  const OnboardingPermissionHero(
      {super.key,
      required this.icon,
      required this.title,
      required this.status,
      required this.statusColor,
      this.recommended = false});
  final IconData icon;
  final String title;
  final String status;
  final Color statusColor;
  final bool recommended;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.dsColors;
    return Column(children: <Widget>[
      OnboardingPermissionArtwork(icon: icon, color: palette.primary),
      const SizedBox(height: DsSpacing.md),
      Text(title,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.4)),
      const SizedBox(height: DsSpacing.sm),
      Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            OnboardingStateBadge(
                label: status,
                attention: statusColor == palette.warning ||
                    statusColor == palette.danger),
            OnboardingStateBadge(
                label: recommended ? 'Recommended' : 'Required'),
          ]),
    ]);
  }
}
