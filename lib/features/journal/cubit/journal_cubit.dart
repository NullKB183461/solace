import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';

/// A date window for filtering entries: [start] inclusive, [end] exclusive.
class JournalDateRange {
  const JournalDateRange({
    required this.start,
    required this.end,
    required this.label,
    this.presetDays,
  });

  /// The last [days] days, including today.
  factory JournalDateRange.lastDays(int days, {DateTime? now}) {
    final today = AppDates.dateOnly(now ?? DateTime.now());
    return JournalDateRange(
      start: today.subtract(Duration(days: days - 1)),
      end: today.add(const Duration(days: 1)),
      label: 'Last $days days',
      presetDays: days,
    );
  }

  /// Whole days from [first] to [last], both included.
  factory JournalDateRange.days(DateTime first, DateTime last) {
    final a = AppDates.dateOnly(first);
    final b = AppDates.dateOnly(last);
    return JournalDateRange(
      start: a,
      end: b.add(const Duration(days: 1)),
      label: a == b
          ? AppDates.shortDate(a)
          : '${AppDates.shortDate(a)} – ${AppDates.shortDate(b)}',
    );
  }

  final DateTime start;
  final DateTime end;
  final String label;

  /// Set for "last N days" ranges; null for picked dates.
  final int? presetDays;

  bool contains(DateTime d) => !d.isBefore(start) && d.isBefore(end);

  /// Last day included.
  DateTime get last => end.subtract(const Duration(days: 1));
}

class JournalState {
  const JournalState({
    this.status = LoadStatus.loading,
    this.entries = const [],
    this.drafts = const [],
    this.query = '',
    this.moodFilter,
    this.categoryFilter,
    this.tagFilter,
    this.dateRange,
    this.newestFirst = true,
  });

  final LoadStatus status;
  final List<JournalEntry> entries;

  /// Unsaved writing kept on this device, newest first.
  final List<JournalDraft> drafts;
  final String query;
  final Mood? moodFilter;
  final String? categoryFilter;
  final String? tagFilter;
  final JournalDateRange? dateRange;
  final bool newestFirst;

  JournalState copyWith({
    LoadStatus? status,
    List<JournalEntry>? entries,
    List<JournalDraft>? drafts,
    String? query,
    Mood? moodFilter,
    bool clearMood = false,
    String? categoryFilter,
    bool clearCategory = false,
    String? tagFilter,
    bool clearTag = false,
    JournalDateRange? dateRange,
    bool clearDateRange = false,
    bool? newestFirst,
  }) {
    return JournalState(
      status: status ?? this.status,
      entries: entries ?? this.entries,
      drafts: drafts ?? this.drafts,
      query: query ?? this.query,
      moodFilter: clearMood ? null : (moodFilter ?? this.moodFilter),
      categoryFilter: clearCategory
          ? null
          : (categoryFilter ?? this.categoryFilter),
      tagFilter: clearTag ? null : (tagFilter ?? this.tagFilter),
      dateRange: clearDateRange ? null : (dateRange ?? this.dateRange),
      newestFirst: newestFirst ?? this.newestFirst,
    );
  }

  /// Anything narrowing the list (sort order does not hide entries).
  bool get hasFilters =>
      query.trim().isNotEmpty ||
      moodFilter != null ||
      categoryFilter != null ||
      tagFilter != null ||
      dateRange != null;

  /// Filters or a non-default sort are in effect.
  bool get hasAdjustments => hasFilters || !newestFirst;

  /// Whether the journal has anything in it yet: saved entries, or a new
  /// entry still being written (a draft on this device). Until then the
  /// empty state's "Write your first entry" is the way in, so the floating
  /// Write button stays hidden.
  bool get journalStarted =>
      entries.isNotEmpty || drafts.any((d) => d.isNewEntry);

  /// Tags used across entries, most used first.
  List<String> get usedTags {
    final counts = <String, int>{};
    for (final e in entries) {
      for (final t in e.tags) {
        counts[t] = (counts[t] ?? 0) + 1;
      }
    }
    final list = counts.keys.toList()
      ..sort((a, b) {
        final byCount = counts[b]!.compareTo(counts[a]!);
        return byCount != 0 ? byCount : a.compareTo(b);
      });
    return list;
  }

  /// Whether [e] matches the search text. Matches title, writing, category,
  /// tags and mood; a leading # searches tags only.
  static bool matchesQuery(JournalEntry e, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    if (q.startsWith('#')) {
      final tag = q.substring(1);
      return tag.isEmpty || e.tags.any((t) => t.toLowerCase().startsWith(tag));
    }
    final haystack = [
      e.title,
      e.content,
      e.category,
      ...e.tags,
      if (e.mood != null) e.mood!.label,
    ].join(' ').toLowerCase();
    // Every word must appear somewhere ("calm work" finds calm work days).
    return q.split(RegExp(r'\s+')).every(haystack.contains);
  }

  /// Entries after search, filters and sorting.
  List<JournalEntry> get visible {
    final list = entries.where((e) {
      if (moodFilter != null && e.mood != moodFilter) return false;
      if (categoryFilter != null && e.category != categoryFilter) return false;
      if (tagFilter != null && !e.tags.contains(tagFilter)) return false;
      if (dateRange != null && !dateRange!.contains(e.createdAt)) return false;
      return matchesQuery(e, query);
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
  JournalCubit(this._repository, {this._drafts}) : super(const JournalState());

  final JournalRepository _repository;
  final JournalDraftStore? _drafts;

  Future<void> load() async {
    emit(state.copyWith(status: LoadStatus.loading));
    await loadDrafts();
    try {
      final entries = await _repository.getEntries();
      emit(state.copyWith(status: LoadStatus.ready, entries: entries));
    } catch (_) {
      emit(state.copyWith(status: LoadStatus.error));
    }
  }

  /// Saves [entry] and forgets its draft ([draftKey], default the entry id).
  /// Returns true when the server confirmed the save, false when it is
  /// stored on this device and will sync later. Throws when it failed; the
  /// draft is kept in that case.
  Future<bool> save(JournalEntry entry, {String? draftKey}) async {
    final synced = await _repository.save(entry);
    final list = state.entries.where((e) => e.id != entry.id).toList()
      ..add(entry);
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    emit(state.copyWith(entries: list));
    await discardDraft(draftKey ?? entry.id);
    return synced;
  }

  /// Entries deleted while the current "deleted" message is up, oldest
  /// first, so one Undo brings back all of them. Emptied by [undoDeletes],
  /// [forgetDeleted] (the message went away) and [reset].
  final List<JournalEntry> _undoable = [];

  /// How many entries Undo would bring back right now.
  int get undoableCount => _undoable.length;

  /// Removes right away (optimistic) and keeps the entry for [undoDeletes].
  /// The removal shows before the server confirms it (offline that is only
  /// later), so the UI can offer Undo at once. If the delete fails, the
  /// entry is put back and the error is rethrown so the UI can say so,
  /// unless the entry is already back (undone): then nothing was lost.
  Future<JournalEntry?> delete(String id) async {
    final index = state.entries.indexWhere((e) => e.id == id);
    if (index == -1) return null;
    final removed = state.entries[index];
    _undoable
      ..removeWhere((e) => e.id == id)
      ..add(removed);
    emit(
      state.copyWith(entries: state.entries.where((e) => e.id != id).toList()),
    );
    try {
      await _repository.delete(id);
    } catch (_) {
      _undoable.removeWhere((e) => e.id == id);
      if (isClosed || state.entries.any((e) => e.id == id)) return null;
      _putBack([removed]);
      rethrow;
    }
    await discardDraft(id);
    return removed;
  }

  /// Brings back every entry deleted since the "deleted" message appeared.
  /// They return to the list at once and are saved again in the
  /// background. Throws if any could not be saved: those leave the list
  /// again and stay undoable, so Undo can be tried again.
  Future<void> undoDeletes() async {
    final batch = List.of(_undoable);
    _undoable.clear();
    if (batch.isEmpty) return;
    _putBack(batch);
    final failed = <JournalEntry>[];
    await Future.wait(
      batch.map((e) async {
        try {
          await _repository.save(e);
        } catch (_) {
          failed.add(e);
        }
      }),
    );
    if (failed.isEmpty) return;
    final ids = {for (final e in failed) e.id};
    if (!isClosed) {
      emit(
        state.copyWith(
          entries: state.entries.where((e) => !ids.contains(e.id)).toList(),
        ),
      );
    }
    _undoable.addAll(failed);
    throw StateError("Couldn't restore ${failed.length} journal entries");
  }

  /// The "deleted" message has gone: what was deleted stays deleted.
  void forgetDeleted() => _undoable.clear();

  /// Adds [entries] back in date order, skipping any already listed.
  void _putBack(List<JournalEntry> entries) {
    if (isClosed) return;
    final listed = {for (final e in state.entries) e.id};
    final list = [
      ...state.entries,
      ...entries.where((e) => !listed.contains(e.id)),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    emit(state.copyWith(entries: list));
  }

  Future<void> clearAll() async {
    // A pending Undo must not bring anything back after this.
    _undoable.clear();
    await _repository.clear();
    emit(state.copyWith(entries: const []));
  }

  /// Forgets the previous user's entries (sign-out / data deletion). Their
  /// drafts stay on the device under their account until they return.
  /// Pending Undo is dropped too, so it can never write the previous
  /// user's entries into the next account.
  void reset() {
    _undoable.clear();
    emit(const JournalState());
  }

  // ---------------------------------------------------------------- drafts
  /// Whose drafts are in use; capture before signing someone out.
  String? get draftUserId => _drafts?.currentUserId;

  Future<void> loadDrafts() async {
    final drafts = await _drafts?.all() ?? const <JournalDraft>[];
    if (!isClosed) emit(state.copyWith(drafts: drafts));
  }

  Future<JournalDraft?> draft(String key) async => _drafts?.read(key);

  /// Keeps [draft] on this device. Returns false when it could not be kept.
  Future<bool> keepDraft(JournalDraft draft) async {
    final store = _drafts;
    if (store == null) return false;
    final ok = await store.write(draft);
    if (ok && !isClosed) {
      final list = [draft, ...state.drafts.where((d) => d.key != draft.key)];
      emit(state.copyWith(drafts: list));
    }
    return ok;
  }

  Future<void> discardDraft(String key) async {
    await _drafts?.remove(key);
    if (!isClosed && state.drafts.any((d) => d.key == key)) {
      emit(
        state.copyWith(
          drafts: state.drafts.where((d) => d.key != key).toList(),
        ),
      );
    }
  }

  /// Removes every draft of [userId] (default: the signed-in user).
  Future<void> discardAllDrafts({String? userId}) async {
    await _drafts?.clear(userId: userId);
    if (!isClosed) emit(state.copyWith(drafts: const []));
  }

  // ---------------------------------------------------------------- filters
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
  void setTagFilter(String? tag) => emit(
    tag == null
        ? state.copyWith(clearTag: true)
        : state.copyWith(tagFilter: tag),
  );
  void setDateRange(JournalDateRange? range) => emit(
    range == null
        ? state.copyWith(clearDateRange: true)
        : state.copyWith(dateRange: range),
  );
  void setNewestFirst(bool value) => emit(state.copyWith(newestFirst: value));

  /// Clears search and every filter, and restores newest-first order.
  void clearFilters() => emit(
    state.copyWith(
      query: '',
      clearMood: true,
      clearCategory: true,
      clearTag: true,
      clearDateRange: true,
      newestFirst: true,
    ),
  );
}
