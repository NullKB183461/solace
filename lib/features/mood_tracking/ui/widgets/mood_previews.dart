import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/core.dart';
import '../../../../data/data.dart';
import '../../../../shared/shared.dart';
import 'day_index.dart';

/// This month in miniature, laid out like the Calendar page: a dot per day
/// in that day's mood colour, today ringed. Days with only a journal entry
/// are grey; days still to come are faint. Scales to the space it is given.
class MonthDots extends StatelessWidget {
  const MonthDots({super.key, required this.index, required this.today});

  final DayIndex index;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final days = DateTime(today.year, today.month + 1, 0).day;
    return CustomPaint(
      size: Size.infinite,
      painter: _MonthPainter(
        leading: DateTime(today.year, today.month).weekday - 1,
        today: today.day,
        fills: [
          for (var d = 1; d <= days; d++)
            _fill(p, DateTime(today.year, today.month, d)),
        ],
        outline: p.textSecondary.withValues(alpha: 0.35),
        ring: p.primary,
      ),
    );
  }

  Color? _fill(SolacePalette p, DateTime day) {
    final mood = index.displayMood(day);
    if (mood != null) return moodColor(mood);
    return index.hasJournal(day)
        ? p.textSecondary.withValues(alpha: 0.45)
        : null;
  }
}

class _MonthPainter extends CustomPainter {
  const _MonthPainter({
    required this.leading,
    required this.today,
    required this.fills,
    required this.outline,
    required this.ring,
  });

  /// Empty places before the 1st (weeks start on Monday).
  final int leading;
  final int today;

  /// One per day of the month; null when nothing was recorded.
  final List<Color?> fills;
  final Color outline, ring;

  @override
  void paint(Canvas canvas, Size size) {
    final rows = ((leading + fills.length) / 7).ceil();
    final column = size.width / 7;
    final row = math.min(size.height / rows, column);
    final r = math.min(row, column) * 0.38;
    final top = (size.height - row * rows) / 2;
    for (final (i, fill) in fills.indexed) {
      final day = i + 1;
      final cell = leading + i;
      final c = Offset(
        column * (cell % 7 + 0.5),
        top + row * (cell ~/ 7 + 0.5),
      );
      if (fill != null) {
        canvas.drawCircle(c, r, Paint()..color = fill);
      } else {
        canvas.drawCircle(
          c,
          r - 0.6,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = day > today
                ? outline.withValues(alpha: outline.a * 0.45)
                : outline,
        );
      }
      if (day == today) {
        canvas.drawCircle(
          c,
          r + 2.2,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = ring,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_MonthPainter old) => true;
}

/// How often each mood was logged, one named bar each, lightest first.
/// Shares the height it is given between the five.
class MoodBars extends StatelessWidget {
  const MoodBars({super.key, required this.counts});

  final Map<Mood, int> counts;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final style = context.text.labelSmall?.copyWith(letterSpacing: 0);
    final most = math.max(1, counts.values.fold(0, math.max));
    return Column(
      children: [
        for (final m in Mood.scale.reversed)
          Expanded(
            child: Row(
              children: [
                SizedBox(
                  width: MediaQuery.textScalerOf(context).scale(50),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(m.label, style: style, softWrap: false),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: 3,
                        maxHeight: 14,
                      ),
                      child: FractionallySizedBox(
                        widthFactor: math.max(0.03, (counts[m] ?? 0) / most),
                        heightFactor: 0.72,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: (counts[m] ?? 0) == 0
                                ? p.border
                                : moodColor(m),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
