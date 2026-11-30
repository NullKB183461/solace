/// One day's emotional analysis, produced by the backend each night
/// (users/{uid}/daily_analyses/{YYYY-MM-DD}). Read-only in the app.
class DailyInsight {
  const DailyInsight({
    required this.dateKey,
    required this.status,
    this.overview,
    this.themes = const [],
  });

  /// Local calendar day, `YYYY-MM-DD`.
  final String dateKey;

  /// completed, no_activity, processing, pending or failed.
  final String status;
  final String? overview;
  final List<String> themes;

  bool get isReady =>
      status == 'completed' && (overview?.trim().isNotEmpty ?? false);

  static String keyFor(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';
}
