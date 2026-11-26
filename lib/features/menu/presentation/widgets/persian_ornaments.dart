import 'dart:math' as math;

import 'package:flutter/material.dart';

class ShamsehEmblem extends StatelessWidget {
  const ShamsehEmblem({
    super.key,
    this.size = 24,
    this.color = const Color(0xFFD97706),
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ShamsehPainter(color: color),
      ),
    );
  }
}

class _ShamsehPainter extends CustomPainter {
  _ShamsehPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = size.shortestSide * 0.46;
    final innerR = size.shortestSide * 0.25;
    const points = 8;

    final path = Path();
    for (var i = 0; i < points * 2; i++) {
      final r = i.isEven ? outerR : innerR;
      final angle = (i * math.pi / points) - math.pi / 2;
      final pt = Offset(
        center.dx + math.cos(angle) * r,
        center.dy + math.sin(angle) * r,
      );
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();

    final fillPaint = Paint()
      ..color = color.withValues(alpha: 0.22)
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.shortestSide * 0.055
      ..strokeJoin = StrokeJoin.round;
    final corePaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    canvas.drawPath(path, fillPaint);
    canvas.drawPath(path, strokePaint);
    canvas.drawCircle(center, size.shortestSide * 0.13, corePaint);
  }

  @override
  bool shouldRepaint(covariant _ShamsehPainter oldDelegate) =>
      oldDelegate.color != color;
}

class PersianCornerFiligree extends StatelessWidget {
  const PersianCornerFiligree({
    super.key,
    this.size = 32,
    this.color = const Color(0xFFD97706),
    this.mirrorX = false,
    this.rotate180 = false,
  });

  final double size;
  final Color color;
  final bool mirrorX;
  final bool rotate180;

  @override
  Widget build(BuildContext context) {
    Widget painted = SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _CornerFiligreePainter(color: color),
      ),
    );
    if (mirrorX) {
      painted = Transform.flip(flipX: true, child: painted);
    }
    if (rotate180) {
      painted = Transform.rotate(angle: math.pi, child: painted);
    }
    return IgnorePointer(child: painted);
  }
}

class _CornerFiligreePainter extends CustomPainter {
  _CornerFiligreePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 48;
    final sy = size.height / 48;

    final outerPath = Path()
      ..moveTo(4 * sx, 44 * sy)
      ..lineTo(4 * sx, 16 * sy)
      ..quadraticBezierTo(4 * sx, 4 * sy, 16 * sx, 4 * sy)
      ..lineTo(44 * sx, 4 * sy);

    final innerPath = Path()
      ..moveTo(10 * sx, 38 * sy)
      ..lineTo(10 * sx, 19 * sy)
      ..quadraticBezierTo(10 * sx, 10 * sy, 19 * sx, 10 * sy)
      ..lineTo(38 * sx, 10 * sy);

    final leafPath = Path()
      ..moveTo(16 * sx, 16 * sy)
      ..quadraticBezierTo(20 * sx, 12.5 * sy, 26 * sx, 14.5 * sy)
      ..quadraticBezierTo(23 * sx, 18.5 * sy, 16 * sx, 16 * sy)
      ..close();

    canvas.drawPath(
      outerPath,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 * sx
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      innerPath,
      Paint()
        ..color = color.withValues(alpha: 0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0 * sx
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      leafPath,
      Paint()
        ..color = color.withValues(alpha: 0.45)
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      Offset(11 * sx, 11 * sy),
      2.2 * sx,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _CornerFiligreePainter oldDelegate) =>
      oldDelegate.color != color;
}
