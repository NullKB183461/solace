/// One day's emotional analysis, produced by the backend each night
/// (users/{uid}/daily_analyses/{YYYY-MM-DD}). Read-only in the app.
class DailyInsight {
  const DailyInsight({
    required this.dateKey,
    required this.status,
    this.overview,
    this.reflection = const [],
    this.themes = const [],
    this.willRetry = true,
  });

  /// Local calendar day, `YYYY-MM-DD`.
  final String dateKey;

  /// completed, no_activity, processing, pending or failed.
  final String status;

  /// The backend's private summary of the day, written about the person.
  /// Shown only for reflections prepared before [reflection] existed.
  final String? overview;

  /// The Daily Reflection, written to the person: its parts in reading
  /// order (assessment, patterns, interpretation, insight, guidance),
  /// leaving out any the day had too little evidence for.
  final List<String> reflection;

  final List<String> themes;

  /// For a failed day: whether the backend will try it again. False once
  /// it has given up.
  final bool willRetry;

  /// What the Mood section shows, one paragraph per item.
  List<String> get paragraphs {
    if (reflection.isNotEmpty) return reflection;
    final text = overview?.trim() ?? '';
    return text.isEmpty ? const [] : [text];
  }

  bool get isReady => status == 'completed' && paragraphs.isNotEmpty;

  /// Reads a daily_analyses document ([id] is its `YYYY-MM-DD`).
  factory DailyInsight.fromDoc(String id, Map<String, dynamic> data) {
    final analysis = data['analysis'];
    String? overview;
    var reflection = const <String>[];
    var themes = const <String>[];
    if (analysis is Map) {
      final o = analysis['overview'];
      if (o is String) overview = o;
      final r = analysis['reflection'];
      if (r is Map) {
        reflection = [
          for (final part in reflectionParts)
            if (r[part] is String && (r[part] as String).trim().isNotEmpty)
              (r[part] as String).trim(),
        ];
      }
      final rawThemes = analysis['themes'];
      if (rawThemes is List) {
        themes = [
          for (final t in rawThemes)
            if (t is Map && t['theme'] is String) t['theme'] as String,
        ];
      }
    }
    return DailyInsight(
      dateKey: (data['date'] as String?) ?? id,
      status: (data['status'] as String?) ?? 'pending',
      overview: overview,
      reflection: reflection,
      themes: themes,
      willRetry: data['willRetry'] != false,
    );
  }

  /// The reflection's parts in reading order (as the backend names them).
  static const reflectionParts = [
    'assessment',
    'patterns',
    'interpretation',
    'insight',
    'guidance',
  ];

  static String keyFor(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';
}
