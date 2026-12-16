import 'package:flutter/material.dart';
import '../../design_system/ds_context.dart';
import '../../design_system/ds_palette.dart';
import '../../design_system/ds_palette_override.dart';

/// Decorative, dimensional icon surface. Labels and actions are supplied by
/// the surrounding control, so this artwork does not create extra semantics.
class PremiumIconTile extends StatelessWidget {
  const PremiumIconTile(
      {super.key, required this.icon, this.size = 48, this.accent});

  final IconData icon;
  final double size;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final scoped = Theme.of(context).extension<DsPaletteOverride>();
    if (scoped != null && scoped.onboardingPresentation) {
      return ExcludeSemantics(
          child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              scoped.palette.surface,
              scoped.palette.surfaceElevated
            ],
          ),
          borderRadius: BorderRadius.circular(size * .28),
          border:
              Border.all(color: scoped.palette.border.withValues(alpha: .3)),
          boxShadow: <BoxShadow>[
            BoxShadow(
                color: scoped.palette.textPrimary.withValues(alpha: .04),
                blurRadius: 5,
                offset: const Offset(0, 2)),
          ],
        ),
        child: Icon(icon, size: size * .64, color: scoped.palette.primary),
      ));
    }
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final double radius = size * .28;
    // Stage 8: the non-onboarding tile surface joins the approved identity
    // family (cobalt/icy surfaces, electric-blue ink). Legacy mint/teal
    // treatment removed; an explicit accent still wins.
    final DsPalette palette = context.dsColors;
    final Color ink = accent == null
        ? palette.primary
        : dark
            ? accent!
            : Color.lerp(accent!, Colors.black, .42)!;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: dark
                ? const <Color>[Color(0xFF0A1D43), Color(0xFF061638)]
                : const <Color>[Colors.white, Color(0xFFF2F6FC)],
          ),
          border: Border.all(
              color: dark ? const Color(0xFF183A70) : const Color(0xFFC5D6EC)),
          boxShadow: <BoxShadow>[
            BoxShadow(
                color: dark ? const Color(0x330B48E8) : const Color(0x1A0B48E8),
                blurRadius: 12,
                offset: const Offset(0, 3)),
          ],
        ),
        child: Stack(alignment: Alignment.center, children: <Widget>[
          Positioned(
              top: 2,
              left: size * .2,
              right: size * .2,
              child: Container(
                  height: 1,
                  decoration: BoxDecoration(
                      gradient: LinearGradient(colors: <Color>[
                    Colors.transparent,
                    Colors.white.withValues(alpha: dark ? .38 : .55),
                    Colors.transparent,
                  ])))),
          ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (Rect bounds) => LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                Color.lerp(ink, Colors.white, dark ? .55 : .16)!,
                ink,
                Color.lerp(ink, Colors.black, .22)!,
              ],
            ).createShader(bounds),
            child: Icon(icon,
                size: size * .55,
                color: Colors.white,
                shadows: <Shadow>[
                  Shadow(
                      color: palette.primary.withValues(alpha: .5),
                      blurRadius: 12)
                ]),
          ),
        ]),
      ),
    );
  }
}
