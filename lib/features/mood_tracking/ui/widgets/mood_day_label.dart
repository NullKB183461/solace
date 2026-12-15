import '../../../../core/core.dart';

/// "Today · Nov 28", "Yesterday · Nov 27", or "Mon, Nov 23" (no repeat).
String moodDayLabel(DateTime day) {
  final relative = AppDates.relativeDay(day);
  return relative == 'Today' || relative == 'Yesterday'
      ? '$relative · ${AppDates.shortDate(day)}'
      : relative;
}
