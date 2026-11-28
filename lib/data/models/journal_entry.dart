import 'mood.dart';

class JournalEntry {
  const JournalEntry({
    required this.id,
    required this.title,
    required this.content,
    required this.createdAt,
    required this.updatedAt,
    this.mood,
    this.category = 'Reflection',
    this.tags = const [],
  });

  final String id;
  final String title;
  final String content;
  final DateTime createdAt;
  final DateTime updatedAt;
  final Mood? mood;
  final String category;
  final List<String> tags;

  int get wordCount {
    final trimmed = content.trim();
    return trimmed.isEmpty ? 0 : trimmed.split(RegExp(r'\s+')).length;
  }

  String get displayTitle =>
      title.trim().isEmpty ? 'Untitled entry' : title.trim();

  JournalEntry copyWith({
    String? title,
    String? content,
    DateTime? createdAt,
    DateTime? updatedAt,
    Mood? mood,
    bool clearMood = false,
    String? category,
    List<String>? tags,
  }) {
    return JournalEntry(
      id: id,
      title: title ?? this.title,
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      mood: clearMood ? null : (mood ?? this.mood),
      category: category ?? this.category,
      tags: tags ?? this.tags,
    );
  }
}
