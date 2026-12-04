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

/// A check-in that was being filled in when its sheet closed without
/// saving. Temporary: kept in memory for the rest of the day only, never
/// stored.
class PendingCheckIn {
  const PendingCheckIn({
    required this.mood,
    required this.emotions,
    required this.note,
    required this.startedAt,
  });

  final Mood? mood;
  final List<String> emotions;
  final String note;
  final DateTime startedAt;
}

class MoodCubit extends Cubit<MoodState> {
  /// Loaded by the session listener in app.dart once a user is signed in.
  MoodCubit(this._repository) : super(const MoodState());

  final MoodRepository _repository;
  PendingCheckIn? _pending;

  /// Today's unfinished check-in, if the sheet was closed before saving.
  PendingCheckIn? get pendingCheckIn {
    final p = _pending;
    if (p == null) return null;
    return AppDates.isSameDay(p.startedAt, DateTime.now()) ? p : null;
  }

  /// Keeps (or with null, forgets) an unfinished check-in.
  set pendingCheckIn(PendingCheckIn? value) => _pending = value;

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
    _pending = null;
    final list = state.entries.where((e) => e.id != saved.id).toList()
      ..add(saved);
    list.sort((a, b) => b.date.compareTo(a.date));
    emit(state.copyWith(entries: list));
  }

  /// Removes right away and returns the check-in for undo. If the delete
  /// fails, it is put back and the error rethrown.
  Future<MoodEntry?> delete(String id) async {
    final index = state.entries.indexWhere((e) => e.id == id);
    if (index == -1) return null;
    final removed = state.entries[index];
    emit(
      state.copyWith(entries: state.entries.where((e) => e.id != id).toList()),
    );
    try {
      await _repository.delete(id);
    } catch (_) {
      if (!isClosed && !state.entries.any((e) => e.id == id)) {
        final list = [...state.entries, removed]
          ..sort((a, b) => b.date.compareTo(a.date));
        emit(state.copyWith(entries: list));
      }
      rethrow;
    }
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
  void reset() {
    _pending = null;
    emit(const MoodState());
  }
}
