import '../models/daily_insight.dart';

/// Daily analyses for the signed-in user.
abstract class InsightRepository {
  /// Analyses whose date is within [startKey]..[endKey] (inclusive,
  /// `YYYY-MM-DD`), keyed by date.
  Future<Map<String, DailyInsight>> getRange(String startKey, String endKey);

  /// Asks the backend to catch up any overdue daily analysis (for example
  /// when a scheduled run was missed). Returns true if one was due and is
  /// now being prepared. Never throws.
  Future<bool> requestCatchUp();
}
