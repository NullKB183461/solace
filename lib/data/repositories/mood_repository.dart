import '../models/mood_entry.dart';

abstract class MoodRepository {
  Future<List<MoodEntry>> getEntries();
  Future<MoodEntry> save(MoodEntry entry);
  Future<void> delete(String id);
  Future<void> clear();
}
