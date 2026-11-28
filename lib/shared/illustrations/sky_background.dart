import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/core.dart';
import 'shapes.dart';

/// The calm sky behind every screen: a lavender-to-ivory gradient with slowly
/// twinkling stars and drifting clouds. Painted once, at the app root.
class DreamyBackground extends StatefulWidget {
  const DreamyBackground({super.key});

  @override
  State<DreamyBackground> createState() => _DreamyBackgroundState();
}

class _DreamyBackgroundState extends State<DreamyBackground>
    with SingleTickerProviderStateMixin {
  // Endless clock for all ambient motion.
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(hours: 1),
  );
  late final List<_Speck> _specks = _makeSpecks();
  late final List<_BgCloud> _clouds = [
    _BgCloud(width: 150, y: 0.10, speed: 4.0, offset: 0.10, opacity: 0.55),
    _BgCloud(width: 110, y: 0.34, speed: 3.0, offset: 0.70, opacity: 0.40),
    _BgCloud(width: 170, y: 0.58, speed: 3.6, offset: 0.35, opacity: 0.35),
    _BgCloud(width: 130, y: 0.82, speed: 4.4, offset: 0.90, opacity: 0.40),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _clock.stop();
    } else if (!_clock.isAnimating) {
      _clock.forward();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [p.skyTop, p.skyBottom],
            stops: const [0.0, 0.8],
          ),
        ),
        child: CustomPaint(
          painter: _SkyPainter(
            clock: _clock,
            palette: p,
            specks: _specks,
            clouds: _clouds,
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

enum _SpeckKind { sparkle, dot, crescent }

class _Speck {
  const _Speck(
    this.kind,
    this.x,
    this.y,
    this.size,
    this.phase,
    this.speed,
    this.second,
  );
  final _SpeckKind kind;
  final double x, y, size, phase, speed;
  final bool second;
}

List<_Speck> _makeSpecks() {
  final rnd = math.Random(23);
  final out = <_Speck>[];
  for (var i = 0; i < 22; i++) {
    final roll = rnd.nextDouble();
    final kind = i == 0
        ? _SpeckKind.crescent
        : roll < 0.5
        ? _SpeckKind.sparkle
        : _SpeckKind.dot;
    final size = kind == _SpeckKind.sparkle
        ? 4.0 + rnd.nextDouble() * 4.5
        : kind == _SpeckKind.crescent
        ? 7.0
        : 1.0 + rnd.nextDouble() * 1.3;
    out.add(
      _Speck(
        kind,
        rnd.nextDouble(),
        rnd.nextDouble() * 0.62,
        size,
        rnd.nextDouble() * math.pi * 2,
        0.5 + rnd.nextDouble() * 0.9,
        rnd.nextBool(),
      ),
    );
  }
  return out;
}

class _BgCloud {
  _BgCloud({
    required this.width,
    required this.y,
    required this.speed,
    required this.offset,
    required this.opacity,
  }) : path = cloudPath(width);

  final double width, y, speed, offset, opacity;
  final Path path;
}

class _SkyPainter extends CustomPainter {
  _SkyPainter({
    required this.clock,
    required this.palette,
    required this.specks,
    required this.clouds,
  }) : super(repaint: clock);

  final Animation<double> clock;
  final SolacePalette palette;
  final List<_Speck> specks;
  final List<_BgCloud> clouds;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value * 3600;

    for (final c in clouds) {
      final travel = size.width + c.width;
      final x = ((c.offset * travel + t * c.speed) % travel) - c.width;
      final y = size.height * c.y + math.sin(t * 0.3 + c.offset * 7) * 4;
      canvas.save();
      canvas.translate(x, y);
      canvas.drawPath(
        c.path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              tint(palette.cloudTop, palette.cloudTop.opacity * c.opacity),
              tint(
                palette.cloudBottom,
                palette.cloudBottom.opacity * c.opacity,
              ),
            ],
          ).createShader(Rect.fromLTWH(0, 0, c.width, c.width * 0.46)),
      );
      canvas.restore();
    }

    for (final s in specks) {
      final tw = 0.5 + 0.5 * math.sin(t * s.speed + s.phase);
      final alpha = 0.30 + 0.70 * tw;
      final color = s.second
          ? (palette.isDark ? palette.accent : palette.gold)
          : palette.moonGlow;
      final pos = Offset(
        s.x * size.width + math.cos(t * 0.2 + s.phase) * 3,
        s.y * size.height + math.sin(t * 0.3 + s.phase) * 4,
      );
      if (s.kind == _SpeckKind.sparkle) {
        final r = s.size * (0.85 + 0.25 * tw);
        canvas.drawCircle(
          pos,
          r * 1.7,
          Paint()..color = tint(color, alpha * 0.16),
        );
        canvas.drawPath(
          sparklePath(pos, r),
          Paint()..color = tint(color, alpha),
        );
      } else if (s.kind == _SpeckKind.dot) {
        canvas.drawCircle(
          pos,
          s.size,
          Paint()..color = tint(color, alpha * 0.8),
        );
      } else {
        canvas.drawPath(
          crescentPath(pos, s.size),
          Paint()..color = tint(palette.moonGlow, 0.5 + 0.4 * tw),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.palette != palette;
}
