import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/core.dart';
import '../../../../shared/shared.dart';
import '../../../journal/cubit/journal_cubit.dart';
import '../../cubit/insight_cubit.dart';
import '../../cubit/mood_cubit.dart';
import '../widgets/day_details.dart';
import '../widgets/day_index.dart';
import '../widgets/mood_calendar.dart';

/// Mood > Calendar: a month at a glance; tap a day for its details.
class MoodCalendarScreen extends StatefulWidget {
  const MoodCalendarScreen({super.key});

  @override
  State<MoodCalendarScreen> createState() => _MoodCalendarScreenState();
}

class _MoodCalendarScreenState extends State<MoodCalendarScreen> {
  /// Month shown, and the day whose details sheet is open (highlighted
  /// while the sheet is showing).
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _selected;

  @override
  void initState() {
    super.initState();
    // Daily analyses load a month at a time (cached in InsightCubit).
    context.read<InsightCubit>().loadMonth(_month);
  }

  void _changeMonth(DateTime month) {
    Haptics.light();
    setState(() {
      _month = DateTime(month.year, month.month);
      _selected = null;
    });
    context.read<InsightCubit>().loadMonth(_month);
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
    final index = DayIndex(
      moods: context.watch<MoodCubit>().state.entries,
      journals: context.watch<JournalCubit>().state.entries,
    );
    return ScreenScaffold(
      title: 'Calendar',
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screen,
          8,
          AppSpacing.screen,
          AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          MoodCalendar(
            month: _month,
            index: index,
            selected: _selected,
            onSelect: _select,
            onMonthChanged: _changeMonth,
          ),
          const SizedBox(height: 12),
          Text(
            'Tap a day to see its mood, reflection and journal.',
            style: context.text.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
