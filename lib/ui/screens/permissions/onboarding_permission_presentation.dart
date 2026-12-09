import 'package:flutter/material.dart';
import '../../../design_system/design_system.dart';
import '../../widgets/premium_icon_tile.dart';
import '../onboarding/group_one_artwork.dart';
import '../onboarding/onboarding_premium_components.dart';
import '../onboarding/onboarding_permission_artwork.dart';
import '../onboarding/classic_slate_background.dart';
import '../onboarding/classic_slate.dart';

/// Visual framing used only when a permission detail is opened from onboarding.
/// It is purely presentational and does not imply a permission has been granted.
class OnboardingPermissionFrame extends StatelessWidget {
  const OnboardingPermissionFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration:
          BoxDecoration(gradient: ClassicSlateBackground.surfaceGradient),
      child: Column(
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
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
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
                                  margin:
                                      EdgeInsets.only(right: i == 4 ? 0 : 5),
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
      ),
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
        child: ClassicSlateAmbientGlow(
          child: icon == Icons.check_rounded
              ? const PinResultArtwork(success: true)
              : icon == Icons.error_outline
                  ? const ProtectionResultArtwork(
                      state: ProtectionArtworkState.unknown)
                  : icon == Icons.warning_amber_rounded
                      ? const PinResultArtwork(success: false)
                      : PermissionSetupArtwork(
                          kind: permissionArtForIcon(icon)),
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

/// Inset for disclosure text, preserving the complete visible wording.
class OnboardingDisclosureInset extends StatelessWidget {
  const OnboardingDisclosureInset({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: ClassicSlate.surface.withValues(alpha: .72),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: ClassicSlate.accent.withValues(alpha: .22)),
        ),
        child: child,
      );
}

/// Gives each disclosed point visual rhythm without altering the words or
/// collapsing them behind an interaction. Its plain-text semantics remain one
/// continuous disclosure, in the same order as the source string.
class OnboardingDisclosureCopy extends StatelessWidget {
  const OnboardingDisclosureCopy({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final lines = text.split('\n');
    final style = Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: ClassicSlate.text,
          height: 1.34,
        );
    return Text.rich(TextSpan(
      style: style,
      children: <InlineSpan>[
        for (var i = 0; i < lines.length; i++)
          TextSpan(
            text: '${lines[i]}${i == lines.length - 1 ? '' : '\n'}',
            style: i == 0 && !lines[i].startsWith('•')
                ? const TextStyle(fontWeight: FontWeight.w600)
                : null,
          ),
      ],
    ));
  }
}

/// Onboarding disclosure sections use the open layout of the approved setup
/// screens; the standard settings route retains its original card.
class OnboardingDisclosurePanel extends StatelessWidget {
  const OnboardingDisclosurePanel(
      {super.key,
      required this.onboardingStyle,
      this.title,
      required this.child});
  final bool onboardingStyle;
  final String? title;
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      onboardingStyle ? child : DsCard(title: title, child: child);
}

/// A consistent onboarding-only status hierarchy; callers supply the actual
/// state and all actionable instructions. No permission state is inferred.
class OnboardingStatusSummary extends StatelessWidget {
  const OnboardingStatusSummary(
      {super.key, required this.title, required this.message});
  final String title;
  final String message;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.dsColors;
    return Column(children: <Widget>[
      Text(title,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.3)),
      const SizedBox(height: DsSpacing.sm),
      Text(message,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: palette.textSecondary, height: 1.35)),
    ]);
  }
}
