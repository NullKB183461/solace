/// Persists the signed-in user's preferences.
abstract class SettingsRepository {
  Future<Map<String, Object?>?> load();
  Future<void> save(Map<String, Object?> values);
}

/// Deletes user data that only the backend may remove.
abstract class AccountDataService {
  /// Journals, moods, conversations, memories, analyses and the daily quote.
  Future<void> deleteAllContent();
}
