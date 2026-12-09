import 'package:flutter/material.dart';

import 'classic_slate.dart';
import 'group_one_artwork.dart';

/// Consistent, decorative icon treatment for onboarding permission states.
/// Status is always supplied separately by the caller's actual probe.
class OnboardingGlyphEmblem extends StatelessWidget {
  const OnboardingGlyphEmblem({
    super.key,
    required this.icon,
    this.color = ClassicSlate.primary,
    this.size = 104,
  });

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
          width: size,
          height: size,
          child: Center(
            child: Container(
              width: size * .78,
              height: size * .78,
              decoration: BoxDecoration(
                color: ClassicSlate.card,
                borderRadius: BorderRadius.circular(size * .24),
                border: Border.all(
                    color: ClassicSlate.accent.withValues(alpha: .4)),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: ClassicSlate.primary.withValues(alpha: .09),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Icon(icon, color: color, size: size * .43),
            ),
          ),
        ),
      );
}

/// Text remains deep slate even for an amber attention marker, preserving
/// contrast while never implying that a permission is enabled.
class OnboardingStateBadge extends StatelessWidget {
  const OnboardingStateBadge({
    super.key,
    required this.label,
    this.attention = false,
    this.enabled = false,
  });
  final String label;
  final bool attention;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: (attention ? ClassicSlate.warning : ClassicSlate.primary)
              .withValues(alpha: attention ? .10 : .07),
          border: Border.all(
              color: (attention ? ClassicSlate.warning : ClassicSlate.accent)
                  .withValues(alpha: .35)),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
          Icon(
            enabled ? Icons.check_circle_rounded : Icons.circle,
            color: attention ? ClassicSlate.warning : ClassicSlate.primary,
            size: enabled ? 13 : 7,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: ClassicSlate.primary, fontWeight: FontWeight.w800)),
          ),
        ]),
      );
}

class OnboardingSectionLabel extends StatelessWidget {
  const OnboardingSectionLabel({super.key, required this.title});
  final String title;
  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        child: Text(title,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: ClassicSlate.primary,
                fontWeight: FontWeight.w800,
                letterSpacing: .5)),
      );
}

enum ProtectionArtworkState { active, incomplete, unknown, checking }

/// Decorative only. The health classifier and accompanying text remain the
/// source of truth; the shield never decides or announces a security state.
class ProtectionResultArtwork extends StatelessWidget {
  const ProtectionResultArtwork({super.key, required this.state});
  final ProtectionArtworkState state;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: state == ProtectionArtworkState.active ||
                state == ProtectionArtworkState.incomplete
            ? PinResultArtwork(success: state == ProtectionArtworkState.active)
            : SizedBox(
                width: 168,
                height: 168,
                child: Stack(alignment: Alignment.center, children: <Widget>[
                  Positioned.fill(
                      child: CustomPaint(painter: _ShieldPainter(state))),
                  Icon(
                    switch (state) {
                      ProtectionArtworkState.active => Icons.check_rounded,
                      ProtectionArtworkState.incomplete =>
                        Icons.priority_high_rounded,
                      ProtectionArtworkState.unknown =>
                        Icons.question_mark_rounded,
                      ProtectionArtworkState.checking =>
                        Icons.more_horiz_rounded,
                    },
                    size: 37,
                    color: state == ProtectionArtworkState.active
                        ? ClassicSlate.card
                        : ClassicSlate.primary,
                  ),
                ]),
              ),
      );
}

class _ShieldPainter extends CustomPainter {
  const _ShieldPainter(this.state);
  final ProtectionArtworkState state;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 148, size.height / 148);
    const c = Offset(74, 74);
    canvas.drawCircle(
        c, 71, Paint()..color = ClassicSlate.card.withValues(alpha: .45));
    canvas.drawCircle(
        c,
        70,
        Paint()
          ..color = ClassicSlate.accent.withValues(alpha: .28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);
    canvas.drawCircle(
        c, 56, Paint()..color = ClassicSlate.surface.withValues(alpha: .75));
    final p = Path()
      ..moveTo(74, 22)
      ..cubicTo(92, 30, 105, 34, 117, 37)
      ..lineTo(117, 70)
      ..cubicTo(117, 97, 100, 116, 74, 128)
      ..cubicTo(48, 116, 31, 97, 31, 70)
      ..lineTo(31, 37)
      ..cubicTo(43, 34, 56, 30, 74, 22)
      ..close();
    final active = state == ProtectionArtworkState.active;
    canvas.drawShadow(p, ClassicSlate.primary.withValues(alpha: .20), 8, false);
    canvas.drawPath(
        p, Paint()..color = active ? ClassicSlate.primary : ClassicSlate.card);
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = state == ProtectionArtworkState.incomplete
            ? ClassicSlate.warning
            : ClassicSlate.accent,
    );
    final inner = Path()
      ..moveTo(74, 33)
      ..cubicTo(90, 40, 100, 43, 106, 45)
      ..lineTo(106, 69)
      ..cubicTo(106, 91, 94, 106, 74, 116)
      ..cubicTo(54, 106, 42, 91, 42, 69)
      ..lineTo(42, 45)
      ..cubicTo(48, 43, 58, 40, 74, 33)
      ..close();
    canvas.drawPath(
        inner,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = (active ? ClassicSlate.card : ClassicSlate.accent)
              .withValues(alpha: .30));
    final mark = Offset(112, 110);
    canvas.drawCircle(mark, 15, Paint()..color = ClassicSlate.card);
    canvas.drawCircle(
        mark,
        13,
        Paint()
          ..color = state == ProtectionArtworkState.incomplete
              ? ClassicSlate.warning.withValues(alpha: .16)
              : ClassicSlate.surface);
    final marker = Paint()
      ..color = ClassicSlate.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    if (active) {
      final tick = Path()
        ..moveTo(106, 110)
        ..lineTo(110, 114)
        ..lineTo(118, 106);
      canvas.drawPath(tick, marker);
    } else if (state == ProtectionArtworkState.incomplete) {
      canvas.drawLine(const Offset(112, 104), const Offset(112, 111), marker);
      canvas.drawCircle(
          const Offset(112, 115), 1, Paint()..color = ClassicSlate.primary);
    } else if (state == ProtectionArtworkState.unknown) {
      canvas.drawCircle(const Offset(110, 108), 4, marker);
      canvas.drawLine(const Offset(113, 111), const Offset(117, 115), marker);
    } else {
      canvas.drawCircle(mark, 5, marker);
      canvas.drawLine(const Offset(112, 107), const Offset(112, 110), marker);
      canvas.drawLine(const Offset(112, 110), const Offset(115, 112), marker);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ShieldPainter oldDelegate) =>
      oldDelegate.state != state;
}
