import 'package:intl/intl.dart';

class AppDates {
  static String greeting(DateTime now) {
    final h = now.hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    if (h < 22) return 'Good evening';
    return 'Good night';
  }

  static String fullDate(DateTime d) => DateFormat('EEEE, MMMM d').format(d);
  static String shortDate(DateTime d) => DateFormat('MMM d').format(d);
  static String longDate(DateTime d) => DateFormat('MMMM d, y').format(d);
  static String time(DateTime d) => DateFormat('h:mm a').format(d);
  static String monthYear(DateTime d) => DateFormat('MMMM yyyy').format(d);
  static String month(DateTime d) => DateFormat('MMMM').format(d);
  static String monthShort(DateTime d) => DateFormat('MMM').format(d);
  static String weekday(DateTime d) => DateFormat('EEEE').format(d);
  static String weekdayShort(DateTime d) => DateFormat('EEE').format(d);

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Monday of the week containing [d].
  static DateTime startOfWeek(DateTime d) =>
      dateOnly(d).subtract(Duration(days: d.weekday - 1));

  static String initial(DateTime d) =>
      const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][d.weekday - 1];

  /// "Today", "Yesterday", or a short date.
  static String relativeDay(DateTime d, {DateTime? now}) {
    final today = dateOnly(now ?? DateTime.now());
    final diff = today.difference(dateOnly(d)).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return DateFormat('EEE, MMM d').format(d);
  }
}
