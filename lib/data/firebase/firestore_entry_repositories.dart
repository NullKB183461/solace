import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/journal_entry.dart';
import '../models/mood.dart';
import '../models/mood_entry.dart';
import '../repositories/journal_repository.dart';
import '../repositories/mood_repository.dart';
import 'firebase_session.dart';

Mood? _moodFrom(Object? value) {
  for (final m in Mood.values) {
    if (m.name == value) return m;
  }
  return null;
}

/// users/{uid}/journals/{entryId}
class FirestoreJournalRepository implements JournalRepository {
  FirestoreJournalRepository(this._session);
  final FirebaseSession _session;

  CollectionReference<Map<String, dynamic>> get _col =>
      _session.collection('journals');

  @override
  Future<List<JournalEntry>> getEntries() async {
    final snap = await _col.orderBy('createdAt', descending: true).get();
    return snap.docs.map(_fromDoc).whereType<JournalEntry>().toList();
  }

  @override
  Future<JournalEntry> save(JournalEntry entry) async {
    await FirebaseSession.commit(
      _col.doc(entry.id).set({
        'title': entry.title,
        'content': entry.content,
        'mood': entry.mood?.name,
        'category': entry.category,
        'tags': entry.tags,
        'createdAt': Timestamp.fromDate(entry.createdAt),
        'updatedAt': Timestamp.fromDate(entry.updatedAt),
      }),
    );
    return entry;
  }

  @override
  Future<void> delete(String id) =>
      FirebaseSession.commit(_col.doc(id).delete());

  @override
  Future<void> clear() async {
    final snap = await _col.get();
    final batch = _session.db.batch();
    for (final d in snap.docs) {
      batch.delete(d.reference);
    }
    await FirebaseSession.commit(batch.commit());
  }

  static JournalEntry? _fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data();
    if (data == null) return null;
    final created = readDate(data['createdAt']) ?? DateTime.now();
    return JournalEntry(
      id: d.id,
      title: (data['title'] as String?) ?? '',
      content: (data['content'] as String?) ?? '',
      createdAt: created,
      updatedAt: readDate(data['updatedAt']) ?? created,
      mood: _moodFrom(data['mood']),
      category: (data['category'] as String?) ?? 'Reflection',
      tags: (data['tags'] as List?)?.whereType<String>().toList() ?? const [],
    );
  }
}

/// users/{uid}/moods/{moodId}
class FirestoreMoodRepository implements MoodRepository {
  FirestoreMoodRepository(this._session);
  final FirebaseSession _session;

  CollectionReference<Map<String, dynamic>> get _col =>
      _session.collection('moods');

  @override
  Future<List<MoodEntry>> getEntries() async {
    final snap = await _col.orderBy('date', descending: true).get();
    return snap.docs.map(_fromDoc).whereType<MoodEntry>().toList();
  }

  @override
  Future<MoodEntry> save(MoodEntry entry) async {
    final ref = _col.doc(entry.id);
    await FirebaseSession.commit(
      ref.set({
        'mood': entry.mood.name,
        'emotions': entry.emotions,
        'note': entry.note,
        'date': Timestamp.fromDate(entry.date),
        'createdAt': Timestamp.fromDate(entry.date),
        'updatedAt': Timestamp.now(),
      }),
    );
    return entry;
  }

  @override
  Future<void> delete(String id) =>
      FirebaseSession.commit(_col.doc(id).delete());

  @override
  Future<void> clear() async {
    final snap = await _col.get();
    final batch = _session.db.batch();
    for (final d in snap.docs) {
      batch.delete(d.reference);
    }
    await FirebaseSession.commit(batch.commit());
  }

  static MoodEntry? _fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data();
    final mood = _moodFrom(data?['mood']);
    if (data == null || mood == null) return null;
    return MoodEntry(
      id: d.id,
      mood: mood,
      date: readDate(data['date']) ?? DateTime.now(),
      emotions:
          (data['emotions'] as List?)?.whereType<String>().toList() ??
          const [],
      note: (data['note'] as String?) ?? '',
    );
  }
}
