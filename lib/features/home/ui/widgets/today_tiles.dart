import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/core.dart';
import '../../../../data/data.dart';
import '../../../../shared/shared.dart';
import '../../../journal/cubit/journal_cubit.dart';
import '../../../mood_tracking/ui/widgets/check_in_sheet.dart';
import '../../../shell/nav_cubit.dart';

/// Today's writing, as a page filling with ink, and today's mood, as its
/// face.
///
/// The floating Alex companion rests over the bottom right corner, its
/// bubble reaching a little further. That is why Mood is on the right: its
/// face sits at the left and leaves that corner empty.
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
    final entry = today;
    final words = journal.todayWords;
    final goal = AppConfig.dailyWordGoal;
    final art = compact ? 36.0 : 46.0;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _Tile(
              compact: compact,
              title: "Today's writing",
              caption: words == 0
                  ? 'A blank page'
                  : words >= goal
                  ? '$words words, goal reached'
                  : '$words of $goal words',
              hint: 'Opens your journal',
              art: SizedBox(
                height: art,
                width: double.infinity,
                child: _WrittenPage(progress: clamp01(words / goal)),
              ),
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
              caption: entry == null
                  ? 'Check in'
                  : 'At ${AppDates.time(entry.date)}',
              hint: entry == null ? 'Opens the check-in' : 'Update your check-in',
              art: entry == null
                  ? CustomPaint(
                      size: Size.square(art),
                      painter: _DashedCirclePainter(context.palette.plum),
                    )
                  : MoodFace(mood: entry.mood, size: art),
              clearOfAlex: true,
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
    required this.caption,
    required this.hint,
    required this.art,
    required this.onTap,
    required this.compact,
    this.clearOfAlex = false,
  });

  final String title;
  final String caption;
  final String hint;
  final Widget art;
  final VoidCallback onTap;
  final bool compact;

  /// Keeps the caption out from under the companion.
  final bool clearOfAlex;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    // One line each, shrinking if it must. softWrap off: also one line when
    // asked how tall it needs to be.
    Widget line(String s, TextStyle? style) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(s, style: style, softWrap: false),
    );
    return Semantics(
      button: true,
      label: '$title. $caption',
      hint: hint,
      excludeSemantics: true,
      onTap: onTap,
      child: SoftCard(
        onTap: onTap,
        padding: EdgeInsets.all(compact ? 12 : 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            line(title, text.titleMedium),
            Padding(
              padding: EdgeInsets.only(right: clearOfAlex ? 44 : 0),
              child: line(caption, text.bodySmall),
            ),
            SizedBox(height: compact ? 6 : 10),
            art,
          ],
        ),
      ),
    );
  }
}

/// Ruled lines that fill with ink, left to right and top to bottom, as the
/// day's words approach the goal.
class _WrittenPage extends StatelessWidget {
  const _WrittenPage({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: progress),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => CustomPaint(
        painter: _PagePainter(progress: v, ink: p.primary, rule: p.border),
      ),
    );
  }
}

class _PagePainter extends CustomPainter {
  const _PagePainter({
    required this.progress,
    required this.ink,
    required this.rule,
  });

  static const _lines = 4;

  final double progress;
  final Color ink, rule;

  @override
  void paint(Canvas canvas, Size size) {
    final gap = size.height / _lines;
    for (var i = 0; i < _lines; i++) {
      final y = gap * (i + 0.6);
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()
          ..color = rule
          ..strokeWidth = 1.5,
      );
      final written = (progress * _lines - i).clamp(0.0, 1.0);
      if (written > 0) {
        canvas.drawLine(
          Offset(1.5, y),
          Offset(math.max(1.5, size.width * written - 1.5), y),
          Paint()
            ..color = ink
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_PagePainter old) =>
      old.progress != progress || old.ink != ink || old.rule != rule;
}

/// Where today's face will be.
class _DashedCirclePainter extends CustomPainter {
  const _DashedCirclePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 2.0;
    const dashes = 14;
    const step = math.pi * 2 / dashes;
    final rect = (Offset.zero & size).deflate(stroke);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(rect, step * i, step * 0.5, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DashedCirclePainter old) => old.color != color;
}
