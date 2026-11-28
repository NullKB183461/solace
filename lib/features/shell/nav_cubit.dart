import 'package:flutter_bloc/flutter_bloc.dart';

/// Which bottom-navigation tab is selected.
class NavCubit extends Cubit<int> {
  NavCubit() : super(0);

  static const home = 0;
  static const journal = 1;
  static const mood = 2;
  static const companion = 3;
  static const profile = 4;

  void goTo(int index) => emit(index);
}
