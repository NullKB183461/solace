import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solace/data/data.dart';
import 'package:solace/features/journal/cubit/journal_cubit.dart';
import 'package:solace/features/journal/ui/journal_list_screen.dart';
import 'package:solace/features/mood_tracking/cubit/insight_cubit.dart';
import 'package:solace/features/mood_tracking/cubit/mood_cubit.dart';
import 'package:solace/features/mood_tracking/ui/widgets/check_in_sheet.dart';
import 'package:solace/features/mood_tracking/ui/widgets/day_details.dart';
import 'package:solace/features/settings/cubit/settings_cubit.dart';

import 'support/fakes.dart';

/// Lets animations run for a while without waiting for them to stop.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('deletes', () {
    test('a failed journal delete puts the entry back', () async {
      final repo = FakeJournalRepository()..saved.add(entry(id: 'a'));
      final cubit = JournalCubit(repo);
      await cubit.load();
      repo.failDeletes = true;
      await expectLater(cubit.delete('a'), throwsStateError);
      expect(cubit.state.entries.single.id, 'a');
      await cubit.close();
    });

    test('a failed check-in removal puts it back', () async {
      final repo = FakeMoodRepository();
      final cubit = MoodCubit(repo);
      await cubit.logToday(Mood.calm);
      final id = cubit.state.entries.single.id;
      repo.failDeletes = true;
      await expectLater(cubit.delete(id), throwsStateError);
      expect(cubit.state.today?.mood, Mood.calm);
      await cubit.close();
    });

    group('journal list', () {
      late FakeJournalRepository repo;
      late JournalCubit journal;
      late SettingsCubit settings;

      setUp(() async {
        repo = FakeJournalRepository()
          ..saved.add(entry(id: 'a', title: 'Walk'));
        journal = JournalCubit(repo);
        settings = SettingsCubit(FakeSettingsRepository());
        await journal.load();
      });
      tearDown(() {
        journal.close();
        settings.close();
      });

      Future<void> pumpList(WidgetTester tester) async {
        tester.view.physicalSize = const Size(400, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider.value(value: journal),
              BlocProvider.value(value: settings),
            ],
            child: MaterialApp(
              theme: testTheme(),
              home: const JournalListScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      testWidgets('swipe delete offers Undo, which brings it back', (
        tester,
      ) async {
        await pumpList(tester);
        await tester.drag(find.text('Walk'), const Offset(-500, 0));
        // The empty state animates continuously, so pump fixed time.
        await settle(tester);
        expect(find.text('Walk'), findsNothing);
        expect(find.text('Entry deleted'), findsOneWidget);
        expect(repo.saved, isEmpty);

        await tester.tap(find.text('Undo'));
        await settle(tester);
        expect(find.text('Walk'), findsOneWidget);
        expect(repo.saved.single.id, 'a');
      });

      testWidgets('a failed delete keeps the entry and offers Retry', (
        tester,
      ) async {
        repo.failDeletes = true;
        await pumpList(tester);
        await tester.drag(find.text('Walk'), const Offset(-500, 0));
        await settle(tester);
        expect(find.text('Walk'), findsOneWidget);
        expect(
          find.textContaining("Couldn't delete this entry"),
          findsOneWidget,
        );

        repo.failDeletes = false;
        await tester.tap(find.text('Retry'));
        await settle(tester);
        expect(find.text('Walk'), findsNothing);
        expect(repo.saved, isEmpty);
      });
    });
  });

  group('check-in sheet', () {
    late FakeMoodRepository repo;
    late MoodCubit mood;

    setUp(() async {
      repo = FakeMoodRepository();
      mood = MoodCubit(repo);
      await mood.load();
    });
    tearDown(() => mood.close());

    Future<void> pumpHost(WidgetTester tester) async {
      tester.view.physicalSize = const Size(400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        BlocProvider.value(
          value: mood,
          child: MaterialApp(
            theme: testTheme(),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => showCheckInSheet(context),
                    child: const Text('check in'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    Future<void> closeSheet(WidgetTester tester) async {
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
    }

    testWidgets('closing early keeps the choices until saved', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpHost(tester);
      await tester.tap(find.text('check in'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Low'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Tired'));
      await tester.pump();

      await closeSheet(tester);
      expect(repo.saved, isEmpty);
      expect(mood.pendingCheckIn?.mood, Mood.low);

      await tester.tap(find.text('check in'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Picked up where you left off'),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Tired')),
        isSemantics(isSelected: true),
      );

      await tester.tap(find.text('Save check-in'));
      await tester.pumpAndSettle();
      expect(repo.saved.single.mood, Mood.low);
      expect(repo.saved.single.emotions, ['Tired']);
      expect(mood.pendingCheckIn, isNull);
      handle.dispose();
    });

    testWidgets('a failed save keeps the sheet open and explains why', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpHost(tester);
      await tester.tap(find.text('check in'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Calm'));
      await tester.pumpAndSettle();

      repo.failSaves = true;
      await tester.tap(find.text('Save check-in'));
      await tester.pumpAndSettle();
      // Shown inside the sheet, where it can be read and acted on.
      expect(
        find.textContaining('Your choices are still here'),
        findsOneWidget,
      );
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Save check-in'), findsNothing);

      repo.failSaves = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(repo.saved.single.mood, Mood.calm);
      expect(find.text('Try again'), findsNothing);
      expect(find.textContaining('Your choices are still here'), findsNothing);
      handle.dispose();
    });

    testWidgets('opening without changes leaves nothing pending', (
      tester,
    ) async {
      await pumpHost(tester);
      await tester.tap(find.text('check in'));
      await tester.pumpAndSettle();
      await closeSheet(tester);
      expect(mood.pendingCheckIn, isNull);
    });
  });

  group('day sheet check-in removal', () {
    late FakeMoodRepository repo;
    late MoodCubit mood;
    late JournalCubit journal;
    late InsightCubit insights;
    late SettingsCubit settings;

    setUp(() async {
      repo = FakeMoodRepository();
      mood = MoodCubit(repo);
      journal = JournalCubit(FakeJournalRepository());
      insights = InsightCubit(FakeInsightRepository());
      settings = SettingsCubit(FakeSettingsRepository());
      await mood.logToday(Mood.calm);
    });
    tearDown(() {
      mood.close();
      journal.close();
      insights.close();
      settings.close();
    });

    Future<void> openDay(WidgetTester tester) async {
      tester.view.physicalSize = const Size(400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: mood),
            BlocProvider.value(value: journal),
            BlocProvider.value(value: insights),
            BlocProvider.value(value: settings),
          ],
          child: MaterialApp(
            theme: testTheme(),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () =>
                        DayDetails.showSheet(context, DateTime.now()),
                    child: const Text('today'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('today'));
      await settle(tester);
    }

    Future<void> removeAndConfirm(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Remove check-in'));
      await settle(tester);
      expect(find.text('Remove this check-in?'), findsOneWidget);
      await tester.tap(find.text('Remove'));
      await settle(tester);
    }

    testWidgets('asks first, then offers Undo inside the sheet', (
      tester,
    ) async {
      await openDay(tester);

      // Cancelling changes nothing.
      await tester.tap(find.byTooltip('Remove check-in'));
      await settle(tester);
      await tester.tap(find.text('Cancel'));
      await settle(tester);
      expect(repo.saved, hasLength(1));

      await removeAndConfirm(tester);
      expect(repo.saved, isEmpty);
      expect(find.text('Check-in removed.'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect(repo.saved.single.mood, Mood.calm);
      expect(find.text('Check-in removed.'), findsNothing);
      expect(find.byTooltip('Remove check-in'), findsOneWidget);
    });

    testWidgets('a failed removal keeps it and offers Try again', (
      tester,
    ) async {
      repo.failDeletes = true;
      await openDay(tester);
      await removeAndConfirm(tester);
      expect(
        find.textContaining("Couldn't remove this check-in"),
        findsOneWidget,
      );
      expect(mood.state.today?.mood, Mood.calm);

      repo.failDeletes = false;
      await tester.tap(find.text('Try again'));
      await settle(tester);
      // No second confirmation: the user already said yes.
      expect(find.text('Remove this check-in?'), findsNothing);
      expect(repo.saved, isEmpty);
      expect(find.text('Check-in removed.'), findsOneWidget);
    });
  });
}
