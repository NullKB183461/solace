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
      final insight = DailyInsight.fromDoc(d.id, d.data());
      out[insight.dateKey] = insight;
    }
    return out;
  }
}
