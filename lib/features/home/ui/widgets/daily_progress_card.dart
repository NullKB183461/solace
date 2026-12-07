import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/core.dart';
import '../../../../shared/shared.dart';
import '../../../journal/cubit/journal_cubit.dart';

/// Ring showing today's words toward the goal, plus the week at a glance.
class DailyProgressCard extends StatelessWidget {
  const DailyProgressCard({super.key, required this.journal});

  final JournalState journal;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    final words = journal.todayWords;
    final goal = AppConfig.dailyWordGoal;
    final progress = clamp01(words / goal);
    final streak = journal.streak;

    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: progress),
                duration: const Duration(milliseconds: 1000),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => SizedBox(
                  width: 86,
                  height: 86,
                  child: CustomPaint(
                    painter: _RingPainter(
                      progress: v,
                      color: p.primary,
                      track: p.border,
                    ),
                    child: Center(
                      child: Text(
                        '${(v * 100).round()}%',
                        style: text.titleMedium,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Today's writing", style: text.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      words >= goal
                          ? 'Goal reached. Lovely work.'
                          : words == 0
                          ? 'Nothing yet. A few words is enough.'
                          : '$words of $goal words',
                      style: text.bodyMedium?.copyWith(color: p.textSecondary),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          Icons.local_florist_rounded,
                          size: 18,
                          color: p.plum,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          // No pressure when there is no run of days.
                          streak < 2
                              ? 'Write whenever it feels right'
                              : '$streak days in a row',
                          style: text.labelMedium,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _WeekDots(dots: journal.weekDots),
        ],
      ),
    );
  }
}

class _WeekDots extends StatelessWidget {
  const _WeekDots({required this.dots});

  final List<bool> dots;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final todayIndex = DateTime.now().weekday - 1;
    const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 0; i < 7; i++)
          Column(
            children: [
              AnimatedContainer(
                duration: AppMotion.medium,
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: dots[i]
                      ? LinearGradient(colors: [p.primary, p.primaryDeep])
                      : null,
                  border: Border.all(
                    color: i == todayIndex ? p.primary : p.border,
                    width: i == todayIndex ? 2 : 1,
                  ),
                ),
                child: dots[i]
                    ? Icon(
                        Icons.check_rounded,
                        size: 17,
                        color: p.textOnPrimary,
                      )
                    : null,
              ),
              const SizedBox(height: 6),
              Text(
                labels[i],
                style: context.text.labelSmall?.copyWith(
                  fontWeight: i == todayIndex
                      ? FontWeight.w800
                      : FontWeight.w600,
                  color: i == todayIndex ? p.textPrimary : p.textSecondary,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.color,
    required this.track,
  });

  final double progress;
  final Color color, track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 9.0;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2, false, base..color = track);
    if (progress > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * progress,
        false,
        base..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.color != color;
}
