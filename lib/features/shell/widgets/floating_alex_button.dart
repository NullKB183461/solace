import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/core.dart';
import 'alex_companion.dart';

/// Floating shortcut to the Alex chat, drawn as the animated
/// [AlexCompanion]. Drag it anywhere; on release it settles against the
/// nearer side edge. It always stays on screen and clear of the bottom
/// navigation, and its position is remembered on this device.
///
/// Fills its parent (put it in a Positioned.fill); only the orb itself
/// takes touches, so everything around it stays usable.
class FloatingAlexButton extends StatefulWidget {
  const FloatingAlexButton({
    super.key,
    required this.onPressed,
    required this.bottomReserved,
    this.active = true,
  });

  final VoidCallback onPressed;

  /// Height at the bottom of the screen kept free (the navigation bar).
  final double bottomReserved;

  /// False while the button is hidden; pauses its animation.
  final bool active;

  @override
  State<FloatingAlexButton> createState() => _FloatingAlexButtonState();
}

class _FloatingAlexButtonState extends State<FloatingAlexButton> {
  static const _size = 58.0;
  static const _edge = 14.0;

  /// On narrower screens, or with larger text, the bubble would cover the
  /// text of Home's cards.
  static const _bubbleWidth = 400.0;
  static const _prefSide = 'alex_button.right';
  static const _prefY = 'alex_button.y';

  /// Resting place: which side, and how far down the allowed area
  /// (0 = top, 1 = just above the navigation bar).
  bool _right = true;
  double _y = 1;

  /// Live top-left position while dragging.
  Offset? _drag;

  bool _pressed = false;

  void _press(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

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
        final minY = padding.top + 8 + AlexCompanion.overhangTop;
        final maxY = box.maxHeight - widget.bottomReserved - _size - 8;
        final span = (maxY - minY).clamp(0.0, double.infinity);

        final rest = Offset(_right ? maxX : minX, minY + span * _y);
        final pos = _drag ?? rest;
        final dragging = _drag != null;
        // The bubble faces the middle of the screen.
        final onRightHalf = pos.dx + _size / 2 > box.maxWidth / 2;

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
                  onTapDown: (_) => _press(true),
                  onTapUp: (_) => _press(false),
                  onTapCancel: () => _press(false),
                  onTap: () {
                    Haptics.light();
                    widget.onPressed();
                  },
                  onPanStart: (_) => setState(() {
                    _pressed = false;
                    _drag = pos;
                  }),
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
                    scale: dragging
                        ? 1.08
                        : _pressed
                        ? 0.92
                        : 1,
                    duration: AppMotion.fast,
                    curve: AppMotion.smooth,
                    child: AlexCompanion(
                      size: _size,
                      bubbleOnLeft: onRightHalf,
                      showBubble:
                          box.maxWidth >=
                          MediaQuery.textScalerOf(context).scale(_bubbleWidth),
                      animate: widget.active && !dragging,
                    ),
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
