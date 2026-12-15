import 'package:flutter/material.dart';

import '../../../../core/core.dart';
import '../../../../shared/shared.dart';
import '../widgets/today_check_in.dart';

/// Mood > Today: the one-tap check-in.
class MoodTodayScreen extends StatelessWidget {
  const MoodTodayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ScreenScaffold(
      title: 'Today',
      subtitle: AppDates.fullDate(DateTime.now()),
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screen,
          8,
          AppSpacing.screen,
          AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
        ),
        children: const [
          SoftCard(padding: EdgeInsets.all(20), child: TodayCheckIn()),
        ],
      ),
    );
  }
}
