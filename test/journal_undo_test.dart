import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solace/features/journal/cubit/journal_cubit.dart';
import 'package:solace/features/journal/ui/journal_list_screen.dart';
import 'package:solace/features/settings/cubit/settings_cubit.dart';
import 'package:solace/shared/shared.dart';

import 'support/fakes.dart';

/// Lets animations run for a while without waiting for them to stop (the
/// empty journal animates continuously, so pumpAndSettle never returns).
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('journal cubit undo', () {
    late FakeJournalRepository repo;
    late JournalCubit cubit;

    setUp(() async {
      repo = FakeJournalRepository()
        // Newest first, as the real repository returns them.
        ..saved.addAll([
          entry(id: 'c', at: DateTime(2026, 12, 3, 9)),
          entry(id: 'b', at: DateTime(2026, 12, 2, 9)),
          entry(id: 'a', at: DateTime(2026, 12, 1, 9)),
        ]);
      cubit = JournalCubit(repo);
      await cubit.load();
    });
    tearDown(() => cubit.close());

    List<String> ids() => cubit.state.entries.map((e) => e.id).toList();

    test('deletes in a row are all undone together, once each', () async {
      await cubit.delete('a');
      await cubit.delete('c');
      expect(cubit.undoableCount, 2);
      expect(ids(), ['b']);

      await cubit.undoDeletes();
      expect(ids(), ['c', 'b', 'a'], reason: 'back in date order');
      expect(repo.saved.map((e) => e.id), unorderedEquals(['a', 'b', 'c']));
      expect(cubit.undoableCount, 0);

      // A second Undo has nothing left to bring back: no duplicates.
      await cubit.undoDeletes();
      expect(ids(), ['c', 'b', 'a']);
    });

    test('once the message is gone, deleted entries stay deleted', () async {
      await cubit.delete('a');
      cubit.forgetDeleted();
      await cubit.undoDeletes();
      expect(ids(), ['c', 'b']);
      expect(repo.saved.map((e) => e.id), isNot(contains('a')));
    });

    test('an Undo that fails leaves them out and lets you try again', () async {
      await cubit.delete('a');
      await cubit.delete('b');
      repo.failSaves = true;
      await expectLater(cubit.undoDeletes(), throwsStateError);
      expect(ids(), ['c']);
      expect(cubit.undoableCount, 2);

      repo.failSaves = false;
      await cubit.undoDeletes();
      expect(ids(), ['c', 'b', 'a']);
      expect(repo.saved, hasLength(3));
    });

    test('a delete that fails after Undo neither throws nor duplicates', () async {
      repo
        ..deleteGate = Completer<void>()
        ..failDeletes = true;
      final deleting = cubit.delete('a');
      expect(ids(), ['c', 'b'], reason: 'removed before the server answers');
      expect(cubit.undoableCount, 1);

      final undoing = cubit.undoDeletes();
      repo.deleteGate!.complete();
      expect(await deleting, isNull);
      await undoing;
      expect(ids(), ['c', 'b', 'a']);
    });

    test('sign-out and deleting all data drop a pending Undo', () async {
      await cubit.delete('a');
      cubit.reset();
      expect(cubit.undoableCount, 0);

      await cubit.load();
      await cubit.delete('b');
      await cubit.clearAll();
      await cubit.undoDeletes();
      expect(cubit.state.entries, isEmpty);
      expect(repo.saved, isEmpty);
    });
  });

  group('journal Undo message', () {
    late FakeJournalRepository repo;
    late JournalCubit journal;
    late SettingsCubit settings;

    setUp(() async {
      repo = FakeJournalRepository()
        ..saved.addAll([
          entry(id: 'a', title: 'Walk', at: DateTime(2026, 12, 2, 9)),
          entry(id: 'b', title: 'Rain', at: DateTime(2026, 12, 1, 9)),
        ]);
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

    Future<void> swipe(WidgetTester tester, String title) async {
      await tester.drag(find.text(title), const Offset(-500, 0));
      await settle(tester);
    }

    /// Past the message's time on screen, plus its exit animation.
    Future<void> outlast(WidgetTester tester) async {
      await tester.pump(AppSnack.actionDuration);
      await settle(tester);
    }

    testWidgets('goes away on its own, and the entry stays deleted', (
      tester,
    ) async {
      await pumpList(tester);
      await swipe(tester, 'Walk');
      expect(find.text('Entry deleted'), findsOneWidget);

      await outlast(tester);
      expect(find.text('Entry deleted'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('Walk'), findsNothing);
      expect(journal.undoableCount, 0);
      expect(repo.saved.map((e) => e.id), ['b']);
    });

    testWidgets('Undo brings the entry back and closes the message', (
      tester,
    ) async {
      await pumpList(tester);
      await swipe(tester, 'Walk');
      await tester.tap(find.text('Undo'));
      await settle(tester);

      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('Walk'), findsOneWidget);
      expect(journal.state.entries.where((e) => e.id == 'a'), hasLength(1));
      expect(repo.saved.map((e) => e.id), unorderedEquals(['a', 'b']));

      // Nothing comes back or reappears later.
      await outlast(tester);
      expect(find.byType(SnackBar), findsNothing);
      expect(journal.state.entries, hasLength(2));
    });

    testWidgets('quick deletes share one message whose Undo restores all', (
      tester,
    ) async {
      await pumpList(tester);
      await swipe(tester, 'Walk');
      await swipe(tester, 'Rain');

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('2 entries deleted'), findsOneWidget);
      expect(find.text('Entry deleted'), findsNothing);
      expect(repo.saved, isEmpty);

      await tester.tap(find.text('Undo'));
      // Two rows animate back in.
      await tester.pumpAndSettle();
      expect(find.text('Walk'), findsOneWidget);
      expect(find.text('Rain'), findsOneWidget);
      expect(journal.state.entries.map((e) => e.id), ['a', 'b']);
      expect(repo.saved.map((e) => e.id), unorderedEquals(['a', 'b']));
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('the replaced message does not cut the newer Undo short', (
      tester,
    ) async {
      await pumpList(tester);
      await swipe(tester, 'Walk');
      // Most of the first message's time passes before the second delete.
      await tester.pump(const Duration(seconds: 4));
      await swipe(tester, 'Rain');
      await tester.pump(const Duration(seconds: 3));

      // The first message would have timed out by now; the second has not.
      expect(find.text('2 entries deleted'), findsOneWidget);
      expect(journal.undoableCount, 2);
      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect(journal.state.entries, hasLength(2));
    });

    testWidgets('Undo is offered at once, before the server confirms', (
      tester,
    ) async {
      repo.deleteGate = Completer<void>();
      await pumpList(tester);
      await swipe(tester, 'Walk');
      expect(find.text('Walk'), findsNothing);
      expect(find.text('Entry deleted'), findsOneWidget);

      repo.deleteGate!.complete();
      await settle(tester);
      expect(repo.saved.map((e) => e.id), ['b']);
      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect(find.text('Walk'), findsOneWidget);
      expect(repo.saved.map((e) => e.id), unorderedEquals(['a', 'b']));
    });

    testWidgets('a failed delete replaces Undo with Retry, which also times out', (
      tester,
    ) async {
      repo.failDeletes = true;
      await pumpList(tester);
      await swipe(tester, 'Walk');
      expect(find.text('Walk'), findsOneWidget);
      expect(find.text('Undo'), findsNothing);
      expect(find.textContaining("Couldn't delete this entry"), findsOneWidget);

      await outlast(tester);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('Walk'), findsOneWidget);
    });

    testWidgets('with a screen reader it waits, with a close button', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await pumpList(tester);
      await swipe(tester, 'Walk');

      await outlast(tester);
      expect(find.text('Entry deleted'), findsOneWidget);
      expect(journal.undoableCount, 1);

      await tester.tap(find.byIcon(Icons.close));
      await settle(tester);
      expect(find.byType(SnackBar), findsNothing);
      expect(journal.undoableCount, 0);
      expect(find.text('Walk'), findsNothing);
    });
  });
}
