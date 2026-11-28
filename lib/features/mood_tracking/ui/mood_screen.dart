import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../../shared/shared.dart';
import '../../journal/cubit/journal_cubit.dart';
import '../cubit/insight_cubit.dart';
import '../cubit/mood_cubit.dart';
import 'widgets/day_details.dart';
import 'widgets/day_index.dart';
import 'widgets/mood_calendar.dart';
import 'widgets/mood_charts.dart';

enum _Range { week, month }

class MoodScreen extends StatefulWidget {
  const MoodScreen({super.key});

  @override
  State<MoodScreen> createState() => _MoodScreenState();
}

class _MoodScreenState extends State<MoodScreen> {
  _Range _range = _Range.week;

  /// Month shown in the calendar, and the day whose details are open.
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _selected;

  void _ensureMonthLoaded() {
    final insights = context.read<InsightCubit>();
    final month = _month;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      insights.loadMonth(month);
    });
  }

  void _changeMonth(DateTime month) {
    Haptics.light();
    setState(() {
      _month = DateTime(month.year, month.month);
      _selected = null;
    });
  }

  void _select(DateTime day) {
    Haptics.light();
    setState(() {
      _selected = _selected != null && AppDates.isSameDay(_selected!, day)
          ? null
          : day;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Daily analyses load a month at a time (cached in InsightCubit).
    _ensureMonthLoaded();
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const TabHeader(
              title: 'Mood',
              subtitle: 'However you feel is welcome here',
            ),
            Expanded(
              child: Builder(
                builder: (context) {
                  final state = context.watch<MoodCubit>().state;
                  final journal = context.watch<JournalCubit>().state;
                  final index = DayIndex(
                    moods: state.entries,
                    journals: journal.entries,
                  );
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screen,
                      4,
                      AppSpacing.screen,
                      AppSpacing.navClearance + 12,
                    ),
                    children: [
                      const SizedBox(height: 14),
                      MoodCalendar(
                        month: _month,
                        index: index,
                        selected: _selected,
                        onSelect: _select,
                        onMonthChanged: _changeMonth,
                      ),
                      AnimatedSize(
                        duration: AppMotion.medium,
                        curve: AppMotion.smooth,
                        alignment: Alignment.topCenter,
                        child: _selected == null
                            ? Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: Center(
                                  child: Text(
                                    'Tap a day to see its mood, reflection and journal.',
                                    style: context.text.bodySmall,
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              )
                            : Padding(
                                padding: const EdgeInsets.only(top: 14),
                                child: SoftCard(
                                  key: ValueKey(_selected),
                                  padding: const EdgeInsets.fromLTRB(
                                    18,
                                    16,
                                    10,
                                    18,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: DayDetails(
                                      day: _selected!,
                                      onClose: () =>
                                          setState(() => _selected = null),
                                    ),
                                  ),
                                ),
                              ),
                      ),
                      const SizedBox(height: 28),
                      Row(
                        children: [
                          const Expanded(
                            child: SectionHeader(title: 'Insights'),
                          ),
                          _RangeToggle(
                            range: _range,
                            onChanged: (r) => setState(() => _range = r),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _insights(context, state),
                      const SizedBox(height: 28),
                      const SectionHeader(title: 'History'),
                      const SizedBox(height: 4),
                      Text(
                        'Your last 7 days with a journal entry',
                        style: context.text.bodySmall,
                      ),
                      const SizedBox(height: 14),
                      ..._history(context, journal, index),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- insights
  Widget _insights(BuildContext context, MoodState state) {
    if (state.status == LoadStatus.loading) {
      return const Shimmer(
        child: Column(
          children: [
            SkeletonBox(height: 70, radius: 20),
            SizedBox(height: 14),
            SkeletonBox(height: 170, radius: 22),
          ],
        ),
      );
    }
    if (state.status == LoadStatus.error) {
      return SoftCard(
        child: Column(
          children: [
            Text(
              "We couldn't load your insights.",
              style: context.text.bodyMedium,
            ),
            const SizedBox(height: 12),
            AppButton(
              label: 'Try again',
              icon: Icons.refresh_rounded,
              compact: true,
              expand: false,
              variant: AppButtonVariant.soft,
              onPressed: context.read<MoodCubit>().load,
            ),
          ],
        ),
      );
    }

    final stats = state.stats;
    final today = AppDates.dateOnly(DateTime.now());
    final isWeek = _range == _Range.week;
    final start = isWeek
        ? AppDates.startOfWeek(today)
        : today.subtract(const Duration(days: 29));
    final days = isWeek ? 7 : 30;
    final logs = stats.between(start, start.add(Duration(days: days)));
    final average = stats.average(logs);
    final top = stats.topEmotion(logs);
    final values = stats.dailyAverages(start, days);

    return SoftCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isWeek ? 'This week' : 'Last 30 days',
            style: context.text.labelSmall,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  label: 'Average',
                  child: average == null
                      ? Text('-', style: context.text.titleLarge)
                      : Row(
                          children: [
                            MoodFace(mood: Mood.fromScore(average), size: 28),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                Mood.fromScore(average).label,
                                style: context.text.titleMedium,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              Expanded(
                child: _StatTile(
                  label: 'Check-ins',
                  child: Text('${logs.length}', style: context.text.titleLarge),
                ),
              ),
              Expanded(
                child: _StatTile(
                  label: 'Top feeling',
                  child: Text(
                    top ?? '-',
                    style: context.text.titleMedium,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          if (logs.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'No check-ins in this period yet.',
                  style: context.text.bodyMedium?.copyWith(
                    color: context.palette.textSecondary,
                  ),
                ),
              ),
            )
          else if (isWeek)
            MoodWeekBars(scores: values, start: start)
          else
            MoodTrendChart(values: values, start: start),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- history
  /// The most recent 7 days on which the user wrote a journal entry (not the
  /// last 7 calendar days). Each opens that day's full details.
  List<Widget> _history(
    BuildContext context,
    JournalState journal,
    DayIndex index,
  ) {
    if (journal.status == LoadStatus.loading) {
      return const [EntryListSkeleton(count: 3)];
    }
    if (journal.status == LoadStatus.error) {
      return [
        ErrorState(
          title: "Couldn't load your journal",
          message: 'Check your connection and try again.',
          onRetry: context.read<JournalCubit>().load,
        ),
      ];
    }
    final days = index.recentJournalDays(7);
    if (days.isEmpty) {
      return const [
        EmptyState(
          kind: IllustrationKind.flower,
          title: 'No journal entries yet',
          message: 'Days you write about will bloom here.',
        ),
      ];
    }
    return [
      for (final day in days)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _HistoryDayCard(
            day: day,
            mood: index.displayMood(day),
            entries: index.journalsOn(day),
            onTap: () => DayDetails.showSheet(context, day),
          ),
        ),
    ];
  }
}

class _HistoryDayCard extends StatelessWidget {
  const _HistoryDayCard({
    required this.day,
    required this.mood,
    required this.entries,
    required this.onTap,
  });

  final DateTime day;
  final Mood? mood;
  final List<JournalEntry> entries;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    final latest = entries.first;
    final preview = latest.content.trim().isEmpty
        ? latest.displayTitle
        : latest.content.trim();
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          mood == null
              ? Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: p.surfaceMuted,
                    border: Border.all(color: p.border),
                  ),
                  child: Icon(
                    Icons.edit_note_rounded,
                    size: 22,
                    color: p.textSecondary,
                  ),
                )
              : MoodFace(mood: mood!, size: 44),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _historyDate(day),
                        style: text.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: journalTint(p),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.menu_book_rounded,
                            size: 12,
                            color: journalInk(p),
                          ),
                          if (entries.length > 1) ...[
                            const SizedBox(width: 4),
                            Text('${entries.length}', style: text.labelSmall),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  mood?.label ?? 'No mood recorded',
                  style: text.bodySmall?.copyWith(color: p.plum),
                ),
                const SizedBox(height: 6),
                Text(
                  preview,
                  style: text.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 32,
          child: Align(alignment: Alignment.centerLeft, child: child),
        ),
        const SizedBox(height: 4),
        Text(label, style: context.text.labelSmall),
      ],
    );
  }
}

class _RangeToggle extends StatelessWidget {
  const _RangeToggle({required this.range, required this.onChanged});

  final _Range range;
  final ValueChanged<_Range> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget segment(String label, _Range value) {
      final selected = range == value;
      return PressableScale(
        onTap: () => onChanged(value),
        scale: 0.96,
        child: AnimatedContainer(
          duration: AppMotion.medium,
          curve: AppMotion.smooth,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? p.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Text(
            label,
            style: context.text.labelMedium?.copyWith(
              color: selected ? p.textOnPrimary : p.textSecondary,
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: p.surfaceMuted,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: p.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          segment('Week', _Range.week),
          segment('Month', _Range.month),
        ],
      ),
    );
  }
}

/// "Today · Nov 28", "Yesterday · Nov 27", or "Mon, Nov 23" (no repeat).
String _historyDate(DateTime day) {
  final relative = AppDates.relativeDay(day);
  return relative == 'Today' || relative == 'Yesterday'
      ? '$relative · ${AppDates.shortDate(day)}'
      : relative;
}
