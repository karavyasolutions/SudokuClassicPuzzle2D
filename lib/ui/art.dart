import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// Original vector art drawn in code (no image assets): crown, cube mascot,
/// yellow wave, trophy and ribbon banner.

class Crown extends StatelessWidget {
  const Crown({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size * 0.72,
    child: CustomPaint(painter: _CrownPainter()),
  );
}

class _CrownPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final body = Path()
      ..moveTo(w * 0.08, h * 0.30)
      ..lineTo(w * 0.30, h * 0.55)
      ..lineTo(w * 0.50, h * 0.12)
      ..lineTo(w * 0.70, h * 0.55)
      ..lineTo(w * 0.92, h * 0.30)
      ..lineTo(w * 0.84, h * 0.80)
      ..lineTo(w * 0.16, h * 0.80)
      ..close();
    canvas.drawPath(body.shift(Offset(0, h * 0.06)), Paint()..color = const Color(0xFFC98A0C));
    canvas.drawPath(body, Paint()..color = Brand.gold);
    final band = RRect.fromRectAndRadius(
      Rect.fromLTRB(w * 0.14, h * 0.74, w * 0.86, h * 0.94),
      Radius.circular(h * 0.06),
    );
    canvas.drawRRect(band, Paint()..color = const Color(0xFFF2A91B));
    for (final p in [Offset(w * 0.08, h * 0.28), Offset(w * 0.5, h * 0.10), Offset(w * 0.92, h * 0.28)]) {
      canvas.drawCircle(p, w * 0.07, Paint()..color = Brand.gold);
      canvas.drawCircle(
        p,
        w * 0.07,
        Paint()
          ..color = const Color(0xFFC98A0C)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.02,
      );
    }
    canvas.drawCircle(Offset(w * 0.5, h * 0.62), w * 0.06, Paint()..color = Brand.coral);
    canvas.drawCircle(Offset(w * 0.29, h * 0.68), w * 0.04, Paint()..color = const Color(0xFF39C3F0));
    canvas.drawCircle(Offset(w * 0.71, h * 0.68), w * 0.04, Paint()..color = const Color(0xFF39C3F0));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The friendly cube mascot holding a pencil, standing on a yellow hill.
class MascotScene extends StatelessWidget {
  const MascotScene({super.key, this.bob = 0});

  /// 0..1 idle animation phase.
  final double bob;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _MascotPainter(bob), size: Size.infinite);
}

class _MascotPainter extends CustomPainter {
  _MascotPainter(this.bob);

  final double bob;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    // Yellow wave (two layers).
    final back = Path()
      ..moveTo(0, h * 0.62)
      ..cubicTo(w * 0.25, h * 0.48, w * 0.55, h * 0.72, w, h * 0.52)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(back, Paint()..color = const Color(0xFFFFE58A));
    final front = Path()
      ..moveTo(0, h * 0.78)
      ..cubicTo(w * 0.3, h * 0.64, w * 0.62, h * 0.88, w, h * 0.70)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(front, Paint()..color = Brand.sunny);

    // Cube character.
    final c = math.min(h * 0.5, w * 0.27); // cube size
    final cx = w * 0.5;
    final dy = math.sin(bob * 2 * math.pi) * c * 0.03;
    final top = h * 0.70 - c + dy;
    final left = cx - c / 2;
    final depth = c * 0.18;

    // Shadow on the hill.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx + depth / 2, h * 0.74), width: c * 1.2, height: c * 0.16),
      Paint()..color = const Color(0x33A26B00),
    );
    // Legs.
    final leg = Paint()..color = const Color(0xFF1E3E9E);
    for (final lx in [cx - c * 0.2, cx + c * 0.2]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(lx, top + c + c * 0.04), width: c * 0.14, height: c * 0.18),
          Radius.circular(c * 0.06),
        ),
        leg,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(lx + c * 0.03, top + c + c * 0.13), width: c * 0.24, height: c * 0.09),
          Radius.circular(c * 0.05),
        ),
        Paint()..color = Brand.coral,
      );
    }
    // Side and top faces (oblique 3D).
    final side = Path()
      ..moveTo(left + c, top)
      ..lineTo(left + c + depth, top - depth)
      ..lineTo(left + c + depth, top + c - depth)
      ..lineTo(left + c, top + c)
      ..close();
    canvas.drawPath(side, Paint()..color = const Color(0xFF2A5FD8));
    final topFace = Path()
      ..moveTo(left, top)
      ..lineTo(left + depth, top - depth)
      ..lineTo(left + c + depth, top - depth)
      ..lineTo(left + c, top)
      ..close();
    canvas.drawPath(topFace, Paint()..color = const Color(0xFF8DBBFF));
    // Front face.
    final front2 = RRect.fromRectAndRadius(Rect.fromLTWH(left, top, c, c), Radius.circular(c * 0.08));
    canvas.drawRRect(front2, Paint()..color = const Color(0xFF4F8CFF));
    // Faint 3x3 grid on the face.
    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.18)
      ..strokeWidth = c * 0.02;
    for (var k = 1; k < 3; k++) {
      canvas.drawLine(Offset(left + c * k / 3, top + c * 0.04), Offset(left + c * k / 3, top + c * 0.96), grid);
      canvas.drawLine(Offset(left + c * 0.04, top + c * k / 3), Offset(left + c * 0.96, top + c * k / 3), grid);
    }
    // Eyes.
    for (final ex in [cx - c * 0.18, cx + c * 0.18]) {
      final eye = Offset(ex, top + c * 0.40);
      canvas.drawOval(Rect.fromCenter(center: eye, width: c * 0.22, height: c * 0.27), Paint()..color = Colors.white);
      canvas.drawCircle(eye + Offset(c * 0.02, c * 0.03), c * 0.07, Paint()..color = Brand.ink);
      canvas.drawCircle(eye + Offset(c * 0.045, 0), c * 0.025, Paint()..color = Colors.white);
    }
    // Cheeks.
    for (final ex in [cx - c * 0.32, cx + c * 0.32]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(ex, top + c * 0.62), width: c * 0.13, height: c * 0.08),
        Paint()..color = const Color(0x99FF8FA3),
      );
    }
    // Smile.
    final smile = Path()
      ..moveTo(cx - c * 0.14, top + c * 0.62)
      ..quadraticBezierTo(cx, top + c * 0.80, cx + c * 0.14, top + c * 0.62)
      ..close();
    canvas.drawPath(smile, Paint()..color = const Color(0xFF7A1F2E));
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, top + c * 0.71), width: c * 0.12, height: c * 0.05),
      Paint()..color = const Color(0xFFFF8FA3),
    );
    // Arms.
    final arm = Paint()
      ..color = const Color(0xFF1E3E9E)
      ..strokeWidth = c * 0.08
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(
      Path()
        ..moveTo(left + c * 0.02, top + c * 0.62)
        ..quadraticBezierTo(left - c * 0.22, top + c * 0.70, left - c * 0.18, top + c * 0.92),
      arm,
    );
    final hand = Offset(left + c + depth * 0.6 + c * 0.16, top + c * 0.30);
    canvas.drawPath(
      Path()
        ..moveTo(left + c + depth * 0.5, top + c * 0.62)
        ..quadraticBezierTo(hand.dx + c * 0.04, top + c * 0.62, hand.dx, hand.dy + c * 0.06),
      arm,
    );
    canvas.drawCircle(Offset(left - c * 0.18, top + c * 0.94), c * 0.07, Paint()..color = Colors.white);
    // Pencil (tilted) in the right hand.
    canvas.save();
    canvas.translate(hand.dx, hand.dy);
    canvas.rotate(0.45);
    final pw = c * 0.12, pl = c * 0.72;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(-pw / 2, -pl * 0.55, pw, pl * 0.18), Radius.circular(pw * 0.3)),
      Paint()..color = const Color(0xFFFF8FA3),
    );
    canvas.drawRect(Rect.fromLTWH(-pw / 2, -pl * 0.40, pw, pl * 0.07), Paint()..color = const Color(0xFFB8C2D9));
    canvas.drawRect(Rect.fromLTWH(-pw / 2, -pl * 0.33, pw, pl * 0.62), Paint()..color = Brand.gold);
    canvas.drawRect(Rect.fromLTWH(-pw / 6, -pl * 0.33, pw / 3, pl * 0.62), Paint()..color = const Color(0xFFFFB020));
    final tip = Path()
      ..moveTo(-pw / 2, pl * 0.29)
      ..lineTo(pw / 2, pl * 0.29)
      ..lineTo(0, pl * 0.45)
      ..close();
    canvas.drawPath(tip, Paint()..color = const Color(0xFFF3D3A2));
    canvas.drawPath(
      Path()
        ..moveTo(-pw / 6, pl * 0.40)
        ..lineTo(pw / 6, pl * 0.40)
        ..lineTo(0, pl * 0.45)
        ..close(),
      Paint()..color = Brand.ink,
    );
    canvas.restore();
    canvas.drawCircle(hand, c * 0.075, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _MascotPainter old) => old.bob != bob;
}

/// Gold trophy with a star.
class Trophy extends StatelessWidget {
  const Trophy({super.key, this.size = 150});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(painter: _TrophyPainter()),
  );
}

class _TrophyPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    const dark = Color(0xFFD98A00);
    // Glow.
    canvas.drawCircle(
      Offset(w / 2, h * 0.42),
      w * 0.48,
      Paint()
        ..shader = RadialGradient(colors: [Colors.white.withValues(alpha: 0.45), Colors.white.withValues(alpha: 0)])
            .createShader(Rect.fromCircle(center: Offset(w / 2, h * 0.42), radius: w * 0.48)),
    );
    // Handles.
    final handle = Paint()
      ..color = dark
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.06;
    canvas.drawArc(
      Rect.fromCircle(center: Offset(w * 0.27, h * 0.33), radius: w * 0.14),
      math.pi * 0.5,
      math.pi,
      false,
      handle,
    );
    canvas.drawArc(
      Rect.fromCircle(center: Offset(w * 0.73, h * 0.33), radius: w * 0.14),
      -math.pi * 0.5,
      math.pi,
      false,
      handle,
    );
    // Cup.
    final cup = Path()
      ..moveTo(w * 0.24, h * 0.14)
      ..lineTo(w * 0.76, h * 0.14)
      ..cubicTo(w * 0.76, h * 0.48, w * 0.64, h * 0.60, w * 0.5, h * 0.62)
      ..cubicTo(w * 0.36, h * 0.60, w * 0.24, h * 0.48, w * 0.24, h * 0.14)
      ..close();
    canvas.drawPath(
      cup,
      Paint()
        ..shader = const LinearGradient(colors: [Color(0xFFFFE27A), Brand.gold, Color(0xFFF2A91B)])
            .createShader(Rect.fromLTWH(w * 0.24, 0, w * 0.52, h)),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.22, h * 0.11, w * 0.56, h * 0.06), Radius.circular(w * 0.03)),
      Paint()..color = dark,
    );
    // Stem and base.
    canvas.drawRect(Rect.fromLTWH(w * 0.45, h * 0.60, w * 0.10, h * 0.12), Paint()..color = dark);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.32, h * 0.71, w * 0.36, h * 0.08), Radius.circular(w * 0.03)),
      Paint()..color = Brand.gold,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.26, h * 0.78, w * 0.48, h * 0.12), Radius.circular(w * 0.04)),
      Paint()..color = const Color(0xFF7A4A12),
    );
    // Star.
    final star = Path();
    for (var k = 0; k < 10; k++) {
      final r = k.isEven ? w * 0.13 : w * 0.055;
      final a = -math.pi / 2 + k * math.pi / 5;
      final p = Offset(w * 0.5 + r * math.cos(a), h * 0.34 + r * math.sin(a));
      k == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    star.close();
    canvas.drawPath(star, Paint()..color = Colors.white);
    // Shine.
    canvas.drawLine(
      Offset(w * 0.32, h * 0.2),
      Offset(w * 0.34, h * 0.4),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..strokeWidth = w * 0.03
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Ribbon banner with folded tails.
class RibbonBanner extends StatelessWidget {
  const RibbonBanner({super.key, required this.text, this.color = Brand.green});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _RibbonPainter(color),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(44, 10, 44, 16),
        child: FittedBox(
          child: Text(
            text,
            style: nunito(28, weight: 1000, color: Colors.white).copyWith(
              shadows: [Shadow(color: Brand.darker(color, 0.25), offset: const Offset(0, 2))],
            ),
          ),
        ),
      ),
    );
  }
}

class _RibbonPainter extends CustomPainter {
  _RibbonPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final dark = Brand.darker(color, 0.18);
    final tail = h * 0.55;
    for (final flip in [false, true]) {
      canvas.save();
      if (flip) {
        canvas.translate(w, 0);
        canvas.scale(-1, 1);
      }
      final p = Path()
        ..moveTo(w * 0.08, h * 0.30)
        ..lineTo(-2, h * 0.30)
        ..lineTo(tail * 0.45, h * 0.30 + tail * 0.75)
        ..lineTo(-2, h * 0.30 + tail * 1.4)
        ..lineTo(w * 0.10, h * 0.30 + tail * 1.4)
        ..close();
      canvas.drawPath(p, Paint()..color = dark);
      canvas.restore();
    }
    final body = RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.06, 0, w * 0.88, h * 0.86), Radius.circular(h * 0.16));
    canvas.drawRRect(body.shift(Offset(0, h * 0.08)), Paint()..color = dark);
    canvas.drawRRect(body, Paint()..color = color);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.09, h * 0.08, w * 0.82, h * 0.18), Radius.circular(h * 0.1)),
      Paint()..color = Colors.white.withValues(alpha: 0.18),
    );
  }

  @override
  bool shouldRepaint(covariant _RibbonPainter old) => old.color != color;
}
