import 'package:flutter/material.dart';

import 'classic_slate.dart';
import 'group_one_artwork.dart';

/// Static, decorative example only; it never displays a user's pattern.
class PatternSetupArtwork extends StatelessWidget {
  const PatternSetupArtwork({super.key});

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
        child: SizedBox(
          width: 158,
          height: 104,
          child: CustomPaint(painter: _PatternArtworkPainter()),
        ),
      );
}

class _PatternArtworkPainter extends CustomPainter {
  const _PatternArtworkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const primary = ClassicSlate.primary;
    const accent = ClassicSlate.accent;
    final glow = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawOval(
      glow.deflate(4),
      Paint()
        ..shader = RadialGradient(colors: [
          accent.withValues(alpha: .2),
          accent.withValues(alpha: 0),
        ]).createShader(glow),
    );
    canvas.save();
    canvas.translate(72, 51);
    canvas.rotate(-.10);
    final frame = RRect.fromRectAndRadius(
        const Rect.fromLTWH(-43, -44, 86, 88), const Radius.circular(14));
    canvas.drawShadow(
        Path()..addRRect(frame), primary.withValues(alpha: .18), 5, false);
    canvas.drawRRect(frame, Paint()..color = primary);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(-39, -40, 78, 80), const Radius.circular(10)),
        Paint()..color = ClassicSlate.surface);
    final stroke = Paint()
      ..color = primary.withValues(alpha: .65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
        Path()
          ..moveTo(-22, -22)
          ..lineTo(0, -22)
          ..lineTo(22, 0)
          ..lineTo(0, 22),
        stroke);
    for (final y in <double>[-22, 0, 22]) {
      for (final x in <double>[-22, 0, 22]) {
        canvas.drawCircle(Offset(x, y), 3.6, Paint()..color = accent);
      }
    }
    canvas.restore();
    // Small lock badge is decorative and never represents enrollment state.
    final badge = RRect.fromRectAndRadius(
        const Rect.fromLTWH(98, 55, 38, 38), const Radius.circular(12));
    canvas.drawShadow(
        Path()..addRRect(badge), primary.withValues(alpha: .18), 4, false);
    canvas.drawRRect(badge, Paint()..color = primary);
    final white = Paint()
      ..color = ClassicSlate.card
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
        const Rect.fromLTWH(111, 61, 12, 13), 3.14, 3.14, false, white);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(108, 69, 18, 13), const Radius.circular(3)),
        white);
    canvas.drawCircle(
        const Offset(117, 75), 1.5, Paint()..color = ClassicSlate.card);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The visual never asserts availability; the caller supplies real state and
/// accompanying text. The icon itself is decorative.
class BiometricSetupArtwork extends StatelessWidget {
  const BiometricSetupArtwork({super.key, required this.unavailable});
  final bool unavailable;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
          width: 168,
          height: 168,
          child: Stack(alignment: Alignment.center, children: <Widget>[
            Positioned.fill(
                child: CustomPaint(
                    painter: _BiometricFramePainter(unavailable: unavailable))),
            GroupOneIcon(
                glyph: GroupOneGlyph.biometric,
                color: ClassicSlate.primary,
                size: 100),
            if (unavailable)
              const Positioned.fill(
                  child: CustomPaint(painter: _UnavailableSlashPainter())),
          ]),
        ),
      );
}

class _BiometricFramePainter extends CustomPainter {
  const _BiometricFramePainter({required this.unavailable});
  final bool unavailable;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawCircle(
        Offset(size.width / 2, size.height / 2),
        75,
        Paint()
          ..shader = RadialGradient(colors: [
            ClassicSlate.accent.withValues(alpha: .19),
            ClassicSlate.accent.withValues(alpha: 0)
          ]).createShader(rect));
    final paint = Paint()
      ..color = ClassicSlate.primary.withValues(alpha: unavailable ? .35 : .68)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    const a = 22.0, b = 38.0, c = 130.0, d = 146.0;
    for (final p in <Path>[
      Path()
        ..moveTo(a, b)
        ..lineTo(a, a + 6)
        ..quadraticBezierTo(a, a, a + 6, a)
        ..lineTo(b, a),
      Path()
        ..moveTo(c, a)
        ..lineTo(d - 6, a)
        ..quadraticBezierTo(d, a, d, a + 6)
        ..lineTo(d, b),
      Path()
        ..moveTo(a, c)
        ..lineTo(a, d - 6)
        ..quadraticBezierTo(a, d, a + 6, d)
        ..lineTo(b, d),
      Path()
        ..moveTo(c, d)
        ..lineTo(d - 6, d)
        ..quadraticBezierTo(d, d, d, d - 6)
        ..lineTo(d, c),
    ]) {
      canvas.drawPath(p, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _BiometricFramePainter oldDelegate) =>
      oldDelegate.unavailable != unavailable;
}

class _UnavailableSlashPainter extends CustomPainter {
  const _UnavailableSlashPainter();
  @override
  void paint(Canvas canvas, Size size) {
    const start = Offset(49, 120), end = Offset(119, 48);
    canvas.drawLine(
        start,
        end,
        Paint()
          ..color = ClassicSlate.background
          ..strokeWidth = 9
          ..strokeCap = StrokeCap.round);
    canvas.drawLine(
        start,
        end,
        Paint()
          ..color = ClassicSlate.primary
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
