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

  /// How many check-ins fell on each mood, in [Mood.scale] order.
  Map<Mood, int> distribution(List<MoodEntry> list) {
    final map = {for (final m in Mood.scale) m: 0};
    for (final e in list) {
      map[e.mood] = map[e.mood]! + 1;
    }
    return map;
  }
}

/// A plain-language reading of a period's check-ins, shown beside the
/// charts. Descriptive only: it never judges or diagnoses.
class MoodSummary {
  const MoodSummary({
    required this.lines,
    required this.enoughForTrend,
    required this.daysLogged,
  });

  /// One to three short sentences.
  final List<String> lines;

  /// Whether there were enough check-ins to describe a direction.
  final bool enoughForTrend;
  final int daysLogged;

  /// Check-in days needed before describing a direction.
  static const minDaysForTrend = 3;

  /// [periodName] reads after "in"/"for", e.g. "this week" or
  /// "the last 30 days".
  factory MoodSummary.of(
    MoodStats stats, {
    required DateTime start,
    required int days,
    required String periodName,
  }) {
    final first = MoodStats._day(start);
    final values = stats.dailyAverages(first, days);
    final logged = <double>[for (final v in values) ?v];
    final n = logged.length;

    if (n == 0) {
      return MoodSummary(
        lines: [
          'No check-ins $periodName yet.',
          'Whenever you check in, your patterns will appear here.',
        ],
        enoughForTrend: false,
        daysLogged: 0,
      );
    }

    final lines = <String>[
      'You checked in on $n ${n == 1 ? 'day' : 'days'} $periodName.',
    ];

    // Most frequent mood (ties are named together).
    final counts = <Mood, int>{};
    for (final v in logged) {
      final m = Mood.fromScore(v);
      counts[m] = (counts[m] ?? 0) + 1;
    }
    final top = counts.values.reduce((a, b) => a > b ? a : b);
    final common = [
      for (final m in Mood.scale.reversed)
        if (counts[m] == top) m,
    ];
    if (n == 1) {
      lines.add('That day felt ${common.first.label.toLowerCase()}.');
    } else if (common.length == 1) {
      lines.add('Most often you felt ${common.first.label.toLowerCase()}.');
    } else if (common.length == 2) {
      lines.add(
        'Your days were split between ${common[0].label.toLowerCase()} '
        'and ${common[1].label.toLowerCase()}.',
      );
    } else {
      lines.add('Your days held a mix of moods.');
    }

    if (n < minDaysForTrend) {
      lines.add(
        'A trend needs at least $minDaysForTrend check-ins, so there is '
        'not enough to show one yet.',
      );
      return MoodSummary(lines: lines, enoughForTrend: false, daysLogged: n);
    }

    // Earlier half vs later half of the logged days.
    final half = n ~/ 2;
    double avg(Iterable<double> xs) => xs.reduce((a, b) => a + b) / xs.length;
    final earlier = avg(logged.take(half));
    final later = avg(logged.skip(n - half));
    final shift = later - earlier;
    if (shift >= 0.75) {
      lines.add(
        'Your later check-ins have felt lighter than the earlier ones.',
      );
    } else if (shift <= -0.75) {
      lines.add(
        'Your later check-ins have felt heavier than the earlier ones. '
        'Go gently with yourself.',
      );
    } else {
      lines.add('Your mood has been fairly steady.');
    }
    return MoodSummary(lines: lines, enoughForTrend: true, daysLogged: n);
  }
}
