import 'package:flutter/material.dart';

import '../../../../core/core.dart';
import '../../../../shared/shared.dart';
import '../../../mood_tracking/ui/sections/mood_calendar_screen.dart';
import '../../../mood_tracking/ui/widgets/day_details.dart';
import '../../../mood_tracking/ui/widgets/day_index.dart';
import '../../../mood_tracking/ui/widgets/mood_calendar.dart'
    show journalInk, journalTint;

/// The last seven days, oldest to today: each day's mood face, a book where
/// there is a journal entry, and a tap for that day's details.
class WeekStrip extends StatelessWidget {
  const WeekStrip({super.key, required this.index, this.compact = false});

  final DayIndex index;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return SoftCard(
      padding: EdgeInsets.fromLTRB(
        compact ? 6 : 10,
        compact ? 4 : 8,
        compact ? 6 : 10,
        compact ? 6 : 10,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                // One line, shrinking if it must: height is precious here.
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Your last 7 days',
                      style: context.text.headlineSmall,
                      softWrap: false,
                    ),
                  ),
                ),
                PressableScale(
                  onTap: () =>
                      AppRouter.push(context, const MoodCalendarScreen()),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                    child: Text(
                      'See all',
                      style: context.text.labelMedium?.copyWith(
                        color: context.palette.accentText,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Row(
            children: [
              for (var ago = 6; ago >= 0; ago--)
                Expanded(
                  child: _Day(
                    day: DateTime(now.year, now.month, now.day - ago),
                    isToday: ago == 0,
                    index: index,
                    faceSize: compact ? 28 : 34,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.day,
    required this.isToday,
    required this.index,
    required this.faceSize,
  });

  final DateTime day;
  final bool isToday;
  final DayIndex index;
  final double faceSize;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final mood = index.displayMood(day);
    final journals = index.journalsOn(day).length;

    void open() {
      Haptics.light();
      DayDetails.showSheet(context, day);
    }

    final label = [
      isToday ? 'Today' : AppDates.fullDate(day),
      mood == null ? 'no mood recorded' : 'mood ${mood.label}',
      journals == 0
          ? 'no journal entry'
          : '$journals journal ${journals == 1 ? 'entry' : 'entries'}',
    ].join(', ');

    return Semantics(
      button: true,
      label: label,
      hint: 'Open this day',
      excludeSemantics: true,
      onTap: open,
      child: PressableScale(
        onTap: open,
        scale: 0.92,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                AppDates.initial(day),
                style: context.text.labelSmall?.copyWith(
                  color: isToday ? p.accentText : p.textSecondary,
                  fontWeight: isToday ? FontWeight.w800 : null,
                ),
              ),
              const SizedBox(height: 4),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  if (mood != null)
                    MoodFace(mood: mood, size: faceSize)
                  else
                    Container(
                      width: faceSize,
                      height: faceSize,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: journals > 0 ? journalTint(p) : null,
                        border: Border.all(
                          color: isToday ? p.accentText : p.border,
                          width: isToday ? 2 : 1.4,
                        ),
                      ),
                      child: journals > 0
                          ? Icon(
                              Icons.menu_book_rounded,
                              size: faceSize * 0.46,
                              color: journalInk(p),
                            )
                          : null,
                    ),
                  if (mood != null && journals > 0)
                    Positioned(
                      right: -4,
                      bottom: -3,
                      child: Container(
                        padding: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: p.surface.withValues(alpha: 1),
                        ),
                        child: Icon(
                          Icons.menu_book_rounded,
                          size: 10,
                          color: journalInk(p),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
