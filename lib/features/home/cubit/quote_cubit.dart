import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';

class QuoteState {
  const QuoteState({this.status = LoadStatus.loading, this.quote});

  final LoadStatus status;
  final DailyQuote? quote;
}

/// Daily reflection quote. Loaded once per sign-in and re-checked when the
/// app is reopened; the saved quote is reused until its 24-hour cycle ends.
class QuoteCubit extends Cubit<QuoteState> {
  QuoteCubit(this._repository) : super(const QuoteState());

  final QuoteRepository _repository;

  Future<void> load() async {
    if (state.quote == null) emit(const QuoteState());
    try {
      final quote = await _repository.getQuote();
      emit(QuoteState(status: LoadStatus.ready, quote: quote));
    } catch (_) {
      emit(QuoteState(status: LoadStatus.error, quote: state.quote));
    }
  }

  /// Re-checks only when the current quote has expired.
  Future<void> refreshIfExpired() async {
    final q = state.quote;
    if (q != null && q.origin == QuoteOrigin.current && q.isValidAt(DateTime.now())) {
      return;
    }
    await load();
  }

  void reset() => emit(const QuoteState());
}
