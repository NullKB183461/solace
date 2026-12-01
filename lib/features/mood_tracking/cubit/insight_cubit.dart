import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/data.dart';

class InsightState {
  const InsightState({
    this.byDate = const {},
    this.loadedMonths = const {},
    this.loadingMonths = const {},
    this.failedMonths = const {},
  });

  /// Daily analyses keyed by `YYYY-MM-DD`.
  final Map<String, DailyInsight> byDate;
  final Set<String> loadedMonths;
  final Set<String> loadingMonths;
  final Set<String> failedMonths;

  DailyInsight? forDay(DateTime day) => byDate[DailyInsight.keyFor(day)];

  bool isLoading(DateTime month) => loadingMonths.contains(_monthKey(month));
  bool hasFailed(DateTime month) => failedMonths.contains(_monthKey(month));
}

String _monthKey(DateTime m) =>
    '${m.year}-${m.month.toString().padLeft(2, '0')}';

DateTime _monthOf(String key) {
  final parts = key.split('-');
  return DateTime(int.parse(parts[0]), int.parse(parts[1]));
}

/// Loads daily analyses a month at a time (for the Mood calendar), and asks
/// the backend to catch up a reflection that is overdue.
class InsightCubit extends Cubit<InsightState> {
  InsightCubit(this._repository) : super(const InsightState());

  final InsightRepository _repository;
  final List<Timer> _refreshTimers = [];
  DateTime? _lastSync;

  /// Re-reads after a catch-up was started. A reflection usually takes
  /// 10-60 seconds to prepare.
  static const _refreshAfter = [
    Duration(seconds: 20),
    Duration(seconds: 60),
    Duration(seconds: 150),
  ];

  /// Loads [month] once; pass [force] to refresh it.
  Future<void> loadMonth(DateTime month, {bool force = false}) async {
    final key = _monthKey(month);
    if (state.loadingMonths.contains(key)) return;
    if (!force && state.loadedMonths.contains(key)) return;

    emit(
      InsightState(
        byDate: state.byDate,
        loadedMonths: state.loadedMonths,
        loadingMonths: {...state.loadingMonths, key},
        failedMonths: {...state.failedMonths}..remove(key),
      ),
    );
    try {
      final items = await _fetch(key);
      if (isClosed) return;
      emit(
        InsightState(
          byDate: {...state.byDate, ...items},
          loadedMonths: {...state.loadedMonths, key},
          loadingMonths: {...state.loadingMonths}..remove(key),
          failedMonths: state.failedMonths,
        ),
      );
    } catch (_) {
      if (isClosed) return;
      emit(
        InsightState(
          byDate: state.byDate,
          loadedMonths: state.loadedMonths,
          loadingMonths: {...state.loadingMonths}..remove(key),
          failedMonths: {...state.failedMonths, key},
        ),
      );
    }
  }

  /// Asks the backend to prepare any overdue reflection (a missed scheduler
  /// run is caught up this way). At most every two minutes unless [force].
  /// When one is being prepared, loaded months are re-read quietly a few
  /// times so it appears without a restart.
  Future<void> syncWithServer({bool force = false}) async {
    final now = DateTime.now();
    if (!force &&
        _lastSync != null &&
        now.difference(_lastSync!) < const Duration(minutes: 2)) {
      return;
    }
    _lastSync = now;
    final due = await _repository.requestCatchUp();
    if (!due || isClosed) return;
    _cancelRefreshes();
    for (final delay in _refreshAfter) {
      _refreshTimers.add(Timer(delay, _refreshLoadedQuietly));
    }
  }

  /// Re-reads loaded months without showing a loading state.
  Future<void> _refreshLoadedQuietly() async {
    for (final key in state.loadedMonths.toList()) {
      try {
        final items = await _fetch(key);
        if (isClosed) return;
        emit(
          InsightState(
            byDate: {...state.byDate, ...items},
            loadedMonths: state.loadedMonths,
            loadingMonths: state.loadingMonths,
            failedMonths: state.failedMonths,
          ),
        );
      } catch (_) {
        // Keep what is shown; the next refresh or a manual retry fixes it.
      }
    }
  }

  Future<Map<String, DailyInsight>> _fetch(String monthKey) {
    final month = _monthOf(monthKey);
    final first = DateTime(month.year, month.month);
    final last = DateTime(month.year, month.month + 1, 0);
    return _repository.getRange(
      DailyInsight.keyFor(first),
      DailyInsight.keyFor(last),
    );
  }

  void _cancelRefreshes() {
    for (final t in _refreshTimers) {
      t.cancel();
    }
    _refreshTimers.clear();
  }

  void reset() {
    _cancelRefreshes();
    _lastSync = null;
    emit(const InsightState());
  }

  @override
  Future<void> close() {
    _cancelRefreshes();
    return super.close();
  }
}
