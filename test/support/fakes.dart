import 'dart:async';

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

  /// While set, deletes wait for it (a slow or offline server).
  Completer<void>? deleteGate;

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
    await deleteGate?.future;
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

/// Daily reflections from [insights] (none by default); nothing to catch up.
class FakeInsightRepository implements InsightRepository {
  FakeInsightRepository([this.insights = const []]);

  final List<DailyInsight> insights;

  @override
  Future<Map<String, DailyInsight>> getRange(
    String startKey,
    String endKey,
  ) async => {
    for (final i in insights)
      if (i.dateKey.compareTo(startKey) >= 0 &&
          i.dateKey.compareTo(endKey) <= 0)
        i.dateKey: i,
  };

  @override
  Future<bool> requestCatchUp() async => false;
}

AlexMemory memory(
  String id,
  String content, {
  bool inferred = false,
  bool active = true,
}) => AlexMemory(
  id: id,
  content: content,
  category: 'goal',
  inferred: inferred,
  active: active,
  createdAt: DateTime(2026, 11, 20, 9),
  updatedAt: DateTime(2026, 11, 20, 9),
);

/// Memories as the backend would hold them.
class FakeMemoryRepository implements MemoryRepository {
  FakeMemoryRepository(List<AlexMemory> memories) : stored = [...memories];

  final List<AlexMemory> stored;

  /// Loads come from this phone's saved copy.
  bool offline = false;

  /// The saved copy still has memories deleted on the server.
  List<AlexMemory> staleCopy = const [];

  /// Changes fail with this message.
  String? failWith;

  @override
  Future<MemoryLoad> load() async =>
      MemoryLoad([...stored, ...staleCopy], offline: offline);

  @override
  Future<void> correct(String id, String content) async {
    if (failWith != null) throw MemoryException(failWith!);
    final i = stored.indexWhere((m) => m.id == id);
    stored[i] = stored[i].copyWith(content: content, inferred: false);
  }

  @override
  Future<void> delete(String id) async {
    if (failWith != null) throw MemoryException(failWith!);
    stored.removeWhere((m) => m.id == id);
  }
}

/// No saved conversations; messages exist only in the cubit.
class FakeChatRepository implements ChatRepository {
  var _n = 0;

  @override
  Stream<List<ChatSession>> watchSessions({int limit = 60}) =>
      Stream.value(const []);

  @override
  Future<MessagePage> getMessages(
    String conversationId, {
    int? beforeIndex,
    int limit = 30,
  }) async => const MessagePage(messages: [], hasMore: false);

  @override
  Future<void> setMode(String conversationId, AlexMode mode) async {}

  @override
  Future<void> rename(String conversationId, String title) async {}

  @override
  Future<void> deleteSession(String conversationId) async {}

  @override
  String newConversationId() => 'conv${_n++}';
}

/// Alex, offline: every message fails to send.
class OfflineAlex implements AiChatService {
  @override
  Future<AlexReply> send({
    required String conversationId,
    required String clientMessageId,
    required String text,
    required AlexMode mode,
  }) async => throw const AiServiceException(
    "Couldn't reach Alex. Check your connection and try again.",
    offline: true,
  );
}
