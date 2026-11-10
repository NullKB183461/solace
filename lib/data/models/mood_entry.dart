import 'mood.dart';

class MoodEntry {
  const MoodEntry({
    required this.id,
    required this.mood,
    required this.date,
    this.emotions = const [],
    this.note = '',
  });

  final String id;
  final Mood mood;
  final DateTime date;
  final List<String> emotions;
  final String note;

  MoodEntry copyWith({
    Mood? mood,
    List<String>? emotions,
    String? note,
    DateTime? date,
  }) {
    return MoodEntry(
      id: id,
      mood: mood ?? this.mood,
      date: date ?? this.date,
      emotions: emotions ?? this.emotions,
      note: note ?? this.note,
    );
  }
}
