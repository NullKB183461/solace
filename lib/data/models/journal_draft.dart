import 'mood.dart';

/// Unsaved journal writing kept on this device until it is saved or
/// discarded. [key] is the entry id when editing, or [newEntryKey] for a
/// new entry.
class JournalDraft {
  const JournalDraft({
    required this.key,
    required this.title,
    required this.content,
    required this.createdAt,
    required this.savedAt,
    this.mood,
    this.category,
    this.tags = const [],
    this.prompt,
  });

  static const newEntryKey = 'new';

  final String key;
  final String title;
  final String content;

  /// The entry's date (what it will be saved with).
  final DateTime createdAt;

  /// When this draft was last written to the device.
  final DateTime savedAt;
  final Mood? mood;
  final String? category;
  final List<String> tags;
  final String? prompt;

  bool get isNewEntry => key == newEntryKey;

  /// Worth keeping: there is some writing in it.
  bool get hasWriting => title.trim().isNotEmpty || content.trim().isNotEmpty;

  String get displayTitle =>
      title.trim().isEmpty ? 'Untitled draft' : title.trim();

  Map<String, Object?> toJson() => {
    'key': key,
    'title': title,
    'content': content,
    'createdAt': createdAt.toIso8601String(),
    'savedAt': savedAt.toIso8601String(),
    'mood': mood?.name,
    'category': category,
    'tags': tags,
    'prompt': prompt,
  };

  /// Null when the stored value is not a readable draft.
  static JournalDraft? fromJson(Map<String, Object?> json) {
    final key = json['key'];
    final created = DateTime.tryParse('${json['createdAt']}');
    final saved = DateTime.tryParse('${json['savedAt']}');
    if (key is! String || created == null || saved == null) return null;
    Mood? mood;
    for (final m in Mood.values) {
      if (m.name == json['mood']) mood = m;
    }
    return JournalDraft(
      key: key,
      title: json['title'] is String ? json['title'] as String : '',
      content: json['content'] is String ? json['content'] as String : '',
      createdAt: created,
      savedAt: saved,
      mood: mood,
      category: json['category'] is String ? json['category'] as String : null,
      tags: (json['tags'] as List?)?.whereType<String>().toList() ?? const [],
      prompt: json['prompt'] is String ? json['prompt'] as String : null,
    );
  }
}
