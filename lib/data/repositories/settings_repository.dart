/// Persists the signed-in user's preferences.
abstract class SettingsRepository {
  Future<Map<String, Object?>?> load();
  Future<void> save(Map<String, Object?> values);
}

/// Exports and deletes the user's data as a whole.
abstract class AccountDataService {
  /// Journals, moods, conversations, memories, analyses and the daily quote
  /// (the account, profile and settings stay). Needs a recent password
  /// check.
  Future<void> deleteAllContent();

  /// Everything stored for the signed-in user, read from the server (not
  /// this device's cache) so it is complete: profile, settings, journals,
  /// moods, conversations with their messages, memories and daily
  /// reflections. Throws [ExportException] when offline.
  Future<Map<String, Object?>> exportAll();
}

class ExportException implements Exception {
  const ExportException(this.message);
  final String message;

  @override
  String toString() => message;
}
