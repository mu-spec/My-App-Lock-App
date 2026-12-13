import 'package:flutter/material.dart';
import '../../widgets/premium_icon_tile.dart';
import '../onboarding/onboarding_visuals.dart';

/// Visual framing used only when a permission detail is opened from onboarding.
/// It is purely presentational and does not imply a permission has been granted.
class OnboardingPermissionFrame extends StatelessWidget {
  const OnboardingPermissionFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 4),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Semantics(
                    label: 'Setup step 3 of 5: Permissions',
                    child: ExcludeSemantics(
                      child: Text(
                        'SETUP  3 OF 5  ·  PERMISSIONS',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: const Color(0xFF64748B),
                              letterSpacing: 1.1,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: List<Widget>.generate(
                        5,
                        (int i) => Expanded(
                              child: Container(
                                height: 3,
                                margin: EdgeInsets.only(right: i == 4 ? 0 : 5),
                                decoration: BoxDecoration(
                                  color: i == 2
                                      ? const Color(0xFF475569)
                                      : const Color(0xFF94A3B8),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            )),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 568),
              child: child,
            ),
          ),
        ),
      ],
    );
  }
}

/// Decorative artwork; the accompanying status text remains authoritative.
class OnboardingPermissionArtwork extends StatelessWidget {
  const OnboardingPermissionArtwork(
      {super.key, required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Center(
        child: OnboardingStatusArtwork(
          icon: icon,
          color: color,
          size: 104,
          iconSize: 52,
        ),
      );
}

/// A labelled visual section for important information; the icon is decorative.
class OnboardingDisclosureHeading extends StatelessWidget {
  const OnboardingDisclosureHeading(
      {super.key, required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          PremiumIconTile(icon: icon, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Text(title,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
          ),
        ],
      );
}

/// Compact status heading gives disclosure content more room on screen.
class OnboardingPermissionStatusHeader extends StatelessWidget {
  const OnboardingPermissionStatusHeader({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
  });
  final IconData icon;
  final Color color;
  final String title;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          ExcludeSemantics(
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: .08),
                border: Border.all(color: color.withValues(alpha: .35)),
              ),
              child: Icon(icon, size: 39, color: color),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(title,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    )),
          ),
        ],
      );
}
