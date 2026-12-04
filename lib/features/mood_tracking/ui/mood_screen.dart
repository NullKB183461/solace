import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../../shared/shared.dart';
import '../../settings/cubit/settings_cubit.dart';
import '../../journal/cubit/journal_cubit.dart';
import '../cubit/insight_cubit.dart';
import '../cubit/mood_cubit.dart';
import '../cubit/mood_stats.dart';
import 'widgets/day_details.dart';
import 'widgets/day_index.dart';
import 'widgets/mood_calendar.dart';
import 'widgets/mood_charts.dart';
import 'widgets/today_check_in.dart';

enum _Range { week, month }

class MoodScreen extends StatefulWidget {
  const MoodScreen({super.key});

  @override
  State<MoodScreen> createState() => _MoodScreenState();
}

class _MoodScreenState extends State<MoodScreen> {
  _Range _range = _Range.week;

  /// Month shown in the calendar, and the day whose details sheet is open
  /// (highlighted in the calendar while the sheet is showing).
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

  /// Opens the same day-details sheet as a History card.
  Future<void> _select(DateTime day) async {
    Haptics.light();
    setState(() => _selected = day);
    await DayDetails.showSheet(context, day);
    if (mounted) setState(() => _selected = null);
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
                      const SizedBox(height: 4),
                      const SoftCard(
                        padding: EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SectionHeader(title: 'Today'),
                            SizedBox(height: 12),
                            TodayCheckIn(),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      MoodCalendar(
                        month: _month,
                        index: index,
                        selected: _selected,
                        onSelect: _select,
                        onMonthChanged: _changeMonth,
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Center(
                          child: Text(
                            'Tap a day to see its mood, reflection and journal.',
                            style: context.text.bodySmall,
                            textAlign: TextAlign.center,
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
                        'Your 7 most recent days with a check-in or journal entry',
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
    final summary = MoodSummary.of(
      stats,
      start: start,
      days: days,
      periodName: isWeek ? 'this week' : 'in the last 30 days',
    );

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
          const SizedBox(height: 16),
          _SummaryText(summary: summary),
          if (logs.isNotEmpty) ...[
            const SizedBox(height: 20),
            if (isWeek)
              MoodWeekBars(scores: values, start: start)
            else
              MoodTrendChart(values: values, start: start),
            const SizedBox(height: 20),
            _MoodMix(counts: stats.distribution(logs)),
          ],
          const SizedBox(height: 14),
          Text(
            "Based only on what you've logged. A reflection, not a diagnosis.",
            style: context.text.bodySmall?.copyWith(
              fontStyle: FontStyle.italic,
            ),
          ),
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
    final days = index.recentDays(7);
    if (days.isEmpty) {
      return const [
        EmptyState(
          kind: IllustrationKind.flower,
          title: 'Nothing here yet',
          message: 'Days you check in or write about will bloom here.',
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
            checkIn: index.moodOn(day),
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
    required this.checkIn,
    required this.entries,
    required this.onTap,
  });

  final DateTime day;
  final Mood? mood;
  final MoodEntry? checkIn;

  /// Newest first; may be empty on a day with only a check-in.
  final List<JournalEntry> entries;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    final latest = entries.isEmpty ? null : entries.first;
    // "Hide entry previews": titles only, no journal text, notes or feelings.
    final hide = context.select((SettingsCubit c) => c.state.hidePreviews);
    final note = hide ? '' : checkIn?.note.trim() ?? '';
    final feelings = hide
        ? const <String>[]
        : checkIn?.emotions ?? const <String>[];
    final preview = latest != null
        ? (hide || latest.content.trim().isEmpty
              ? latest.displayTitle
              : latest.content.trim())
        : hide && checkIn != null
        ? 'Checked in'
        : note.isNotEmpty
        ? note
        : feelings.isNotEmpty
        ? feelings.join(', ')
        : 'Checked in, no journal entry';
    final semantics = [
      _historyDate(day),
      mood == null ? 'no mood recorded' : 'mood ${mood!.label}',
      entries.isEmpty
          ? 'no journal entry'
          : '${entries.length} journal ${entries.length == 1 ? 'entry' : 'entries'}',
    ].join(', ');
    return Semantics(
      button: true,
      label: semantics,
      hint: 'Open this day',
      excludeSemantics: true,
      onTap: onTap,
      child: SoftCard(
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
                      if (entries.isNotEmpty)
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
                                Text(
                                  '${entries.length}',
                                  style: text.labelSmall,
                                ),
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
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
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
      return Semantics(
        button: true,
        selected: selected,
        label: value == _Range.week ? 'This week' : 'Last 30 days',
        excludeSemantics: true,
        onTap: () => onChanged(value),
        child: PressableScale(
          onTap: () => onChanged(value),
          scale: 0.96,
          child: AnimatedContainer(
            duration: AppMotion.medium,
            curve: AppMotion.smooth,
            constraints: const BoxConstraints(minHeight: 42),
            alignment: Alignment.center,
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
          segment('30 days', _Range.month),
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

class _SummaryText extends StatelessWidget {
  const _SummaryText({required this.summary});

  final MoodSummary summary;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: p.accent.withValues(alpha: p.isDark ? 0.14 : 0.22),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Text(
          summary.lines.join(' '),
          style: context.text.bodyMedium?.copyWith(height: 1.45),
        ),
      ),
    );
  }
}

/// How many days fell on each mood: face, label and count, so it reads
/// without relying on colour.
class _MoodMix extends StatelessWidget {
  const _MoodMix({required this.counts});

  final Map<Mood, int> counts;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('MOOD MIX', style: text.labelSmall?.copyWith(letterSpacing: 1.2)),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final m in Mood.scale)
              Expanded(
                child: Semantics(
                  label:
                      '${m.label}: ${counts[m] ?? 0} ${(counts[m] ?? 0) == 1 ? 'day' : 'days'}',
                  excludeSemantics: true,
                  child: Opacity(
                    opacity: (counts[m] ?? 0) == 0 ? 0.45 : 1,
                    child: Column(
                      children: [
                        MoodFace(mood: m, size: 30),
                        const SizedBox(height: 4),
                        Text(
                          '${counts[m] ?? 0}',
                          style: text.titleSmall?.copyWith(
                            color: p.textPrimary,
                          ),
                        ),
                        Text(
                          m.label,
                          style: text.labelSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
