import '../models/daily_insight.dart';

/// Daily analyses for the signed-in user.
abstract class InsightRepository {
  /// Analyses whose date is within [startKey]..[endKey] (inclusive,
  /// `YYYY-MM-DD`), keyed by date.
  Future<Map<String, DailyInsight>> getRange(String startKey, String endKey);
}
