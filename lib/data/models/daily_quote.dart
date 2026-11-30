/// Where the quote on screen came from.
enum QuoteOrigin {
  /// Today's quote, fetched for this 24-hour cycle.
  current,

  /// The last saved quote, shown because a refresh was not possible (offline).
  stale,

  /// A built-in quote, shown when nothing could be loaded at all.
  fallback,
}

class DailyQuote {
  const DailyQuote({
    required this.quote,
    required this.author,
    required this.origin,
    this.fetchedAt,
    this.expiresAt,
  });

  final String quote;
  final String author;
  final QuoteOrigin origin;
  final DateTime? fetchedAt;
  final DateTime? expiresAt;

  bool get hasAuthor => author.trim().isNotEmpty && author != 'Unknown';

  bool isValidAt(DateTime now) =>
      expiresAt != null && expiresAt!.isAfter(now);
}
