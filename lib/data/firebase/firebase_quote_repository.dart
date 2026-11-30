import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../../core/backend/backend_callable.dart';
import '../../core/constants/app_content.dart';
import '../models/daily_quote.dart';
import '../repositories/quote_repository.dart';
import 'firebase_session.dart';

/// Daily reflection quote.
///
/// Reads users/{uid}/daily_quote/current first (served from Firestore's
/// offline cache when there is no connection). Only when that quote is
/// missing or past its 24-hour expiry does it ask the backend, which holds
/// the API key and guarantees a single quote per cycle. Concurrent callers
/// share one in-flight request.
class FirebaseQuoteRepository implements QuoteRepository {
  FirebaseQuoteRepository(this._session, this._functions);

  final FirebaseSession _session;
  final FirebaseFunctions _functions;
  Future<DailyQuote>? _inFlight;

  @override
  Future<DailyQuote> getQuote() {
    return _inFlight ??= _load().whenComplete(() => _inFlight = null);
  }

  Future<DailyQuote> _load() async {
    final now = DateTime.now();
    DailyQuote? saved;
    try {
      final snap = await _session.collection('daily_quote').doc('current').get();
      saved = _fromMap(snap.data(), QuoteOrigin.current);
    } on FirebaseException {
      saved = null;
    }
    if (saved != null && saved.isValidAt(now)) return saved;

    try {
      final result = await _functions
          .backendCallable(
            'getDailyQuote',
            options: HttpsCallableOptions(timeout: const Duration(seconds: 30)),
          )
          .call<Map<String, dynamic>>();
      final fresh = _fromMap(
        Map<String, dynamic>.from(result.data),
        QuoteOrigin.current,
      );
      if (fresh != null) return fresh;
    } on FirebaseFunctionsException {
      // Fall through to the cached / built-in quote.
    } on Exception {
      // Network errors and timeouts.
    }

    if (saved != null) {
      return DailyQuote(
        quote: saved.quote,
        author: saved.author,
        origin: QuoteOrigin.stale,
        fetchedAt: saved.fetchedAt,
        expiresAt: saved.expiresAt,
      );
    }
    final quotes = AppContent.quotes;
    final day = now.difference(DateTime(now.year)).inDays;
    return DailyQuote(
      quote: quotes[day % quotes.length],
      author: '',
      origin: QuoteOrigin.fallback,
    );
  }

  static DailyQuote? _fromMap(Map<String, dynamic>? data, QuoteOrigin origin) {
    final quote = (data?['quote'] as String?)?.trim();
    if (data == null || quote == null || quote.isEmpty) return null;
    return DailyQuote(
      quote: quote,
      author: (data['author'] as String?) ?? '',
      origin: data['source'] == 'fallback' ? QuoteOrigin.fallback : origin,
      fetchedAt: readDate(data['fetchedAt']),
      expiresAt: readDate(data['expiresAt']),
    );
  }
}
