import '../models/journal_entry.dart';

abstract class JournalRepository {
  Future<List<JournalEntry>> getEntries();

  /// Creates the entry, or updates it when the id already exists.
  Future<JournalEntry> save(JournalEntry entry);
  Future<void> delete(String id);
  Future<void> clear();
}
