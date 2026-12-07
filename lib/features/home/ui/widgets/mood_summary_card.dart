import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/core.dart';
import '../../../../shared/shared.dart';
import '../../../mood_tracking/cubit/mood_cubit.dart';
import '../../../mood_tracking/ui/widgets/mood_charts.dart';
import '../../../mood_tracking/ui/widgets/today_check_in.dart';
import '../../../shell/nav_cubit.dart';

/// Today's mood (or a quick check-in) with a mini view of the week.
class MoodSummaryCard extends StatelessWidget {
  const MoodSummaryCard({super.key, required this.mood});

  final MoodState mood;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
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
          const TodayCheckIn(compact: true),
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
