import 'package:flutter/material.dart';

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
                              color: const Color(0xFF9DB9C8),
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
                                      ? const Color(0xFF31D6C0)
                                      : const Color(0xFF284355),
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
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Center(
          child: Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: <Color>[
                color.withValues(alpha: .22),
                color.withValues(alpha: .04),
              ]),
              border: Border.all(color: color.withValues(alpha: .35)),
              boxShadow: <BoxShadow>[
                BoxShadow(color: color.withValues(alpha: .08), blurRadius: 25),
              ],
            ),
            child: Icon(icon, size: 42, color: color),
          ),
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
          ExcludeSemantics(
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFF1CCDBA).withValues(alpha: .12),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, size: 21, color: const Color(0xFF31D6C0)),
            ),
          ),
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
                gradient: RadialGradient(colors: <Color>[
                  color.withValues(alpha: .22),
                  color.withValues(alpha: .04),
                ]),
                border: Border.all(color: color.withValues(alpha: .35)),
              ),
              child: Icon(icon, size: 34, color: color),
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
