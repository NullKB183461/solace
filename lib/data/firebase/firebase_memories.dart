import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../../core/backend/backend_callable.dart';
import '../models/alex_memory.dart';
import '../repositories/memory_repository.dart';
import 'firebase_session.dart';

/// users/{uid}/memories: read directly (owner-only rule), changed through
/// the updateMyMemory / deleteMyMemory functions (clients can't write).
class FirestoreMemoryRepository implements MemoryRepository {
  FirestoreMemoryRepository(this._session, this._functions);

  final FirebaseSession _session;
  final FirebaseFunctions _functions;

  Query<Map<String, dynamic>> get _query =>
      _session.collection('memories').orderBy('updatedAt', descending: true);

  @override
  Future<MemoryLoad> load() async {
    try {
      final snap = await _query.get(const GetOptions(source: Source.server));
      return MemoryLoad(snap.docs.map(_from).toList());
    } on FirebaseException catch (e) {
      if (e.code != 'unavailable') rethrow;
      final cached = await _query.get(const GetOptions(source: Source.cache));
      return MemoryLoad(cached.docs.map(_from).toList(), offline: true);
    }
  }

  @override
  Future<void> correct(String id, String content) =>
      _call('updateMyMemory', {'memoryId': id, 'content': content});

  @override
  Future<void> delete(String id) => _call('deleteMyMemory', {'memoryId': id});

  Future<void> _call(String name, Map<String, Object?> data) async {
    try {
      await _functions.backendCallable(name).call<Object?>(data);
    } on FirebaseFunctionsException catch (e) {
      throw MemoryException(switch (e.code) {
        'invalid-argument' => e.message ?? "That can't be saved.",
        'not-found' => 'This memory no longer exists.',
        'unavailable' || 'deadline-exceeded' || 'internal' =>
          "Couldn't reach Solace. Check your connection and try again.",
        _ => 'Something went wrong. Please try again.',
      });
    }
  }

  static AlexMemory _from(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data();
    final created = readDate(data['createdAt']) ?? DateTime.now();
    return AlexMemory(
      id: d.id,
      content: (data['content'] as String?)?.trim() ?? '',
      category: (data['category'] as String?) ?? '',
      inferred: data['basis'] == 'inferred',
      active: data['isActive'] != false,
      createdAt: created,
      updatedAt: readDate(data['updatedAt']) ?? created,
    );
  }
}
