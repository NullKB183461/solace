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

/// Loads daily analyses a month at a time (for the Mood calendar).
class InsightCubit extends Cubit<InsightState> {
  InsightCubit(this._repository) : super(const InsightState());

  final InsightRepository _repository;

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
    final first = DateTime(month.year, month.month);
    final last = DateTime(month.year, month.month + 1, 0);
    try {
      final items = await _repository.getRange(
        DailyInsight.keyFor(first),
        DailyInsight.keyFor(last),
      );
      emit(
        InsightState(
          byDate: {...state.byDate, ...items},
          loadedMonths: {...state.loadedMonths, key},
          loadingMonths: {...state.loadingMonths}..remove(key),
          failedMonths: state.failedMonths,
        ),
      );
    } catch (_) {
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

  void reset() => emit(const InsightState());
}
