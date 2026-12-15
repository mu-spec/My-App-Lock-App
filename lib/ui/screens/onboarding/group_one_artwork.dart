import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';
import 'classic_slate.dart';
import 'onboarding_visuals.dart';
import 'premium_setup.dart';

/// Decorative artwork for Group 1 only. It is not a protection indicator.
class WelcomePrivacyArtwork extends StatelessWidget {
  const WelcomePrivacyArtwork({super.key});

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
        child: SizedBox(
          width: 290,
          height: 280,
          child: CustomPaint(painter: _WelcomePainter()),
        ),
      );
}

class _WelcomePainter extends CustomPainter {
  const _WelcomePainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 290, size.height / 280);
    const primary = ClassicSlate.primary;
    const accent = ClassicSlate.accent;
    const light = ClassicSlate.surface;
    final glow = const Rect.fromLTWH(12, 12, 266, 260);
    canvas.drawCircle(
        const Offset(145, 136),
        130,
        Paint()
          ..shader = RadialGradient(colors: [
            accent.withValues(alpha: .25),
            accent.withValues(alpha: 0)
          ]).createShader(glow));
    // Two faint arcs suggest a private space around the device.
    for (final radius in <double>[106, 124]) {
      canvas.drawCircle(
          const Offset(145, 137),
          radius,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = accent.withValues(alpha: .22));
    }
    canvas.save();
    canvas.translate(137, 135);
    canvas.rotate(.12);
    final body = RRect.fromRectAndRadius(
        const Rect.fromLTWH(-67, -105, 134, 210), const Radius.circular(24));
    final path = Path()..addRRect(body);
    canvas.drawShadow(path, primary.withValues(alpha: .30), 12, false);
    canvas.drawRRect(
        body,
        Paint()
          ..shader = const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [ClassicSlate.primaryLight, primary])
              .createShader(body.outerRect));
    final screen = RRect.fromRectAndRadius(
        const Rect.fromLTWH(-60, -98, 120, 196), const Radius.circular(18));
    canvas.drawRRect(screen, Paint()..color = light);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(-20, -91, 40, 5), const Radius.circular(4)),
        Paint()..color = primary.withValues(alpha: .65));
    for (var row = 0; row < 3; row++) {
      for (var col = 0; col < 2; col++) {
        final rect = Rect.fromLTWH(-44 + col * 47, -72 + row * 48, 37, 37);
        canvas.drawRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(10)),
            Paint()
              ..color = (row == 0 && col == 0 ? primary : accent)
                  .withValues(alpha: row == 0 && col == 0 ? .9 : .65));
        final c = rect.center;
        if (row == 0 && col == 0) {
          final p = Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round
            ..color = ClassicSlate.card;
          canvas.drawRRect(
              RRect.fromRectAndRadius(
                  Rect.fromCenter(center: c, width: 18, height: 13),
                  const Radius.circular(3)),
              p);
          canvas.drawLine(
              Offset(c.dx - 8, c.dy - 5), Offset(c.dx, c.dy + 1), p);
          canvas.drawLine(
              Offset(c.dx, c.dy + 1), Offset(c.dx + 8, c.dy - 5), p);
        } else {
          final line = Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeJoin = StrokeJoin.round
            ..strokeCap = StrokeCap.round
            ..color = ClassicSlate.card;
          final glyph = row * 2 + col;
          if (glyph == 1) {
            canvas.drawRRect(
                RRect.fromRectAndRadius(
                    Rect.fromCenter(center: c, width: 19, height: 16),
                    const Radius.circular(3)),
                line);
            canvas.drawCircle(
                c.translate(4, -4), 2, Paint()..color = ClassicSlate.card);
            canvas.drawPath(
                Path()
                  ..moveTo(c.dx - 8, c.dy + 5)
                  ..lineTo(c.dx - 2, c.dy - 1)
                  ..lineTo(c.dx + 3, c.dy + 4)
                  ..lineTo(c.dx + 6, c.dy + 1)
                  ..lineTo(c.dx + 9, c.dy + 5),
                line);
          } else if (glyph == 2) {
            canvas.drawRRect(
                RRect.fromRectAndRadius(
                    Rect.fromCenter(
                        center: c.translate(0, -1), width: 19, height: 14),
                    const Radius.circular(4)),
                line);
            canvas.drawPath(
                Path()
                  ..moveTo(c.dx - 4, c.dy + 6)
                  ..lineTo(c.dx - 4, c.dy + 9)
                  ..lineTo(c.dx, c.dy + 6),
                line);
          } else if (glyph == 3) {
            canvas.drawRRect(
                RRect.fromRectAndRadius(
                    Rect.fromCenter(center: c, width: 19, height: 14),
                    const Radius.circular(3)),
                line);
            canvas.drawLine(
                Offset(c.dx - 9, c.dy - 2), Offset(c.dx + 9, c.dy - 2), line);
            canvas.drawLine(
                Offset(c.dx + 3, c.dy + 3), Offset(c.dx + 6, c.dy + 3), line);
          } else if (glyph == 4) {
            canvas.drawCircle(c.translate(0, -4), 4, line);
            canvas.drawArc(
                Rect.fromCenter(
                    center: c.translate(0, 9), width: 18, height: 14),
                3.5,
                2.4,
                false,
                line);
          } else {
            canvas.drawArc(
                Rect.fromCenter(
                    center: c.translate(0, -4), width: 10, height: 12),
                3.14,
                3.14,
                false,
                line);
            canvas.drawRRect(
                RRect.fromRectAndRadius(
                    Rect.fromCenter(
                        center: c.translate(0, 4), width: 16, height: 12),
                    const Radius.circular(3)),
                line);
          }
        }
      }
    }
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(-15, 84, 30, 4), const Radius.circular(3)),
        Paint()..color = accent);
    canvas.restore();
    // Shield and lock are part of the illustration, not the app logo or status.
    final shield = _slateShield(const Rect.fromLTWH(198, 130, 54, 78));
    canvas.drawShadow(shield, primary.withValues(alpha: .35), 10, false);
    canvas.drawPath(
        shield,
        Paint()
          ..shader = const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [ClassicSlate.primaryLight, primary])
              .createShader(const Rect.fromLTWH(198, 130, 54, 78)));
    canvas.drawPath(
        shield,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = ClassicSlate.card.withValues(alpha: .7));
    final shackle = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..color = ClassicSlate.card;
    canvas.drawArc(
        const Rect.fromLTWH(216, 147, 18, 20), 3.14, 3.14, false, shackle);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(212, 158, 26, 21), const Radius.circular(5)),
        Paint()..color = ClassicSlate.card);
    canvas.drawCircle(const Offset(225, 166), 2.5, Paint()..color = primary);
    canvas.drawLine(
        const Offset(225, 168),
        const Offset(225, 173),
        Paint()
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round
          ..color = primary);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// A decorative PIN enrollment result, shown only after the existing state
/// machine has reported a mismatch or successful enrollment.
class PinResultArtwork extends StatelessWidget {
  const PinResultArtwork({super.key, required this.success});
  final bool success;

  @override
  Widget build(BuildContext context) => success
      // Enrollment success (Phase 2.3A): dedicated dimensional artwork on a
      // genuine transparent background — communicates credential
      // enrollment, never a claim about app protection.
      ? const SetupIllustration(
          asset: 'assets/illustrations/onboarding/enrollment_success.png',
          height: 150,
        )
      : ExcludeSemantics(
          child: SizedBox(
              width: 176,
              height: 152,
              child: CustomPaint(painter: _PinResultPainter(success: success))),
        );
}

class _PinResultPainter extends CustomPainter {
  const _PinResultPainter({required this.success});
  final bool success;

  @override
  void paint(Canvas canvas, Size size) {
    final Color color = success ? PremiumSetup.accent : PremiumTokens.warning;
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(size.width / 2, size.height * .53),
            width: 150,
            height: 130),
        Paint()..color = color.withValues(alpha: .055));
    final shield = _slateShield(const Rect.fromLTWH(42, 12, 92, 128));
    canvas.drawShadow(shield, color.withValues(alpha: .2), 6, false);
    canvas.drawPath(
        shield,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: success
                ? const [PremiumSetup.accent, PremiumSetup.deepPrimary]
                : const [PremiumTokens.textPrimary, PremiumTokens.surface],
          ).createShader(const Rect.fromLTWH(42, 12, 92, 128)));
    canvas.drawPath(
        shield,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = color);
    canvas.drawPath(
        _slateShield(const Rect.fromLTWH(47, 18, 82, 116)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = (success ? PremiumTokens.textPrimary : color)
              .withValues(alpha: .25));
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = success ? PremiumTokens.textPrimary : color;
    if (success) {
      canvas.drawPath(
          Path()
            ..moveTo(68, 75)
            ..lineTo(82, 89)
            ..lineTo(110, 59),
          ink);
    } else {
      canvas.drawLine(const Offset(88, 52), const Offset(88, 82), ink);
      canvas.drawCircle(const Offset(88, 96), 3.5, Paint()..color = color);
    }
    for (final x in <double>[21, 155]) {
      canvas.drawCircle(
          Offset(x, 68), 3, Paint()..color = color.withValues(alpha: .35));
      canvas.drawLine(
          Offset(x, 43),
          Offset(x, 35),
          Paint()
            ..color = color.withValues(alpha: .3)
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round);
    }
  }

  @override
  bool shouldRepaint(covariant _PinResultPainter oldDelegate) =>
      oldDelegate.success != success;
}

/// A small, unified line-icon family for the Group 1 choices. These are
/// decorative; their surrounding text supplies the accessible label.
enum GroupOneGlyph { pin, pattern, biometric, pinFour, pinSix }

class GroupOneIcon extends StatelessWidget {
  const GroupOneIcon(
      {super.key, required this.glyph, required this.color, this.size = 36});

  final GroupOneGlyph glyph;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Center(
            child: SizedBox.square(
                dimension: size,
                child: CustomPaint(
                    painter:
                        _GroupOneIconPainter(glyph: glyph, color: color)))),
      );
}

class _GroupOneIconPainter extends CustomPainter {
  const _GroupOneIconPainter({required this.glyph, required this.color});
  final GroupOneGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 48, size.height / 48);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color;
    switch (glyph) {
      case GroupOneGlyph.pin:
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                const Rect.fromLTWH(8, 7, 32, 34), const Radius.circular(8)),
            stroke);
        for (final y in <double>[16, 24, 32]) {
          for (final x in <double>[16, 24, 32]) {
            canvas.drawCircle(Offset(x, y), 1.9, fill);
          }
        }
      case GroupOneGlyph.pattern:
        canvas.drawPath(
            Path()
              ..moveTo(12, 12)
              ..lineTo(24, 24)
              ..lineTo(36, 12)
              ..lineTo(36, 36)
              ..lineTo(24, 36),
            stroke);
        for (final y in <double>[12, 24, 36]) {
          for (final x in <double>[12, 24, 36]) {
            canvas.drawCircle(Offset(x, y), 3, fill);
          }
        }
      case GroupOneGlyph.biometric:
        canvas.drawPath(
            Path()
              ..moveTo(9, 19)
              ..cubicTo(11, 10, 17, 6, 24, 6)
              ..cubicTo(32, 6, 38, 11, 39, 18),
            stroke);
        canvas.drawPath(
            Path()
              ..moveTo(7, 25)
              ..cubicTo(7, 14, 14, 9, 24, 9)
              ..cubicTo(34, 9, 41, 16, 41, 25),
            stroke);
        canvas.drawPath(
            Path()
              ..moveTo(12, 30)
              ..lineTo(12, 24)
              ..cubicTo(12, 17, 17, 13, 24, 13)
              ..cubicTo(31, 13, 36, 18, 36, 25)
              ..cubicTo(36, 31, 38, 35, 40, 38),
            stroke);
        canvas.drawPath(
            Path()
              ..moveTo(14, 38)
              ..cubicTo(16, 34, 17, 29, 17, 24)
              ..cubicTo(17, 20, 20, 17, 24, 17)
              ..cubicTo(28, 17, 31, 20, 31, 24)
              ..cubicTo(31, 34, 33, 39, 35, 42),
            stroke);
        canvas.drawPath(
            Path()
              ..moveTo(21, 41)
              ..cubicTo(23, 36, 23, 30, 23, 24)
              ..cubicTo(23, 22, 25, 22, 25, 24)
              ..cubicTo(25, 33, 26, 39, 28, 43),
            stroke);
      case GroupOneGlyph.pinFour:
      case GroupOneGlyph.pinSix:
        canvas.drawPath(
            Path()
              ..moveTo(17, 20)
              ..lineTo(17, 15)
              ..cubicTo(17, 6, 31, 6, 31, 15)
              ..lineTo(31, 20),
            stroke);
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                const Rect.fromLTWH(6, 19, 36, 21), const Radius.circular(6)),
            stroke);
        final count = glyph == GroupOneGlyph.pinFour ? 4 : 6;
        final gap = count == 4 ? 6.5 : 5.0;
        final start = 24 - (count - 1) * gap / 2;
        for (var i = 0; i < count; i++) {
          canvas.drawCircle(Offset(start + i * gap, 29.5), 1.7, fill);
        }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GroupOneIconPainter oldDelegate) =>
      oldDelegate.glyph != glyph || oldDelegate.color != color;
}

/// One proportional silhouette shared by the three Group 1 illustrations.
Path _slateShield(Rect r) {
  final x = r.left, y = r.top, w = r.width, h = r.height;
  return Path()
    ..moveTo(x + w * .5, y)
    ..cubicTo(
        x + w * .68, y + h * .10, x + w * .86, y + h * .13, x + w, y + h * .15)
    ..lineTo(x + w, y + h * .48)
    ..cubicTo(x + w, y + h * .73, x + w * .79, y + h * .89, x + w * .5, y + h)
    ..cubicTo(x + w * .21, y + h * .89, x, y + h * .73, x, y + h * .48)
    ..lineTo(x, y + h * .15)
    ..cubicTo(x + w * .14, y + h * .13, x + w * .32, y + h * .10, x + w * .5, y)
    ..close();
}
