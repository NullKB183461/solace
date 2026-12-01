import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import '../../core/backend/backend_callable.dart';
import '../models/daily_insight.dart';
import '../repositories/insight_repository.dart';
import 'firebase_session.dart';

/// users/{uid}/daily_analyses/{YYYY-MM-DD} (written by the backend).
class FirestoreInsightRepository implements InsightRepository {
  FirestoreInsightRepository(this._session, this._functions);
  final FirebaseSession _session;
  final FirebaseFunctions _functions;

  @override
  Future<bool> requestCatchUp() async {
    try {
      final result = await _functions
          .backendCallable(
            'syncMyAnalysis',
            options: HttpsCallableOptions(timeout: const Duration(seconds: 20)),
          )
          .call<Map<String, dynamic>>();
      return result.data['due'] == true;
    } catch (e) {
      // Not user-facing (the scheduler still runs), but never silent.
      debugPrint('Daily reflection catch-up request failed: $e');
      return false;
    }
  }

  @override
  Future<Map<String, DailyInsight>> getRange(
    String startKey,
    String endKey,
  ) async {
    final snap = await _session
        .collection('daily_analyses')
        .where('date', isGreaterThanOrEqualTo: startKey)
        .where('date', isLessThanOrEqualTo: endKey)
        .get();
    final out = <String, DailyInsight>{};
    for (final d in snap.docs) {
      final data = d.data();
      final key = (data['date'] as String?) ?? d.id;
      final analysis = data['analysis'];
      String? overview;
      var themes = const <String>[];
      if (analysis is Map) {
        overview = analysis['overview'] as String?;
        final rawThemes = analysis['themes'];
        if (rawThemes is List) {
          themes = [
            for (final t in rawThemes)
              if (t is Map && t['theme'] is String) t['theme'] as String,
          ];
        }
      }
      out[key] = DailyInsight(
        dateKey: key,
        status: (data['status'] as String?) ?? 'pending',
        overview: overview,
        themes: themes,
      );
    }
    return out;
  }
}
