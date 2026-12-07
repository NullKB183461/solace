import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/core.dart';
import '../../../../data/data.dart';
import '../../../../shared/shared.dart';

/// Seven bars (one per day). Each bar rises to the day's average mood and,
/// in the full size, is topped with that mood's face so it never relies on
/// colour alone. Each day is described for screen readers.
class MoodWeekBars extends StatelessWidget {
  const MoodWeekBars({
    super.key,
    required this.scores,
    required this.start,
    this.compact = false,
  });

  final List<double?> scores;
  final DateTime start;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final maxHeight = compact ? 46.0 : 120.0;
    final barWidth = compact ? 12.0 : 26.0;
    final faceSize = compact ? 0.0 : 20.0;
    final today = DateTime.now();
    final still = MediaQuery.disableAnimationsOf(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < scores.length; i++)
          Expanded(
            child: Builder(
              builder: (context) {
                final day = start.add(Duration(days: i));
                final isToday = AppDates.isSameDay(day, today);
                final score = scores[i];
                final mood = score == null ? null : Mood.fromScore(score);
                return Semantics(
                  label:
                      '${AppDates.fullDate(day)}${isToday ? ', today' : ''}: '
                      '${mood?.label ?? 'no check-in'}',
                  excludeSemantics: true,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: maxHeight + faceSize,
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: score == null
                              ? Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: p.border,
                                  ),
                                )
                              : TweenAnimationBuilder<double>(
                                  tween: Tween<double>(
                                    begin: 0,
                                    end: score / 5,
                                  ),
                                  duration: still
                                      ? Duration.zero
                                      : Duration(milliseconds: 600 + i * 70),
                                  curve: Curves.easeOutCubic,
                                  builder: (context, v, _) => Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (!compact) ...[
                                        MoodFace(
                                          mood: mood!,
                                          size: faceSize - 2,
                                        ),
                                        const SizedBox(height: 2),
                                      ],
                                      Container(
                                        width: barWidth,
                                        height: math.max(8.0, maxHeight * v),
                                        decoration: BoxDecoration(
                                          color: moodColor(mood!),
                                          borderRadius: BorderRadius.circular(
                                            barWidth,
                                          ),
                                          border: Border.all(
                                            color: Colors.white.withValues(
                                              alpha: 0.5,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                        ),
                      ),
                      SizedBox(height: compact ? 6 : 8),
                      Text(
                        AppDates.initial(day),
                        style: context.text.labelSmall?.copyWith(
                          color: isToday ? p.textPrimary : p.textSecondary,
                          fontWeight: isToday
                              ? FontWeight.w800
                              : FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

/// Smooth line through the days that have a check-in. The left axis shows
/// the Stressed, Okay and Joyful faces so the height reads without colour.
class MoodTrendChart extends StatelessWidget {
  const MoodTrendChart({super.key, required this.values, required this.start});

  final List<double?> values;
  final DateTime start;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final mid = start.add(Duration(days: values.length ~/ 2));
    final end = start.add(Duration(days: values.length - 1));
    final still = MediaQuery.disableAnimationsOf(context);
    final logged = values.whereType<double>().length;
    const height = 150.0;
    const axis = 24.0;
    return Semantics(
      label:
          'Mood line from ${AppDates.shortDate(start)} to '
          '${AppDates.shortDate(end)}, $logged '
          '${logged == 1 ? 'check-in' : 'check-ins'}. Higher means lighter.',
      excludeSemantics: true,
      child: Column(
        children: [
          SizedBox(
            height: height,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: axis,
                  child: Stack(
                    children: [
                      for (final m in const [
                        Mood.joyful,
                        Mood.okay,
                        Mood.stressed,
                      ])
                        Positioned(
                          left: 0,
                          top:
                              _TrendPainter.yFor(m.score.toDouble(), height) -
                              9,
                          child: MoodFace(mood: m, size: 18),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(values.length),
                    tween: Tween<double>(begin: 0, end: 1),
                    duration: still
                        ? Duration.zero
                        : const Duration(milliseconds: 1100),
                    curve: Curves.easeOutCubic,
                    builder: (context, t, _) => CustomPaint(
                      size: Size.infinite,
                      painter: _TrendPainter(
                        values: values,
                        progress: t,
                        line: p.primary,
                        grid: p.border,
                        fillTop: p.primary.withValues(alpha: 0.26),
                        dotFill: p.surface,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: axis + 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(AppDates.shortDate(start), style: context.text.labelSmall),
                Text(AppDates.shortDate(mid), style: context.text.labelSmall),
                Text(AppDates.shortDate(end), style: context.text.labelSmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.values,
    required this.progress,
    required this.line,
    required this.grid,
    required this.fillTop,
    required this.dotFill,
  });

  final List<double?> values;
  final double progress;
  final Color line, grid, fillTop, dotFill;

  /// Vertical position of a mood score (1..5) in a chart [h] tall.
  static double yFor(double score, double h) =>
      h - ((score - 1) / 4) * h * 0.82 - h * 0.09;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    double yFor(double score) => _TrendPainter.yFor(score, h);

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final v in [1.0, 3.0, 5.0]) {
      canvas.drawLine(Offset(0, yFor(v)), Offset(w, yFor(v)), gridPaint);
    }

    final n = values.length;
    final points = <Offset>[];
    final scores = <double>[];
    for (var i = 0; i < n; i++) {
      final v = values[i];
      if (v == null) continue;
      points.add(Offset(w * i / math.max(1, n - 1), yFor(v)));
      scores.add(v);
    }
    if (points.isEmpty) return;

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, w * progress, h));

    if (points.length >= 2) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (var i = 1; i < points.length; i++) {
        final a = points[i - 1];
        final b = points[i];
        final mx = (a.dx + b.dx) / 2;
        path.cubicTo(mx, a.dy, mx, b.dy, b.dx, b.dy);
      }
      final fill = Path.from(path)
        ..lineTo(points.last.dx, h)
        ..lineTo(points.first.dx, h)
        ..close();
      canvas.drawPath(
        fill,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [fillTop, fillTop.withValues(alpha: 0)],
          ).createShader(Rect.fromLTWH(0, 0, w, h)),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = line,
      );
    }

    for (var i = 0; i < points.length; i++) {
      final color = moodColor(Mood.fromScore(scores[i]));
      canvas.drawCircle(points[i], 5, Paint()..color = dotFill);
      canvas.drawCircle(
        points[i],
        5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = Color.lerp(color, line, 0.45)!,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.progress != progress ||
      old.values != values ||
      old.line != line ||
      old.grid != grid ||
      old.dotFill != dotFill;
}
