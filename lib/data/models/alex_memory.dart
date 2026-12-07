/// Something Alex keeps in mind about the user between chats
/// (users/{uid}/memories). Written only by the backend; the user can see,
/// correct and delete each one.
class AlexMemory {
  const AlexMemory({
    required this.id,
    required this.content,
    required this.category,
    required this.inferred,
    required this.active,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String content;

  /// Backend category key, e.g. `goal` or `habit_routine`.
  final String category;

  /// True when Alex concluded it rather than the user saying it.
  final bool inferred;

  /// False once Alex stopped using it (it changed, or the user asked Alex
  /// to forget). Still stored until deleted.
  final bool active;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Plain-language name for [category].
  String get categoryLabel => switch (category) {
    'goal' => 'Goal',
    'life_event' => 'Life event',
    'preference' => 'Preference',
    'habit_routine' => 'Habit or routine',
    'interest' => 'Interest',
    'relationship' => 'Someone in your life',
    'recurring_struggle' => 'Something you find hard',
    'project' => 'Project',
    'communication_preference' => 'How you like to talk',
    'explicit_request' => 'You asked Alex to remember',
    _ => 'About you',
  };

  AlexMemory copyWith({String? content, bool? inferred, DateTime? updatedAt}) =>
      AlexMemory(
        id: id,
        content: content ?? this.content,
        category: category,
        inferred: inferred ?? this.inferred,
        active: active,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}
