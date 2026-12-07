import '../../../../core/core.dart';
import '../../../../data/data.dart';

/// Per-day lookups over mood check-ins and journal entries.
class DayIndex {
  DayIndex({
    required List<MoodEntry> moods,
    required List<JournalEntry> journals,
  }) {
    for (final m in moods) {
      final day = AppDates.dateOnly(m.date);
      final current = _moods[day];
      // Keep the latest check-in of the day.
      if (current == null || m.date.isAfter(current.date)) _moods[day] = m;
    }
    for (final j in journals) {
      _journals.putIfAbsent(AppDates.dateOnly(j.createdAt), () => []).add(j);
    }
    for (final list in _journals.values) {
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
  }

  final Map<DateTime, MoodEntry> _moods = {};
  final Map<DateTime, List<JournalEntry>> _journals = {};

  MoodEntry? moodOn(DateTime day) => _moods[AppDates.dateOnly(day)];

  /// Newest first.
  List<JournalEntry> journalsOn(DateTime day) =>
      _journals[AppDates.dateOnly(day)] ?? const [];

  bool hasJournal(DateTime day) => journalsOn(day).isNotEmpty;

  /// Whether anything was recorded on [day] (a journal entry or check-in).
  bool hasActivity(DateTime day) => hasJournal(day) || moodOn(day) != null;

  /// The day's mood: the check-in if there is one, else the mood tagged on
  /// that day's most recent journal entry.
  Mood? displayMood(DateTime day) {
    final check = moodOn(day);
    if (check != null) return check.mood;
    for (final j in journalsOn(day)) {
      if (j.mood != null) return j.mood;
    }
    return null;
  }

  /// The [count] most recent days that have at least one journal entry.
  List<DateTime> recentJournalDays([int count = 7]) {
    final days = _journals.keys.toList()..sort((a, b) => b.compareTo(a));
    return days.take(count).toList();
  }

  /// The [count] most recent days with a check-in or a journal entry.
  List<DateTime> recentDays([int count = 7]) {
    final days = {..._journals.keys, ..._moods.keys}.toList()
      ..sort((a, b) => b.compareTo(a));
    return days.take(count).toList();
  }
}
