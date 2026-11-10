import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/core.dart';
import 'shapes.dart';

/// The Solace mark: an olive speech bubble holding a crescent moon.
class SolaceLogo extends StatelessWidget {
  const SolaceLogo({super.key, this.size = 96, this.floating = false});

  final double size;
  final bool floating;

  @override
  Widget build(BuildContext context) {
    Widget logo = SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _LogoMarkPainter()),
    );
    if (floating) {
      logo = logo
          .animate(onPlay: (c) => c.repeat(reverse: true))
          .moveY(begin: -4, end: 4, duration: 3200.ms, curve: Curves.easeInOut);
    }
    return logo;
  }
}

class _LogoMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final c = Offset(w / 2, w * 0.47);
    final r = w * 0.36;

    canvas.drawCircle(
      c,
      r * 1.8,
      Paint()
        ..shader = RadialGradient(
          colors: [
            tint(SolaceColors.moonGlow, 0.85),
            tint(SolaceColors.moonGlow, 0),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r * 1.8)),
    );

    final bubble = bubblePath(c, r);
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
  }

  @override
  bool shouldRepaint(_LogoMarkPainter old) => false;
}
