import 'package:flutter/material.dart';
import 'package:solace/core/theme/app_palette.dart';
import 'package:solace/data/data.dart';

/// In-memory journal storage for tests.
class FakeJournalRepository implements JournalRepository {
  final List<JournalEntry> saved = [];

  /// Next save throws (e.g. permission denied).
  bool failSaves = false;

  /// What save reports: true = server confirmed, false = queued offline.
  bool synced = true;

  /// Deletes throw (e.g. permission denied).
  bool failDeletes = false;

  @override
  Future<List<JournalEntry>> getEntries() async => List.of(saved);

  @override
  Future<bool> save(JournalEntry entry) async {
    if (failSaves) throw StateError('save failed');
    saved
      ..removeWhere((e) => e.id == entry.id)
      ..add(entry);
    return synced;
  }

  @override
  Future<void> delete(String id) async {
    if (failDeletes) throw StateError('delete failed');
    saved.removeWhere((e) => e.id == id);
  }

  @override
  Future<void> clear() async => saved.clear();
}

JournalEntry entry({
  required String id,
  String title = 'Title',
  String content = 'Some words',
  DateTime? at,
  Mood? mood,
  String category = 'Reflection',
  List<String> tags = const [],
}) {
  final when = at ?? DateTime(2026, 12, 1, 9);
  return JournalEntry(
    id: id,
    title: title,
    content: content,
    createdAt: when,
    updatedAt: when,
    mood: mood,
    category: category,
    tags: tags,
  );
}

ThemeData testTheme([SolacePalette palette = SolacePalette.light]) =>
    ThemeData(extensions: [palette]);

/// In-memory mood storage for tests.
class FakeMoodRepository implements MoodRepository {
  final List<MoodEntry> saved = [];
  bool failSaves = false;
  bool failDeletes = false;

  @override
  Future<List<MoodEntry>> getEntries() async => List.of(saved);

  @override
  Future<MoodEntry> save(MoodEntry entry) async {
    if (failSaves) throw StateError('save failed');
    saved
      ..removeWhere((e) => e.id == entry.id)
      ..add(entry);
    return entry;
  }

  @override
  Future<void> delete(String id) async {
    if (failDeletes) throw StateError('delete failed');
    saved.removeWhere((e) => e.id == id);
  }

  @override
  Future<void> clear() async => saved.clear();
}

class FakeSettingsRepository implements SettingsRepository {
  @override
  Future<Map<String, Object?>?> load() async => null;

  @override
  Future<void> save(Map<String, Object?> values) async {}
}

/// No daily reflections, and nothing to catch up.
class FakeInsightRepository implements InsightRepository {
  @override
  Future<Map<String, DailyInsight>> getRange(
    String startKey,
    String endKey,
  ) async => {};

  @override
  Future<bool> requestCatchUp() async => false;
}
