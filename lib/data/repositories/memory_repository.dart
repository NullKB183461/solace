import '../models/alex_memory.dart';

/// What Alex remembers about the signed-in user. Reading goes straight to
/// the user's own data; changes go through the backend, which checks the
/// caller owns the memory.
abstract class MemoryRepository {
  /// Every memory, newest first, read from the server so a memory deleted
  /// elsewhere doesn't reappear from this device's cache. When offline the
  /// cached copy is returned with [MemoryLoad.offline] set.
  Future<MemoryLoad> load();

  /// Replaces a memory's wording (8 to 300 characters). The old wording
  /// is not kept.
  Future<void> correct(String id, String content);

  /// Permanently deletes a memory.
  Future<void> delete(String id);
}

class MemoryLoad {
  const MemoryLoad(this.memories, {this.offline = false});

  final List<AlexMemory> memories;

  /// Shown from this device's saved copy because the server was unreachable.
  final bool offline;
}

/// A change the backend refused or couldn't make.
class MemoryException implements Exception {
  const MemoryException(this.message);
  final String message;

  @override
  String toString() => message;
}
