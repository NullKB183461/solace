import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';

class JournalState {
  const JournalState({
    this.status = LoadStatus.loading,
    this.entries = const [],
    this.query = '',
    this.moodFilter,
    this.categoryFilter,
    this.newestFirst = true,
  });

  final LoadStatus status;
  final List<JournalEntry> entries;
  final String query;
  final Mood? moodFilter;
  final String? categoryFilter;
  final bool newestFirst;

  JournalState copyWith({
    LoadStatus? status,
    List<JournalEntry>? entries,
    String? query,
    Mood? moodFilter,
    bool clearMood = false,
    String? categoryFilter,
    bool clearCategory = false,
    bool? newestFirst,
  }) {
    return JournalState(
      status: status ?? this.status,
      entries: entries ?? this.entries,
      query: query ?? this.query,
      moodFilter: clearMood ? null : (moodFilter ?? this.moodFilter),
      categoryFilter: clearCategory
          ? null
          : (categoryFilter ?? this.categoryFilter),
      newestFirst: newestFirst ?? this.newestFirst,
    );
  }

  bool get hasFilters =>
      query.trim().isNotEmpty || moodFilter != null || categoryFilter != null;

  /// Entries after search, filters and sorting.
  List<JournalEntry> get visible {
    final q = query.trim().toLowerCase();
    final list = entries.where((e) {
      if (moodFilter != null && e.mood != moodFilter) return false;
      if (categoryFilter != null && e.category != categoryFilter) return false;
      if (q.isNotEmpty) {
        final haystack =
            '${e.title} ${e.content} ${e.category} ${e.tags.join(' ')}'
                .toLowerCase();
        if (!haystack.contains(q)) return false;
      }
      return true;
    }).toList();
    list.sort(
      (a, b) => newestFirst
          ? b.createdAt.compareTo(a.createdAt)
          : a.createdAt.compareTo(b.createdAt),
    );
    return list;
  }

  // ---- progress helpers for the dashboard
  List<JournalEntry> get todayEntries {
    final now = DateTime.now();
    return entries.where((e) => AppDates.isSameDay(e.createdAt, now)).toList();
  }

  int get todayWords => todayEntries.fold(0, (sum, e) => sum + e.wordCount);

  /// Consecutive days with at least one entry (today may still be pending).
  int get streak {
    final days = entries.map((e) => AppDates.dateOnly(e.createdAt)).toSet();
    var day = AppDates.dateOnly(DateTime.now());
    if (!days.contains(day)) day = day.subtract(const Duration(days: 1));
    var count = 0;
    while (days.contains(day)) {
      count++;
      day = day.subtract(const Duration(days: 1));
    }
    return count;
  }

  /// Monday..Sunday of this week: true when a day has an entry.
  List<bool> get weekDots {
    final start = AppDates.startOfWeek(DateTime.now());
    return List.generate(7, (i) {
      final day = start.add(Duration(days: i));
      return entries.any((e) => AppDates.isSameDay(e.createdAt, day));
    });
  }
}

class JournalCubit extends Cubit<JournalState> {
  /// Loaded by the session listener in app.dart once a user is signed in.
  JournalCubit(this._repository) : super(const JournalState());

  final JournalRepository _repository;

  Future<void> load() async {
    emit(state.copyWith(status: LoadStatus.loading));
    try {
      final entries = await _repository.getEntries();
      emit(state.copyWith(status: LoadStatus.ready, entries: entries));
    } catch (_) {
      emit(state.copyWith(status: LoadStatus.error));
    }
  }

  Future<void> save(JournalEntry entry) async {
    final saved = await _repository.save(entry);
    final list = state.entries.where((e) => e.id != saved.id).toList()
      ..add(saved);
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    emit(state.copyWith(entries: list));
  }

  /// Removes right away (optimistic) and returns the entry so the UI can offer undo.
  Future<JournalEntry?> delete(String id) async {
    final index = state.entries.indexWhere((e) => e.id == id);
    if (index == -1) return null;
    final removed = state.entries[index];
    emit(
      state.copyWith(entries: state.entries.where((e) => e.id != id).toList()),
    );
    await _repository.delete(id);
    return removed;
  }

  Future<void> restore(JournalEntry entry) => save(entry);

  Future<void> clearAll() async {
    await _repository.clear();
    emit(state.copyWith(entries: const []));
  }

  /// Forgets the previous user's entries (sign-out / data deletion).
  void reset() => emit(const JournalState());

  void setQuery(String value) => emit(state.copyWith(query: value));
  void setMoodFilter(Mood? mood) => emit(
    mood == null
        ? state.copyWith(clearMood: true)
        : state.copyWith(moodFilter: mood),
  );
  void setCategoryFilter(String? category) => emit(
    category == null
        ? state.copyWith(clearCategory: true)
        : state.copyWith(categoryFilter: category),
  );
  void setNewestFirst(bool value) => emit(state.copyWith(newestFirst: value));
  void clearFilters() =>
      emit(state.copyWith(query: '', clearMood: true, clearCategory: true));
}
