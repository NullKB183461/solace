import '../models/daily_quote.dart';

abstract class QuoteRepository {
  /// Today's quote. Never throws: falls back to the last saved quote, then to
  /// a built-in one.
  Future<DailyQuote> getQuote();
}
