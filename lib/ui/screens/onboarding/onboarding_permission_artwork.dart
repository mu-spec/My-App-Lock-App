import 'package:flutter/material.dart';

import 'classic_slate.dart';

/// Decorative first-run line art. The status and the accessible name always
/// come from the calling permission widget, not from this illustration.
enum PermissionArtKind { accessibility, overlay, usage, notifications, apps }

PermissionArtKind permissionArtForIcon(IconData icon) {
  if (icon == Icons.accessibility_new_rounded) {
    return PermissionArtKind.accessibility;
  }
  if (icon == Icons.layers_rounded) return PermissionArtKind.overlay;
  if (icon == Icons.insights_rounded) return PermissionArtKind.usage;
  if (icon == Icons.notifications_outlined) {
    return PermissionArtKind.notifications;
  }
  return PermissionArtKind.apps;
}

/// Choice-row tile echoes the lock-choice icon family without announcing state.
class PermissionChoiceArtwork extends StatelessWidget {
  const PermissionChoiceArtwork(
      {super.key, required this.kind, this.emphasized = false, this.size = 54});
  final PermissionArtKind kind;
  final bool emphasized;
  final double size;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: emphasized ? ClassicSlate.primary : ClassicSlate.surface,
            borderRadius: BorderRadius.circular(16),
            border:
                Border.all(color: ClassicSlate.accent.withValues(alpha: .35)),
          ),
          padding: EdgeInsets.all(size * .20),
          child: CustomPaint(
              painter: _GlyphPainter(
                  kind, emphasized ? ClassicSlate.card : ClassicSlate.primary)),
        ),
      );
}

/// A purpose-drawn device illustration in the same visual family as the
/// approved pattern artwork. It does not represent a confirmed permission.
class PermissionSetupArtwork extends StatelessWidget {
  const PermissionSetupArtwork(
      {super.key, required this.kind, this.width = 178, this.height = 130});
  final PermissionArtKind kind;
  final double width;
  final double height;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
            width: width,
            height: height,
            child: CustomPaint(painter: _PermissionArtworkPainter(kind))),
      );
}

class _PermissionArtworkPainter extends CustomPainter {
  const _PermissionArtworkPainter(this.kind);
  final PermissionArtKind kind;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 178, size.height / 130);
    final glow = const Rect.fromLTWH(15, 0, 148, 130);
    canvas.drawOval(glow.deflate(4),
        Paint()..color = ClassicSlate.accent.withValues(alpha: .10));
    canvas.save();
    canvas.translate(84, 64);
    canvas.rotate(-.10);
    final frame = RRect.fromRectAndRadius(
        const Rect.fromLTWH(-46, -52, 92, 104), const Radius.circular(17));
    canvas.drawShadow(Path()..addRRect(frame),
        ClassicSlate.primary.withValues(alpha: .22), 7, false);
    canvas.drawRRect(frame, Paint()..color = ClassicSlate.primary);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(-41, -47, 82, 94), const Radius.circular(13)),
        Paint()..color = ClassicSlate.surface);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(-12, -41, 24, 3), const Radius.circular(3)),
        Paint()..color = ClassicSlate.accent);
    canvas.save();
    canvas.translate(-26, -26);
    canvas.scale(.52);
    _paintGlyph(canvas, kind, ClassicSlate.primary);
    canvas.restore();
    canvas.restore();
    final badge = RRect.fromRectAndRadius(
        const Rect.fromLTWH(119, 79, 39, 39), const Radius.circular(12));
    canvas.drawShadow(Path()..addRRect(badge),
        ClassicSlate.primary.withValues(alpha: .2), 4, false);
    canvas.drawRRect(badge, Paint()..color = ClassicSlate.primary);
    final line = Paint()
      ..color = ClassicSlate.card
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
        Path()
          ..moveTo(138.5, 87)
          ..lineTo(149, 91)
          ..lineTo(149, 99)
          ..quadraticBezierTo(149, 107, 138.5, 111)
          ..quadraticBezierTo(128, 107, 128, 99)
          ..lineTo(128, 91)
          ..close(),
        line);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PermissionArtworkPainter oldDelegate) =>
      kind != oldDelegate.kind;
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.kind, this.color);
  final PermissionArtKind kind;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    _paintGlyph(canvas, kind, color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GlyphPainter oldDelegate) =>
      kind != oldDelegate.kind || color != oldDelegate.color;
}

void _paintGlyph(Canvas c, PermissionArtKind kind, Color color) {
  final line = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 6
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  switch (kind) {
    case PermissionArtKind.accessibility:
      c.drawCircle(const Offset(50, 20), 8, line);
      c.drawPath(
          Path()
            ..moveTo(22, 38)
            ..quadraticBezierTo(50, 47, 78, 38)
            ..moveTo(50, 43)
            ..lineTo(50, 68)
            ..moveTo(50, 67)
            ..lineTo(34, 86)
            ..moveTo(50, 67)
            ..lineTo(66, 86),
          line);
    case PermissionArtKind.overlay:
      c.drawPath(
          Path()
            ..moveTo(50, 20)
            ..lineTo(80, 38)
            ..lineTo(50, 56)
            ..lineTo(20, 38)
            ..close(),
          line);
      c.drawPath(
          Path()
            ..moveTo(21, 54)
            ..lineTo(50, 72)
            ..lineTo(79, 54),
          line);
      c.drawPath(
          Path()
            ..moveTo(21, 68)
            ..lineTo(50, 86)
            ..lineTo(79, 68),
          line);
    case PermissionArtKind.usage:
      c.drawCircle(const Offset(50, 50), 30, line);
      c.drawPath(
          Path()
            ..moveTo(50, 30)
            ..lineTo(50, 51)
            ..lineTo(64, 60),
          line);
    case PermissionArtKind.notifications:
      c.drawPath(
          Path()
            ..moveTo(28, 69)
            ..lineTo(33, 61)
            ..lineTo(33, 44)
            ..quadraticBezierTo(33, 26, 50, 26)
            ..quadraticBezierTo(67, 26, 67, 44)
            ..lineTo(67, 61)
            ..lineTo(72, 69)
            ..close(),
          line);
      c.drawArc(const Rect.fromLTWH(42, 68, 16, 14), 0, 3.14, false, line);
    case PermissionArtKind.apps:
      for (final y in <double>[24, 50, 76]) {
        for (final x in <double>[24, 50, 76]) {
          c.drawRRect(
              RRect.fromRectAndRadius(
                  Rect.fromCenter(center: Offset(x, y), width: 15, height: 15),
                  const Radius.circular(4)),
              line);
        }
      }
  }
}
