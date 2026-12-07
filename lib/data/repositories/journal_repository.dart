import '../models/journal_entry.dart';

abstract class JournalRepository {
  Future<List<JournalEntry>> getEntries();

  /// Creates the entry, or updates it when the id already exists.
  ///
  /// Returns true when the server confirmed it, false when it is stored on
  /// this device and will sync once the connection is back.
  Future<bool> save(JournalEntry entry);
  Future<void> delete(String id);
  Future<void> clear();
}
