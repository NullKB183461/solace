import 'package:flutter/material.dart';

import '../../../../core/core.dart';
import '../../../../data/data.dart';
import '../../../../shared/shared.dart';
import 'day_index.dart';

/// Monthly mood & journal calendar. Each day is a small rounded box:
/// a mood face when a mood was recorded, a soft tint (and tiny book) when a
/// journal entry exists, and neutral otherwise. Every day can be tapped.
class MoodCalendar extends StatelessWidget {
  const MoodCalendar({
    super.key,
    required this.month,
    required this.index,
    required this.selected,
    required this.onSelect,
    required this.onMonthChanged,
  });

  /// Any date inside the month to show.
  final DateTime month;
  final DayIndex index;
  final DateTime? selected;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<DateTime> onMonthChanged;

  static const _weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  DateTime get _first => DateTime(month.year, month.month);

  bool get _isCurrentMonth {
    final now = DateTime.now();
    return month.year == now.year && month.month == now.month;
  }

  void _shift(int delta) =>
      onMonthChanged(DateTime(month.year, month.month + delta));

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final leading = _first.weekday - 1; // Monday-first grid
    final cells = leading + daysInMonth;
    final rows = (cells / 7).ceil();

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _NavButton(
                icon: Icons.chevron_left_rounded,
                tooltip: 'Previous month',
                onTap: () => _shift(-1),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: AppMotion.medium,
                  child: Text(
                    AppDates.monthYear(month),
                    key: ValueKey('${month.year}-${month.month}'),
                    textAlign: TextAlign.center,
                    style: text.headlineSmall,
                  ),
                ),
              ),
              _NavButton(
                icon: Icons.chevron_right_rounded,
                tooltip: 'Next month',
                onTap: _isCurrentMonth ? null : () => _shift(1),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (final d in _weekdays)
                Expanded(
                  child: Text(
                    d,
                    textAlign: TextAlign.center,
                    style: text.labelSmall?.copyWith(letterSpacing: 1),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          GestureDetector(
            // Swipe left/right to change month.
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v > 250) _shift(-1);
              if (v < -250 && !_isCurrentMonth) _shift(1);
            },
            child: AnimatedSwitcher(
              duration: AppMotion.medium,
              child: Column(
                key: ValueKey('grid-${month.year}-${month.month}'),
                children: [
                  for (var r = 0; r < rows; r++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          for (var c = 0; c < 7; c++)
                            Expanded(
                              child: _cell(
                                context,
                                r * 7 + c - leading + 1,
                                daysInMonth,
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          _Legend(palette: p),
        ],
      ),
    );
  }

  Widget _cell(BuildContext context, int dayNumber, int daysInMonth) {
    if (dayNumber < 1 || dayNumber > daysInMonth) {
      return const SizedBox(height: 48);
    }
    final day = DateTime(month.year, month.month, dayNumber);
    final today = AppDates.dateOnly(DateTime.now());
    return _DayCell(
      day: day,
      mood: index.displayMood(day),
      hasJournal: index.hasJournal(day),
      isToday: day == today,
      isFuture: day.isAfter(today),
      isSelected: selected != null && AppDates.dateOnly(selected!) == day,
      onTap: () => onSelect(day),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.mood,
    required this.hasJournal,
    required this.isToday,
    required this.isFuture,
    required this.isSelected,
    required this.onTap,
  });

  final DateTime day;
  final Mood? mood;
  final bool hasJournal;
  final bool isToday;
  final bool isFuture;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;

    final Color background = hasJournal
        ? journalTint(p)
        : p.surfaceMuted.withValues(alpha: p.isDark ? 0.35 : 0.55);
    final Color borderColor = isSelected
        ? p.accentText
        : isToday
        ? p.plum.withValues(alpha: 0.8)
        : Colors.transparent;

    final semantics = [
      AppDates.fullDate(day),
      if (isToday) 'today',
      if (mood != null) 'mood ${mood!.label}',
      hasJournal ? 'journal entry' : 'no journal entry',
    ].join(', ');

    return Semantics(
      button: true,
      selected: isSelected,
      label: semantics,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2.5),
        child: PressableScale(
          onTap: onTap,
          scale: 0.92,
          child: AnimatedContainer(
            duration: AppMotion.medium,
            curve: AppMotion.smooth,
            height: 48,
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: borderColor,
                width: isSelected ? 2 : 1.2,
              ),
            ),
            child: Stack(
              children: [
                if (hasJournal)
                  Positioned(
                    top: 3,
                    right: 3,
                    child: Icon(
                      Icons.menu_book_rounded,
                      size: 9,
                      color: journalInk(p),
                    ),
                  ),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${day.day}',
                        style: text.labelMedium?.copyWith(
                          fontSize: 12.5,
                          color: isFuture
                              ? p.textSecondary.withValues(alpha: 0.45)
                              : (isToday || isSelected)
                              ? p.textPrimary
                              : p.textSecondary,
                          fontWeight: isToday ? FontWeight.w800 : null,
                        ),
                      ),
                      const SizedBox(height: 3),
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: mood == null
                            ? null
                            : MoodFace(mood: mood!, size: 18),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.icon, required this.tooltip, this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      visualDensity: VisualDensity.compact,
      icon: Icon(
        icon,
        color: onTap == null
            ? p.textSecondary.withValues(alpha: 0.3)
            : p.textPrimary,
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.palette});

  final SolacePalette palette;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final style = context.text.labelSmall;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.sentiment_satisfied_alt_rounded, size: 14, color: p.plum),
        const SizedBox(width: 4),
        Text('Mood', style: style),
        const SizedBox(width: 18),
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: journalTint(p),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Icon(Icons.menu_book_rounded, size: 9, color: journalInk(p)),
        ),
        const SizedBox(width: 4),
        Text('Journal', style: style),
      ],
    );
  }
}

/// Soft lilac wash marking days that have a journal entry. Distinct from the
/// neutral day boxes and from the mood faces, and within the app's palette.
Color journalTint(SolacePalette p) =>
    p.accent.withValues(alpha: p.isDark ? 0.34 : 0.48);

/// Ink for the small journal (book) marks.
Color journalInk(SolacePalette p) => p.isDark ? p.moonGlow : p.plum;
