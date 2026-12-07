import 'package:flutter/material.dart';

import '../../core/core.dart';
import '../../data/data.dart';

Color moodColor(Mood mood) {
  switch (mood) {
    case Mood.joyful:
      return SolaceColors.moodJoyful;
    case Mood.calm:
      return SolaceColors.moodCalm;
    case Mood.okay:
      return SolaceColors.moodOkay;
    case Mood.low:
      return SolaceColors.moodLow;
    case Mood.stressed:
      return SolaceColors.moodStressed;
  }
}

/// Expressive hand-drawn mood face. Each mood has its own expression as
/// well as its colour, so it never relies on colour alone.
///
/// Silent for screen readers unless [semanticLabel] is given (or
/// [announce] is true, which reads the mood's description). Leave it
/// silent when a text label for the mood is shown beside it.
class MoodFace extends StatelessWidget {
  const MoodFace({
    super.key,
    required this.mood,
    this.size = 48,
    this.semanticLabel,
    this.announce = false,
  });

  final Mood mood;
  final double size;
  final String? semanticLabel;
  final bool announce;

  @override
  Widget build(BuildContext context) {
    final face = SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: MoodFacePainter(mood)),
    );
    final label =
        semanticLabel ?? (announce ? 'Mood: ${mood.description}' : null);
    if (label == null) return ExcludeSemantics(child: face);
    return Semantics(label: label, image: true, child: face);
  }
}

class MoodFacePainter extends CustomPainter {
  MoodFacePainter(this.mood);
  final Mood mood;

  static const _ink = Color(0xFF4B3F52);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = Offset(size.width / 2, size.height / 2);
    final r = s / 2 * 0.94;
    final base = moodColor(mood);

    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.45),
          radius: 1.0,
          colors: [Color.lerp(base, Colors.white, 0.5)!, base],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.02
        ..color = Colors.white.withValues(alpha: 0.55),
    );

    final ink = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.085
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = _ink;

    final ex = r * 0.34;
    final ey = c.dy - r * 0.12;
    final eyes = [Offset(c.dx - ex, ey), Offset(c.dx + ex, ey)];

    for (final e in eyes) {
      if (mood == Mood.joyful) {
        canvas.drawPath(
          Path()
            ..moveTo(e.dx - r * 0.12, e.dy + r * 0.05)
            ..quadraticBezierTo(
              e.dx,
              e.dy - r * 0.15,
              e.dx + r * 0.12,
              e.dy + r * 0.05,
            ),
          ink,
        );
      } else if (mood == Mood.calm) {
        canvas.drawPath(
          Path()
            ..moveTo(e.dx - r * 0.12, e.dy)
            ..quadraticBezierTo(e.dx, e.dy + r * 0.13, e.dx + r * 0.12, e.dy),
          ink,
        );
      } else {
        canvas.drawCircle(e, r * 0.075, fill);
      }
    }

    if (mood == Mood.stressed) {
      final l = eyes[0];
      final rt = eyes[1];
      canvas.drawLine(
        Offset(l.dx - r * 0.12, l.dy - r * 0.17),
        Offset(l.dx + r * 0.12, l.dy - r * 0.25),
        ink,
      );
      canvas.drawLine(
        Offset(rt.dx - r * 0.12, rt.dy - r * 0.25),
        Offset(rt.dx + r * 0.12, rt.dy - r * 0.17),
        ink,
      );
    }
    if (mood == Mood.joyful) {
      final blush = Paint()..color = SolaceColors.plum.withValues(alpha: 0.2);
      canvas.drawCircle(
        Offset(c.dx - r * 0.56, c.dy + r * 0.18),
        r * 0.11,
        blush,
      );
      canvas.drawCircle(
        Offset(c.dx + r * 0.56, c.dy + r * 0.18),
        r * 0.11,
        blush,
      );
    }

    final my = c.dy + r * 0.3;
    final w = r * 0.32;
    final mouth = Path()..moveTo(c.dx - w, my);
    if (mood == Mood.stressed) {
      mouth.cubicTo(
        c.dx - w * 0.5,
        my - r * 0.16,
        c.dx + w * 0.1,
        my + r * 0.16,
        c.dx + w,
        my - r * 0.02,
      );
    } else {
      final k = mood == Mood.joyful
          ? r * 0.55
          : mood == Mood.calm
          ? r * 0.3
          : mood == Mood.okay
          ? 0.0
          : -r * 0.28;
      mouth.quadraticBezierTo(c.dx, my + k, c.dx + w, my);
    }
    canvas.drawPath(mouth, ink);
  }

  @override
  bool shouldRepaint(MoodFacePainter old) => old.mood != mood;
}
