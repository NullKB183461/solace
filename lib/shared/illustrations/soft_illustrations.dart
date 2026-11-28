import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import '../components/mood_face.dart';
import 'shapes.dart';

enum IllustrationKind { notebook, moods, chat, moonCloud, search, flower, rain }

/// Small dreamy scenes drawn in code, so there are no image assets to ship.
class SoftIllustration extends StatelessWidget {
  const SoftIllustration({
    super.key,
    required this.kind,
    this.size = 180,
    this.floating = true,
  });

  final IllustrationKind kind;
  final double size;
  final bool floating;

  @override
  Widget build(BuildContext context) {
    Widget art = SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _IllustrationPainter(kind)),
    );
    if (floating) {
      art = art
          .animate(onPlay: (c) => c.repeat(reverse: true))
          .moveY(begin: -5, end: 5, duration: 3600.ms, curve: Curves.easeInOut);
    }
    return art;
  }
}

class _IllustrationPainter extends CustomPainter {
  _IllustrationPainter(this.kind);
  final IllustrationKind kind;

  static const _cloudTop = Color(0xFFFFFDF8);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    switch (kind) {
      case IllustrationKind.notebook:
        _notebook(canvas, s);
        _sparkles(canvas, s, const [
          Offset(0.18, 0.2),
          Offset(0.86, 0.3),
          Offset(0.8, 0.85),
        ]);
        break;
      case IllustrationKind.moods:
        _moods(canvas, s);
        _sparkles(canvas, s, const [Offset(0.12, 0.2), Offset(0.9, 0.16)]);
        break;
      case IllustrationKind.chat:
        _chat(canvas, s);
        _sparkles(canvas, s, const [Offset(0.84, 0.18), Offset(0.14, 0.82)]);
        break;
      case IllustrationKind.moonCloud:
        _moonCloud(canvas, s);
        _sparkles(canvas, s, const [
          Offset(0.78, 0.2),
          Offset(0.2, 0.78),
          Offset(0.9, 0.55),
        ]);
        break;
      case IllustrationKind.search:
        _search(canvas, s);
        _sparkles(canvas, s, const [Offset(0.8, 0.2), Offset(0.16, 0.74)]);
        break;
      case IllustrationKind.flower:
        _flower(canvas, s);
        _sparkles(canvas, s, const [Offset(0.18, 0.22), Offset(0.84, 0.3)]);
        break;
      case IllustrationKind.rain:
        _rain(canvas, s);
        _sparkles(canvas, s, const [Offset(0.84, 0.22)]);
        break;
    }
  }

  void _sparkles(Canvas canvas, double s, List<Offset> at) {
    var i = 0;
    for (final o in at) {
      final color = i.isEven ? SolaceColors.softGold : SolaceColors.lilac;
      final r = s * (i == 0 ? 0.05 : 0.035);
      final c = Offset(o.dx * s, o.dy * s);
      canvas.drawCircle(c, r * 1.8, Paint()..color = tint(color, 0.18));
      canvas.drawPath(sparklePath(c, r), Paint()..color = color);
      i++;
    }
  }

  void _cloud(Canvas canvas, Offset origin, double w) {
    final path = cloudPath(w);
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.drawPath(
      path.shift(Offset(0, w * 0.04)),
      Paint()
        ..color = tint(SolaceColors.plum, 0.16)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.05),
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_cloudTop, SolaceColors.lavender],
        ).createShader(Rect.fromLTWH(0, 0, w, w * 0.46)),
    );
    canvas.restore();
  }

  void _notebook(Canvas canvas, double s) {
    canvas.save();
    canvas.translate(s / 2, s / 2);
    canvas.rotate(-0.1);
    final cover = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: s * 0.56, height: s * 0.7),
      Radius.circular(s * 0.05),
    );
    canvas.drawRRect(
      cover.shift(Offset(0, s * 0.05)),
      Paint()
        ..color = tint(SolaceColors.plum, 0.25)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.04),
    );
    canvas.drawRRect(
      cover.shift(Offset(s * 0.03, s * 0.025)),
      Paint()..color = SolaceColors.cream,
    );
    canvas.drawRRect(
      cover,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [SolaceColors.lilac, SolaceColors.plum],
        ).createShader(cover.outerRect),
    );
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(cover.left, cover.top, s * 0.05, cover.height),
        topLeft: Radius.circular(s * 0.05),
        bottomLeft: Radius.circular(s * 0.05),
      ),
      Paint()..color = const Color(0x1F000000),
    );
    canvas.drawPath(
      crescentPath(Offset(s * 0.03, -s * 0.1), s * 0.13),
      Paint()..color = SolaceColors.moonGlow,
    );
    for (var i = 0; i < 3; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(s * 0.03, s * 0.1 + i * s * 0.055),
            width: s * (0.26 - i * 0.07),
            height: s * 0.014,
          ),
          Radius.circular(s),
        ),
        Paint()..color = tint(SolaceColors.moonGlow, 0.75),
      );
    }
    final rx = cover.right - s * 0.09;
    canvas.drawPath(
      Path()
        ..moveTo(rx, cover.bottom - 1)
        ..lineTo(rx, cover.bottom + s * 0.1)
        ..lineTo(rx + s * 0.025, cover.bottom + s * 0.072)
        ..lineTo(rx + s * 0.05, cover.bottom + s * 0.1)
        ..lineTo(rx + s * 0.05, cover.bottom - 1)
        ..close(),
      Paint()..color = SolaceColors.moss,
    );
    canvas.restore();
  }

  void _moods(Canvas canvas, double s) {
    _cloud(canvas, Offset(s * 0.1, s * 0.5), s * 0.8);
    const order = [Mood.stressed, Mood.low, Mood.okay, Mood.calm, Mood.joyful];
    const ys = [0.46, 0.34, 0.27, 0.34, 0.46];
    final d = s * 0.23;
    for (var i = 0; i < 5; i++) {
      final cx = s * (0.17 + i * 0.165);
      canvas.save();
      canvas.translate(cx - d / 2, s * ys[i] - d / 2);
      MoodFacePainter(order[i]).paint(canvas, Size(d, d));
      canvas.restore();
    }
  }

  void _chat(Canvas canvas, double s) {
    final c = Offset(s * 0.42, s * 0.4);
    final r = s * 0.26;
    final bubble = bubblePath(c, r);
    canvas.drawPath(
      bubble.shift(Offset(0, s * 0.04)),
      Paint()
        ..color = tint(SolaceColors.plum, 0.22)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.04),
    );
    canvas.drawPath(
      bubble,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [SolaceColors.sage, SolaceColors.moss],
        ).createShader(bubble.getBounds()),
    );
    canvas.drawPath(
      crescentPath(c + Offset(r * 0.08, -r * 0.02), r * 0.5),
      Paint()..color = SolaceColors.moonGlow,
    );

    final small = RRect.fromRectAndRadius(
      Rect.fromLTWH(s * 0.5, s * 0.6, s * 0.38, s * 0.2),
      Radius.circular(s * 0.08),
    );
    canvas.drawRRect(small, Paint()..color = SolaceColors.cream);
    canvas.drawRRect(
      small,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.008
        ..color = tint(SolaceColors.plum, 0.25),
    );
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(
        Offset(s * (0.6 + i * 0.075), s * 0.7),
        s * 0.02,
        Paint()..color = tint(SolaceColors.plum, 0.45 + i * 0.2),
      );
    }
  }

  void _moonCloud(Canvas canvas, double s) {
    final c = Offset(s * 0.42, s * 0.36);
    canvas.drawCircle(
      c,
      s * 0.34,
      Paint()
        ..shader = RadialGradient(
          colors: [
            tint(SolaceColors.moonGlow, 0.9),
            tint(SolaceColors.moonGlow, 0),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: s * 0.34)),
    );
    canvas.drawPath(
      crescentPath(c, s * 0.24),
      Paint()..color = SolaceColors.moonGlow,
    );
    canvas.drawPath(
      crescentPath(c, s * 0.24),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.01
        ..color = SolaceColors.softGold,
    );
    _cloud(canvas, Offset(s * 0.2, s * 0.5), s * 0.62);
  }

  void _search(Canvas canvas, double s) {
    _cloud(canvas, Offset(s * 0.1, s * 0.56), s * 0.7);
    final c = Offset(s * 0.44, s * 0.4);
    final r = s * 0.2;
    canvas.drawCircle(c, r, Paint()..color = tint(SolaceColors.moonGlow, 0.6));
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.05
      ..strokeCap = StrokeCap.round
      ..color = SolaceColors.plum;
    canvas.drawCircle(c, r, ring);
    final d = Offset(math.cos(0.8), math.sin(0.8));
    canvas.drawLine(c + d * r, c + d * (r + s * 0.17), ring);
  }

  void _flower(Canvas canvas, double s) {
    final base = Offset(s * 0.5, s * 0.92);
    final head = Offset(s * 0.5, s * 0.38);
    final stem = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.03
      ..strokeCap = StrokeCap.round
      ..color = SolaceColors.sage;
    canvas.drawPath(
      Path()
        ..moveTo(base.dx, base.dy)
        ..quadraticBezierTo(s * 0.44, s * 0.66, head.dx, head.dy),
      stem,
    );
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(s * 0.5 + side * s * 0.02, s * (side < 0 ? 0.72 : 0.62));
      canvas.rotate(side * 0.9);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(side * s * 0.1, 0),
          width: s * 0.22,
          height: s * 0.09,
        ),
        Paint()..color = SolaceColors.sage,
      );
      canvas.restore();
    }
    const petals = 6;
    for (var i = 0; i < petals; i++) {
      canvas.save();
      canvas.translate(head.dx, head.dy);
      canvas.rotate(i * 2 * math.pi / petals);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(0, -s * 0.12),
          width: s * 0.16,
          height: s * 0.24,
        ),
        Paint()..color = i.isEven ? SolaceColors.lilac : SolaceColors.lavender,
      );
      canvas.restore();
    }
    canvas.drawCircle(head, s * 0.07, Paint()..color = SolaceColors.softGold);
    canvas.drawCircle(
      head,
      s * 0.07,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.012
        ..color = SolaceColors.moonGlow,
    );
  }

  void _rain(Canvas canvas, double s) {
    _cloud(canvas, Offset(s * 0.16, s * 0.2), s * 0.68);
    final drop = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.025
      ..strokeCap = StrokeCap.round
      ..color = SolaceColors.lilac;
    for (var i = 0; i < 3; i++) {
      final x = s * (0.34 + i * 0.16);
      final y = s * (0.62 + (i == 1 ? 0.05 : 0));
      canvas.drawLine(Offset(x, y), Offset(x - s * 0.025, y + s * 0.09), drop);
    }
  }

  @override
  bool shouldRepaint(_IllustrationPainter old) => old.kind != kind;
}
