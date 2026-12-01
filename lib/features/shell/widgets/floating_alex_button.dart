import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/core.dart';
import '../../../shared/illustrations/shapes.dart';

/// A draggable orb that opens the Alex chat, styled after the Solace mark
/// (a glowing crescent on olive). Drag it anywhere; on release it settles
/// against the nearer side edge. It always stays on screen and clear of
/// the bottom navigation, and its position is remembered on this device.
///
/// Fills its parent (put it in a Positioned.fill); only the orb itself
/// takes touches, so everything around it stays usable.
class FloatingAlexButton extends StatefulWidget {
  const FloatingAlexButton({
    super.key,
    required this.onPressed,
    required this.bottomReserved,
  });

  final VoidCallback onPressed;

  /// Height at the bottom of the screen kept free (the navigation bar).
  final double bottomReserved;

  @override
  State<FloatingAlexButton> createState() => _FloatingAlexButtonState();
}

class _FloatingAlexButtonState extends State<FloatingAlexButton> {
  static const _size = 60.0;
  static const _edge = 14.0;
  static const _prefSide = 'alex_button.right';
  static const _prefY = 'alex_button.y';

  /// Resting place: which side, and how far down the allowed area
  /// (0 = top, 1 = just above the navigation bar).
  bool _right = true;
  double _y = 1;

  /// Live top-left position while dragging.
  Offset? _drag;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final right = prefs.getBool(_prefSide);
      final y = prefs.getDouble(_prefY);
      if (!mounted || (right == null && y == null)) return;
      setState(() {
        _right = right ?? _right;
        _y = (y ?? _y).clamp(0.0, 1.0);
      });
    } catch (e) {
      debugPrint('Could not restore Alex button position: $e');
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefSide, _right);
      await prefs.setDouble(_prefY, _y);
    } catch (e) {
      debugPrint('Could not save Alex button position: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.of(context).padding;
    return LayoutBuilder(
      builder: (context, box) {
        final minX = _edge;
        final maxX = box.maxWidth - _size - _edge;
        final minY = padding.top + 8;
        final maxY = box.maxHeight - widget.bottomReserved - _size - 8;
        final span = (maxY - minY).clamp(0.0, double.infinity);

        final rest = Offset(_right ? maxX : minX, minY + span * _y);
        final pos = _drag ?? rest;
        final dragging = _drag != null;

        return Stack(
          children: [
            AnimatedPositioned(
              duration: dragging ? Duration.zero : AppMotion.medium,
              curve: Curves.easeOutBack,
              left: pos.dx,
              top: pos.dy,
              child: Semantics(
                button: true,
                label: 'Talk to Alex',
                hint: 'Opens your chat with Alex',
                child: GestureDetector(
                  onTap: () {
                    Haptics.light();
                    widget.onPressed();
                  },
                  onPanStart: (_) => setState(() => _drag = pos),
                  onPanUpdate: (d) => setState(() {
                    final p = _drag! + d.delta;
                    _drag = Offset(
                      p.dx.clamp(minX, maxX),
                      p.dy.clamp(minY, maxY),
                    );
                  }),
                  onPanEnd: (_) {
                    final p = _drag ?? pos;
                    setState(() {
                      _right = p.dx + _size / 2 > box.maxWidth / 2;
                      _y = span == 0 ? 1 : ((p.dy - minY) / span).clamp(0, 1);
                      _drag = null;
                    });
                    Haptics.light();
                    _persist();
                  },
                  child: AnimatedScale(
                    scale: dragging ? 1.08 : 1,
                    duration: AppMotion.fast,
                    curve: AppMotion.smooth,
                    child: const _AlexOrb(size: _size),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _AlexOrb extends StatelessWidget {
  const _AlexOrb({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [p.primary, p.primaryDeep],
        ),
        border: Border.all(color: p.moonGlow.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: p.moonGlow.withValues(alpha: p.isDark ? 0.22 : 0.45),
            blurRadius: 18,
            spreadRadius: 1,
          ),
          BoxShadow(
            color: p.shadow,
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: CustomPaint(painter: _CrescentPainter(p.moonGlow, p.gold)),
    );
  }
}

/// The Solace crescent with a small sparkle beside it.
class _CrescentPainter extends CustomPainter {
  _CrescentPainter(this.moon, this.sparkle);

  final Color moon;
  final Color sparkle;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final c = Offset(s * 0.46, s * 0.54);
    final r = s * 0.25;
    canvas.drawCircle(
      c,
      r * 1.25,
      Paint()
        ..color = moon.withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawPath(crescentPath(c, r), Paint()..color = moon);
    canvas.drawPath(
      sparklePath(Offset(s * 0.70, s * 0.30), s * 0.085),
      Paint()..color = Color.lerp(moon, sparkle, 0.35)!,
    );
  }

  @override
  bool shouldRepaint(_CrescentPainter old) =>
      old.moon != moon || old.sparkle != sparkle;
}
