import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/core.dart';
import '../../../../data/data.dart';
import '../../../../shared/shared.dart';
import '../../../journal/ui/journal_editor_screen.dart';
import '../../../mood_tracking/ui/widgets/check_in_sheet.dart';
import '../../../shell/nav_cubit.dart';

/// New entry, Log mood and Talk, each with a small drawing of what it opens:
/// a page being written, the five mood faces, a speech bubble.
class QuickActions extends StatelessWidget {
  const QuickActions({super.key, this.compact = false});

  /// Words only, in one low row.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final actions = <(String, Widget, VoidCallback)>[
      (
        'New entry',
        const _PageDrawing(),
        () => AppRouter.push(context, const JournalEditorScreen()),
      ),
      ('Log mood', const _FacesDrawing(), () => showCheckInSheet(context)),
      (
        'Talk',
        const _BubbleDrawing(),
        () => context.read<NavCubit>().goTo(NavCubit.companion),
      ),
    ];
    return Row(
      children: [
        for (final (i, (label, drawing, onTap)) in actions.indexed) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: _Action(
              label: label,
              drawing: compact ? null : drawing,
              onTap: onTap,
            ),
          ),
        ],
      ],
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.label,
    required this.drawing,
    required this.onTap,
  });

  static const _drawingHeight = 26.0;

  final String label;
  final Widget? drawing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // softWrap off: one line also when asked how tall it needs to be.
    final name = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(label, style: context.text.titleSmall, softWrap: false),
    );
    final drawing = this.drawing;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: SoftCard(
        onTap: onTap,
        radius: 20,
        padding: EdgeInsets.symmetric(
          horizontal: 12,
          vertical: drawing == null ? 0 : 12,
        ),
        child: drawing == null
            ? SizedBox(height: 48, child: Center(child: name))
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: _drawingHeight, child: drawing),
                  const SizedBox(height: 10),
                  Align(alignment: Alignment.centerLeft, child: name),
                ],
              ),
      ),
    );
  }
}

/// Three ruled lines, the first written and the second begun.
class _PageDrawing extends StatelessWidget {
  const _PageDrawing();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return CustomPaint(
      painter: _PagePainter(ink: p.primary, rule: p.border),
      size: Size.infinite,
    );
  }
}

class _PagePainter extends CustomPainter {
  const _PagePainter({required this.ink, required this.rule});

  final Color ink, rule;

  @override
  void paint(Canvas canvas, Size size) {
    void line(double y, double width, Color color) => canvas.drawLine(
      Offset(1, y),
      Offset(width - 1, y),
      Paint()
        ..color = color
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
    for (final (i, written) in const [1.0, 0.45, 0.0].indexed) {
      final y = size.height * (0.16 + 0.34 * i);
      line(y, size.width, rule);
      if (written > 0) line(y, size.width * written, ink);
    }
  }

  @override
  bool shouldRepaint(_PagePainter old) => old.ink != ink || old.rule != rule;
}

/// The five moods, slightly overlapping, as large as the card allows.
class _FacesDrawing extends StatelessWidget {
  const _FacesDrawing();

  @override
  Widget build(BuildContext context) {
    const size = 26.0;
    const step = 19.0;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: SizedBox(
        width: size + step * 4,
        height: size,
        child: Stack(
          children: [
            for (final (i, mood) in Mood.scale.indexed)
              Positioned(left: step * i, child: MoodFace(mood: mood, size: size)),
          ],
        ),
      ),
    );
  }
}

/// An outlined speech bubble with three dots.
class _BubbleDrawing extends StatelessWidget {
  const _BubbleDrawing();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: CustomPaint(
        painter: _BubblePainter(context.palette.primary),
        size: const Size(42, 26),
      ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  const _BubblePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 2.0;
    final w = size.width - stroke, h = size.height - stroke;
    const tail = 6.0, r = Radius.circular(8);
    final body = h - tail;
    final path = Path()
      ..moveTo(8, 0)
      ..lineTo(w - 8, 0)
      ..arcToPoint(Offset(w, 8), radius: r)
      ..lineTo(w, body - 8)
      ..arcToPoint(Offset(w - 8, body), radius: r)
      ..lineTo(17, body)
      ..lineTo(9, h)
      ..lineTo(9, body)
      ..lineTo(8, body)
      ..arcToPoint(Offset(0, body - 8), radius: r)
      ..lineTo(0, 8)
      ..arcToPoint(const Offset(8, 0), radius: r)
      ..close();
    canvas
      ..translate(stroke / 2, stroke / 2)
      ..drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeJoin = StrokeJoin.round,
      );
    for (final dx in const [-8.0, 0.0, 8.0]) {
      canvas.drawCircle(Offset(w / 2 + dx, body / 2), 1.8, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.color != color;
}
