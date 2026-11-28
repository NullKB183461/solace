import '../../../data/data.dart';

/// Pure calculations over mood logs (no Flutter), so they are easy to test.
class MoodStats {
  const MoodStats(this.entries);

  final List<MoodEntry> entries;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  MoodEntry? todayEntry([DateTime? now]) {
    final today = _day(now ?? DateTime.now());
    for (final e in entries) {
      if (_day(e.date) == today) return e;
    }
    return null;
  }

  List<MoodEntry> between(DateTime start, DateTime endExclusive) => entries
      .where((e) => !e.date.isBefore(start) && e.date.isBefore(endExclusive))
      .toList();

  double? average(List<MoodEntry> list) {
    if (list.isEmpty) return null;
    return list.fold<int>(0, (sum, e) => sum + e.mood.score) / list.length;
  }

  /// Average score for each of [days] days starting at [start]; null = no log.
  List<double?> dailyAverages(DateTime start, int days) {
    final first = _day(start);
    return List.generate(days, (i) {
      final day = first.add(Duration(days: i));
      return average(entries.where((e) => _day(e.date) == day).toList());
    });
  }

  String? topEmotion(List<MoodEntry> list) {
    final counts = <String, int>{};
    for (final e in list) {
      for (final emotion in e.emotions) {
        counts[emotion] = (counts[emotion] ?? 0) + 1;
      }
    }
    if (counts.isEmpty) return null;
    return counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }

  Map<Mood, int> distribution(List<MoodEntry> list) {
    final map = {for (final m in Mood.values) m: 0};
    for (final e in list) {
      map[e.mood] = map[e.mood]! + 1;
    }
    return map;
  }
}
