import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/core.dart';
import '../../../../data/data.dart';
import '../../../../shared/shared.dart';
import '../../../mood_tracking/cubit/mood_cubit.dart';
import '../../../mood_tracking/ui/widgets/mood_charts.dart';
import '../../../shell/nav_cubit.dart';

/// Today's mood (or a quick check-in) with a mini view of the week.
class MoodSummaryCard extends StatelessWidget {
  const MoodSummaryCard({super.key, required this.mood});

  final MoodState mood;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    final today = mood.today;
    final start = AppDates.startOfWeek(DateTime.now());
    final week = mood.stats.dailyAverages(start, 7);

    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: 'Mood today',
            actionLabel: 'Details',
            onAction: () => context.read<NavCubit>().goTo(NavCubit.mood),
          ),
          const SizedBox(height: 14),
          if (today != null)
            Row(
              children: [
                MoodFace(mood: today.mood, size: 60),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Feeling ${today.mood.label.toLowerCase()}',
                        style: text.titleLarge,
                      ),
                      Text(
                        today.mood.blurb,
                        style: text.bodyMedium?.copyWith(
                          color: p.textSecondary,
                        ),
                      ),
                      if (today.emotions.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final e in today.emotions)
                              TagChip(label: e, small: true),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            )
          else ...[
            Text(
              'How are you feeling right now?',
              style: text.bodyMedium?.copyWith(color: p.textSecondary),
            ),
            const SizedBox(height: 14),
            MoodSelector(
              compact: true,
              selected: null,
              onChanged: (m) {
                context.read<MoodCubit>().logToday(m);
                Haptics.success();
                AppSnack.show(
                  context,
                  'Mood saved: ${m.label}',
                  kind: SnackKind.success,
                );
              },
            ),
          ],
          const SizedBox(height: 18),
          Text(
            'THIS WEEK',
            style: text.labelSmall?.copyWith(letterSpacing: 1.2),
          ),
          const SizedBox(height: 10),
          MoodWeekBars(scores: week, start: start, compact: true),
        ],
      ),
    );
  }
}
