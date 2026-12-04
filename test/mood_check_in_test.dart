import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solace/core/theme/app_palette.dart';
import 'package:solace/core/utils/app_dates.dart';
import 'package:solace/data/data.dart';
import 'package:solace/features/mood_tracking/cubit/mood_cubit.dart';
import 'package:solace/features/mood_tracking/ui/widgets/mood_charts.dart';
import 'package:solace/features/mood_tracking/ui/widgets/today_check_in.dart';

import 'support/fakes.dart';

void main() {
  late FakeMoodRepository repo;
  late MoodCubit cubit;

  setUp(() async {
    repo = FakeMoodRepository();
    cubit = MoodCubit(repo);
    await cubit.load();
  });
  tearDown(() => cubit.close());

  Widget host(
    Widget child, {
    SolacePalette palette = SolacePalette.light,
    double textScale = 1,
  }) => BlocProvider.value(
    value: cubit,
    child: MaterialApp(
      theme: testTheme(palette),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: child,
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets('one tap checks in; details stay optional', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(host(const TodayCheckIn()));
    await tester.pumpAndSettle();
    expect(find.text('How are you feeling right now?'), findsOneWidget);

    // Faces are announced with their label.
    expect(find.bySemanticsLabel('Calm'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Calm'));
    await tester.pumpAndSettle();

    expect(repo.saved.single.mood, Mood.calm);
    expect(repo.saved.single.emotions, isEmpty);
    expect(repo.saved.single.note, '');
    expect(find.text('Feeling calm'), findsOneWidget);
    expect(find.text('Add feelings or a note'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a failed check-in says so and offers retry', (tester) async {
    repo.failSaves = true;
    await tester.pumpWidget(host(const TodayCheckIn()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Low'));
    await tester.pumpAndSettle();
    expect(find.textContaining("Couldn't save your check-in"), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Feeling low'), findsNothing);

    repo.failSaves = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Feeling low'), findsOneWidget);
  });

  for (final palette in [SolacePalette.light, SolacePalette.dark]) {
    final theme = palette.isDark ? 'Night Sky' : 'Soft Light';
    testWidgets('charts render with large text ($theme)', (tester) async {
      final handle = tester.ensureSemantics();
      final start = AppDates.startOfWeek(DateTime.now());
      final week = <double?>[2, null, 4, 5, null, 1, 3];
      final month = List<double?>.generate(30, (i) => i.isEven ? 3.0 : null);
      await tester.pumpWidget(
        host(
          Column(
            children: [
              TodayCheckIn(),
              MoodWeekBars(scores: week, start: start),
              MoodTrendChart(values: month, start: start),
            ],
          ),
          palette: palette,
          textScale: 2,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Each bar day is described in words, not only by colour.
      final monday = AppDates.fullDate(start);
      expect(find.bySemanticsLabel(RegExp('^$monday.*Low')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('no check-in')), findsNWidgets(2));
      expect(find.bySemanticsLabel(RegExp('^Mood line from')), findsOneWidget);
      handle.dispose();
    });
  }

  testWidgets('charts skip their animation with reduced motion', (
    tester,
  ) async {
    final start = AppDates.startOfWeek(DateTime.now());
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: host(
          MoodWeekBars(scores: const [5, 5, 5, 5, 5, 5, 5], start: start),
        ),
      ),
    );
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });
}
