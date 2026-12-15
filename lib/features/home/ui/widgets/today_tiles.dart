import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/core.dart';
import '../../../../data/data.dart';
import '../../../../shared/shared.dart';
import '../../../journal/cubit/journal_cubit.dart';
import '../../../mood_tracking/ui/widgets/check_in_sheet.dart';
import '../../../shell/nav_cubit.dart';

/// Today's writing and today's mood, side by side.
///
/// The floating Alex companion rests over the bottom right corner, its
/// bubble reaching a little further. That is why the art is at the bottom
/// left, and why Mood, whose text is always short, is on the right.
class TodayTiles extends StatelessWidget {
  const TodayTiles({
    super.key,
    required this.today,
    required this.journal,
    this.compact = false,
  });

  /// Today's check-in, if there is one.
  final MoodEntry? today;
  final JournalState journal;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final art = compact ? 36.0 : 46.0;
    final entry = today;
    final words = journal.todayWords;
    final goal = AppConfig.dailyWordGoal;
    final progress = clamp01(words / goal);
    final streak = journal.streak;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _Tile(
              compact: compact,
              title: "Today's writing",
              summary: words >= goal
                  ? 'Goal reached'
                  : words > 0
                  ? '$words of $goal words'
                  // No pressure when there is no run of days.
                  : streak < 2
                  ? 'A few words is enough'
                  : '$streak days in a row',
              hint: 'Opens your journal',
              art: _ProgressRing(progress: progress, size: art),
              onTap: () => context.read<NavCubit>().goTo(NavCubit.journal),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _Tile(
              compact: compact,
              title: entry == null
                  ? 'How do you feel?'
                  : 'Feeling ${entry.mood.label.toLowerCase()}',
              summary: entry == null
                  ? 'Check in'
                  : 'At ${AppDates.time(entry.date)}',
              hint: entry == null ? 'Opens the check-in' : 'Update your check-in',
              art: entry == null
                  ? Container(
                      width: art,
                      height: art,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: p.primary.withValues(alpha: 0.14),
                      ),
                      child: Icon(
                        Icons.add_reaction_outlined,
                        size: art * 0.54,
                        color: p.accentText,
                      ),
                    )
                  : MoodFace(mood: entry.mood, size: art),
              onTap: () => showCheckInSheet(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.title,
    required this.summary,
    required this.hint,
    required this.art,
    required this.onTap,
    required this.compact,
  });

  final String title;
  final String summary;
  final String hint;
  final Widget art;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return Semantics(
      button: true,
      label: '$title. $summary',
      hint: hint,
      excludeSemantics: true,
      onTap: onTap,
      child: SoftCard(
        onTap: onTap,
        padding: EdgeInsets.all(compact ? 12 : 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // softWrap off: one line also when asked how tall it needs to be.
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(title, style: text.titleMedium, softWrap: false),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(summary, style: text.bodySmall, softWrap: false),
            ),
            SizedBox(height: compact ? 6 : 10),
            art,
          ],
        ),
      ),
    );
  }
}

/// Today's words toward the daily goal.
class _ProgressRing extends StatelessWidget {
  const _ProgressRing({required this.progress, required this.size});

  final double progress;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: progress),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 1000),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => CustomPaint(
        size: Size.square(size),
        painter: _RingPainter(progress: v, color: p.primary, track: p.border),
      ),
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
    const stroke = 6.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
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
      old.progress != progress || old.color != color || old.track != track;
}
