import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/utils/load_status.dart';
import '../../../data/models/alex_memory.dart';
import '../../../data/repositories/memory_repository.dart';

class MemoriesState {
  const MemoriesState({
    this.status = LoadStatus.loading,
    this.memories = const [],
    this.offline = false,
    this.busy = const {},
  });

  final LoadStatus status;
  final List<AlexMemory> memories;

  /// Showing this phone's saved copy; changes need a connection.
  final bool offline;

  /// Memories with a change in progress.
  final Set<String> busy;

  List<AlexMemory> get inUse => memories.where((m) => m.active).toList();
  List<AlexMemory> get retired => memories.where((m) => !m.active).toList();

  MemoriesState copyWith({
    LoadStatus? status,
    List<AlexMemory>? memories,
    bool? offline,
    Set<String>? busy,
  }) => MemoriesState(
    status: status ?? this.status,
    memories: memories ?? this.memories,
    offline: offline ?? this.offline,
    busy: busy ?? this.busy,
  );
}

/// Backs the "What Alex remembers" screen; lives only while it's open.
class MemoriesCubit extends Cubit<MemoriesState> {
  MemoriesCubit(this._repository) : super(const MemoriesState());

  final MemoryRepository _repository;

  /// Deleted while this screen is open: never shown again, even if a stale
  /// copy (this phone's cache) still has them.
  final Set<String> _deleted = {};

  Future<void> load() async {
    emit(state.copyWith(status: LoadStatus.loading));
    try {
      final result = await _repository.load();
      if (isClosed) return;
      emit(
        state.copyWith(
          status: LoadStatus.ready,
          memories: result.memories
              .where((m) => !_deleted.contains(m.id))
              .toList(),
          offline: result.offline,
        ),
      );
    } catch (_) {
      if (!isClosed) emit(state.copyWith(status: LoadStatus.error));
    }
  }

  /// Returns an error message, or null when saved.
  Future<String?> correct(String id, String content) async {
    final text = content.trim();
    if (text.length < 8) return 'Please write at least 8 characters.';
    if (text.length > 300) return 'Please keep it under 300 characters.';
    return _run(id, () => _repository.correct(id, text), (list) {
      return [
        for (final m in list)
          m.id == id
              ? m.copyWith(
                  content: text,
                  inferred: false,
                  updatedAt: DateTime.now(),
                )
              : m,
      ];
    });
  }

  /// Returns an error message, or null when deleted.
  Future<String?> delete(String id) async {
    final error = await _run(
      id,
      () => _repository.delete(id),
      (list) => list.where((m) => m.id != id).toList(),
    );
    if (error == null) _deleted.add(id);
    return error;
  }

  /// Deletes every memory, one by one. Returns an error message if any
  /// couldn't be deleted (the rest stay deleted).
  Future<String?> deleteAll() async {
    String? error;
    for (final m in List.of(state.memories)) {
      error = await delete(m.id) ?? error;
    }
    return error;
  }

  Future<String?> _run(
    String id,
    Future<void> Function() action,
    List<AlexMemory> Function(List<AlexMemory>) apply,
  ) async {
    if (state.offline) {
      return "You're offline. Connect to the internet to change memories.";
    }
    emit(state.copyWith(busy: {...state.busy, id}));
    try {
      await action();
      if (isClosed) return null;
      emit(
        state.copyWith(
          memories: apply(state.memories),
          busy: {...state.busy}..remove(id),
        ),
      );
      return null;
    } on MemoryException catch (e) {
      if (!isClosed) emit(state.copyWith(busy: {...state.busy}..remove(id)));
      return e.message;
    } catch (_) {
      if (!isClosed) emit(state.copyWith(busy: {...state.busy}..remove(id)));
      return 'Something went wrong. Please try again.';
    }
  }
}
