import 'package:flutter/material.dart';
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
    final Color ink = accent == null
        ? (dark ? const Color(0xFF36E7CD) : const Color(0xFF007F78))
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
                ? const <Color>[
                    Color(0xFF205E6B),
                    Color(0xFF0B3748),
                    Color(0xFF092938)
                  ]
                : const <Color>[
                    Color(0xFFE2FAF5),
                    Color(0xFFB8E9E2),
                    Color(0xFFDAF4F0)
                  ],
          ),
          border: Border.all(
              color: dark ? const Color(0xFF378A8C) : const Color(0xFF9CCFCA)),
          boxShadow: <BoxShadow>[
            BoxShadow(
                color: dark ? const Color(0x331CDCC5) : const Color(0x1A087F77),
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
                    Colors.white.withValues(alpha: .38),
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
                shadows: dark
                    ? const <Shadow>[
                        Shadow(color: Color(0x8051EBD6), blurRadius: 12)
                      ]
                    : null),
          ),
        ]),
      ),
    );
  }
}
