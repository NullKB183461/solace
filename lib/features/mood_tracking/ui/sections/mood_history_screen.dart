import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/core.dart';
import '../../../../data/data.dart';
import '../../../../shared/shared.dart';
import '../../../journal/cubit/journal_cubit.dart';
import '../../../settings/cubit/settings_cubit.dart';
import '../../cubit/mood_cubit.dart';
import '../widgets/day_details.dart';
import '../widgets/day_index.dart';
import '../widgets/mood_calendar.dart' show journalInk, journalTint;
import '../widgets/mood_day_label.dart';

/// Mood > History: recent days, each opening its full details.
class MoodHistoryScreen extends StatelessWidget {
  const MoodHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final journal = context.watch<JournalCubit>().state;
    final index = DayIndex(
      moods: context.watch<MoodCubit>().state.entries,
      journals: journal.entries,
    );
    return ScreenScaffold(
      title: 'History',
      subtitle: 'Your 7 most recent days',
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screen,
          8,
          AppSpacing.screen,
          AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
        ),
        children: _days(context, journal, index),
      ),
    );
  }

  /// The 7 most recent days with a check-in or journal entry (not the last 7
  /// calendar days). Each opens that day's full details.
  List<Widget> _days(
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
      moodDayLabel(day),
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
                          moodDayLabel(day),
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
