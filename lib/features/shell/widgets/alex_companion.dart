import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/core.dart';
import '../../../shared/illustrations/shapes.dart';

/// Alex as a small floating companion: an olive orb with the Solace
/// crescent, a speech bubble with three "typing" dots, and a couple of
/// faint sparkles.
///
/// One slow looping controller drives everything (float, breathing, dots,
/// sparkles) so the motion reads as a single calm creature. Motion stops
/// when [animate] is false or the system asks for reduced motion, and the
/// ticker is muted automatically when the route is covered.
///
/// The widget is exactly [size] x [size] (the touch target); the bubble,
/// sparkles and ground shadow paint outside those bounds and never take
/// touches. Leave [AlexCompanion.overhangTop] / [AlexCompanion.overhangSide]
/// of room around it.
class AlexCompanion extends StatefulWidget {
  const AlexCompanion({
    super.key,
    this.size = 58,
    this.bubbleOnLeft = true,
    this.showBubble = true,
    this.animate = true,
  });

  final double size;

  /// Which side of the orb the speech bubble sits on. Put it on the side
  /// facing the middle of the screen so it never runs off the edge.
  final bool bubbleOnLeft;

  /// Set false where the bubble would cover something.
  final bool showBubble;

  /// Set false while the companion is hidden to stop the ticker.
  final bool animate;

  /// Space the bubble needs above the orb.
  static const overhangTop = 22.0;

  /// Space the bubble needs beside the orb (on the [bubbleOnLeft] side).
  static const overhangSide = 30.0;

  @override
  State<AlexCompanion> createState() => _AlexCompanionState();
}

class _AlexCompanionState extends State<AlexCompanion>
    with SingleTickerProviderStateMixin {
  /// One full breath; float, dots and sparkles all divide it evenly so the
  /// loop has no seam.
  static const _period = Duration(milliseconds: 5400);

  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: _period,
  );

  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    _sync();
  }

  @override
  void didUpdateWidget(AlexCompanion old) {
    super.didUpdateWidget(old);
    if (old.animate != widget.animate) _sync();
  }

  void _sync() {
    if (widget.animate && !_still) {
      if (!_clock.isAnimating) _clock.repeat();
    } else {
      _clock
        ..stop()
        ..value = 0;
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
    final size = widget.size;
    final motion = _AlexMotion(_clock, still: _still);

    return RepaintBoundary(
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Soft contact shadow; it shrinks a little as Alex rises.
            Positioned(
              left: size * 0.16,
              right: size * 0.16,
              bottom: -9,
              height: 10,
              child: CustomPaint(
                painter: _GroundShadowPainter(motion, p.shadow),
              ),
            ),
            AnimatedBuilder(
              animation: _clock,
              child: _Body(
                size: size,
                bubbleOnLeft: widget.bubbleOnLeft,
                showBubble: widget.showBubble,
                motion: motion,
              ),
              builder: (context, child) => Transform.translate(
                offset: Offset(0, motion.float),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Everything that floats: orb (breathing), bubble and sparkles.
class _Body extends StatelessWidget {
  const _Body({
    required this.size,
    required this.bubbleOnLeft,
    required this.showBubble,
    required this.motion,
  });

  final double size;
  final bool bubbleOnLeft;
  final bool showBubble;
  final _AlexMotion motion;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    const bubbleW = 34.0, bubbleH = 22.0;
    final sparkle = p.isDark
        ? SolaceColors.moonGlow
        : Color.lerp(p.gold, p.primaryDeep, 0.15)!;

    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Ambient sparkles on the outer side, away from the bubble.
          Positioned.fill(
            child: CustomPaint(
              painter: _SparklePainter(motion, sparkle, mirror: !bubbleOnLeft),
            ),
          ),
          AnimatedBuilder(
            animation: motion.clock,
            child: _Orb(size: size),
            builder: (context, child) =>
                Transform.scale(scale: motion.breath, child: child),
          ),
          if (showBubble)
            AnimatedPositioned(
              duration: AppMotion.medium,
              curve: AppMotion.smooth,
              top: -AlexCompanion.overhangTop + 2,
              left: bubbleOnLeft
                  ? -AlexCompanion.overhangSide + 2
                  : size + AlexCompanion.overhangSide - bubbleW - 2,
              width: bubbleW,
              height: bubbleH,
              child: CustomPaint(
                painter: _BubblePainter(
                  motion,
                  fill: p.surface,
                  stroke: p.border,
                  shadow: p.shadow,
                  dot: p.accentText,
                  tailRight: bubbleOnLeft,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Orb extends StatelessWidget {
  const _Orb({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        // Light from the top-left gives a little volume without a glossy
        // look.
        gradient: RadialGradient(
          center: const Alignment(-0.35, -0.45),
          radius: 0.95,
          colors: [
            Color.lerp(p.primary, p.moonGlow, p.isDark ? 0.10 : 0.16)!,
            p.primaryDeep,
          ],
        ),
        border: Border.all(
          color: p.moonGlow.withValues(alpha: p.isDark ? 0.22 : 0.40),
        ),
        boxShadow: [
          BoxShadow(
            color: p.shadow,
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _CrescentPainter(p.moonGlow)),
      ),
    );
  }
}

/// Reads the shared loop and turns it into the companion's motion values.
/// Keeps the timing in one place, apart from the visuals.
class _AlexMotion {
  _AlexMotion(this.clock, {required this.still});

  final Animation<double> clock;
  final bool still;

  double get _t => clock.value;

  /// Vertical drift in logical pixels (one rise and fall per loop).
  double get float => -3.0 * math.sin(2 * math.pi * _t);

  /// 0 at rest, 1 at the top of the float.
  double get lift => (1 - math.cos(2 * math.pi * _t)) / 2;

  /// Very slight inhale/exhale, half a beat behind the float.
  double get breath =>
      1 + 0.022 * (1 - math.cos(2 * math.pi * (_t - 0.12))) / 2;

  /// Typing dots: three passes per loop, each dot a beat after the last.
  /// Returns 0..1 for dot [i].
  double dot(int i) {
    if (still) return 0.55;
    final x = (_t * 3 - i * 0.16) % 1.0;
    return x < 0.42 ? math.sin(math.pi * x / 0.42) : 0;
  }

  /// Sparkles appear briefly, at different moments, then rest.
  double sparkle(int i) {
    if (still) return i == 0 ? 0.6 : 0;
    final start = i == 0 ? 0.08 : 0.55;
    final x = (_t - start) % 1.0;
    const width = 0.30;
    if (x > width) return 0;
    final s = math.sin(math.pi * x / width);
    return s * s;
  }
}

class _GroundShadowPainter extends CustomPainter {
  _GroundShadowPainter(this.motion, this.color) : super(repaint: motion.clock);

  final _AlexMotion motion;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final shrink = 1 - 0.12 * motion.lift;
    final rect = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: size.width * shrink,
      height: size.height * shrink,
    );
    canvas.drawOval(
      rect,
      Paint()
        ..color = color.withValues(alpha: color.a * (0.9 - 0.3 * motion.lift))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
  }

  @override
  bool shouldRepaint(_GroundShadowPainter old) => old.color != color;
}

class _CrescentPainter extends CustomPainter {
  _CrescentPainter(this.moon);

  final Color moon;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final c = Offset(s * 0.47, s * 0.53);
    final r = s * 0.25;
    canvas.drawCircle(
      c,
      r * 1.2,
      Paint()
        ..color = moon.withValues(alpha: 0.14)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawPath(crescentPath(c, r), Paint()..color = moon);
  }

  @override
  bool shouldRepaint(_CrescentPainter old) => old.moon != moon;
}

class _BubblePainter extends CustomPainter {
  _BubblePainter(
    this.motion, {
    required this.fill,
    required this.stroke,
    required this.shadow,
    required this.dot,
    required this.tailRight,
  }) : super(repaint: motion.clock);

  final _AlexMotion motion;
  final Color fill, stroke, shadow, dot;

  /// Tail points down-right (towards an orb on the right) or down-left.
  final bool tailRight;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, w, h),
      Radius.circular(h / 2),
    );
    // Small rounded tail leaning towards the orb.
    final tx = tailRight ? w * 0.74 : w * 0.26;
    final dir = tailRight ? 1.0 : -1.0;
    final tail = Path()
      ..moveTo(tx - 5 * dir, h - 2)
      ..quadraticBezierTo(tx + 2 * dir, h + 2, tx + 7 * dir, h + 5)
      ..quadraticBezierTo(tx + 4 * dir, h + 1, tx + 4 * dir, h - 2)
      ..close();
    final shape = Path.combine(
      PathOperation.union,
      Path()..addRRect(body),
      tail,
    );

    canvas.drawPath(
      shape.shift(const Offset(0, 2)),
      Paint()
        ..color = shadow
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawPath(shape, Paint()..color = fill);
    canvas.drawPath(
      shape,
      Paint()
        ..color = stroke
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    const gap = 7.0, r = 2.1;
    final cy = h / 2;
    for (var i = 0; i < 3; i++) {
      final v = motion.dot(i);
      final cx = w / 2 + (i - 1) * gap;
      canvas.drawCircle(
        Offset(cx, cy - 1.2 * v),
        r * (1 + 0.15 * v),
        Paint()..color = dot.withValues(alpha: 0.35 + 0.65 * v),
      );
    }
  }

  @override
  bool shouldRepaint(_BubblePainter old) =>
      old.fill != fill ||
      old.stroke != stroke ||
      old.shadow != shadow ||
      old.dot != dot ||
      old.tailRight != tailRight ||
      old.motion.still != motion.still;
}

class _SparklePainter extends CustomPainter {
  _SparklePainter(this.motion, this.color, {required this.mirror})
    : super(repaint: motion.clock);

  final _AlexMotion motion;
  final Color color;

  /// Mirror horizontally so sparkles sit on the side away from the bubble.
  final bool mirror;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    // Positions relative to the orb, on its outer (bubble-free) side.
    final spots = [
      (Offset(s * 1.04, s * 0.02), s * 0.085),
      (Offset(s * 1.10, s * 0.56), s * 0.06),
    ];
    for (var i = 0; i < spots.length; i++) {
      final a = motion.sparkle(i);
      if (a <= 0.01) continue;
      var (c, r) = spots[i];
      if (mirror) c = Offset(s - c.dx, c.dy);
      canvas.drawPath(
        sparklePath(c, r * (0.7 + 0.3 * a)),
        Paint()..color = color.withValues(alpha: 0.85 * a),
      );
    }
  }

  @override
  bool shouldRepaint(_SparklePainter old) =>
      old.color != color ||
      old.mirror != mirror ||
      old.motion.still != motion.still;
}
