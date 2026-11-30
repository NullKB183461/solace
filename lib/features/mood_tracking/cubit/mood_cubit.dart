import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'mood_stats.dart';

class MoodState {
  const MoodState({this.status = LoadStatus.loading, this.entries = const []});

  final LoadStatus status;
  final List<MoodEntry> entries;

  MoodStats get stats => MoodStats(entries);
  MoodEntry? get today => stats.todayEntry();

  MoodState copyWith({LoadStatus? status, List<MoodEntry>? entries}) =>
      MoodState(
        status: status ?? this.status,
        entries: entries ?? this.entries,
      );
}

class MoodCubit extends Cubit<MoodState> {
  /// Loaded by the session listener in app.dart once a user is signed in.
  MoodCubit(this._repository) : super(const MoodState());

  final MoodRepository _repository;

  Future<void> load() async {
    emit(state.copyWith(status: LoadStatus.loading));
    try {
      final entries = await _repository.getEntries();
      emit(state.copyWith(status: LoadStatus.ready, entries: entries));
    } catch (_) {
      emit(state.copyWith(status: LoadStatus.error));
    }
  }

  /// One check-in per day: logging again today updates the existing entry.
  Future<void> logToday(
    Mood mood, {
    List<String> emotions = const [],
    String note = '',
  }) async {
    final existing = state.today;
    final entry = existing != null
        ? existing.copyWith(mood: mood, emotions: emotions, note: note)
        : MoodEntry(
            id: newId(),
            mood: mood,
            date: DateTime.now(),
            emotions: emotions,
            note: note,
          );
    final saved = await _repository.save(entry);
    final list = state.entries.where((e) => e.id != saved.id).toList()
      ..add(saved);
    list.sort((a, b) => b.date.compareTo(a.date));
    emit(state.copyWith(entries: list));
  }

  Future<MoodEntry?> delete(String id) async {
    final index = state.entries.indexWhere((e) => e.id == id);
    if (index == -1) return null;
    final removed = state.entries[index];
    emit(
      state.copyWith(entries: state.entries.where((e) => e.id != id).toList()),
    );
    await _repository.delete(id);
    return removed;
  }

  Future<void> restore(MoodEntry entry) async {
    final saved = await _repository.save(entry);
    final list = state.entries.where((e) => e.id != saved.id).toList()
      ..add(saved);
    list.sort((a, b) => b.date.compareTo(a.date));
    emit(state.copyWith(entries: list));
  }

  Future<void> clearAll() async {
    await _repository.clear();
    emit(state.copyWith(entries: const []));
  }

  /// Forgets the previous user's check-ins (sign-out / data deletion).
  void reset() => emit(const MoodState());
}
