import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solace/core/safety/crisis_signal.dart';
import 'package:solace/data/data.dart';
import 'package:solace/data/local/signed_out_cleanup.dart';
import 'package:solace/features/ai_companion/cubit/chat_cubit.dart';
import 'package:solace/features/ai_companion/cubit/memories_cubit.dart';
import 'package:solace/features/ai_companion/ui/chat_screen.dart';
import 'package:solace/features/ai_companion/ui/memories_screen.dart';
import 'package:solace/features/journal/cubit/journal_cubit.dart';
import 'package:solace/features/mood_tracking/cubit/insight_cubit.dart';
import 'package:solace/features/mood_tracking/cubit/mood_cubit.dart';
import 'package:solace/features/mood_tracking/ui/widgets/day_details.dart';
import 'package:solace/features/settings/cubit/settings_cubit.dart';
import 'package:solace/shared/shared.dart';

import 'support/fakes.dart';

/// Lets animations run without waiting for continuous ones to stop.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void useTallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(420, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('crisis signal', () {
    test('recognises direct and indirect phrases', () {
      for (final text in [
        'I want to kill myself',
        'thinking about suicide again',
        "I don't want to live anymore",
        'everyone would be better off without me',
        "I've been hurting myself",
      ]) {
        expect(mayIndicateCrisis(text), isTrue, reason: text);
      }
    });

    test('ignores everyday sentences', () {
      for (final text in [
        'work is killing me lol',
        'I took myself out for coffee',
        'the ending of that show was sad',
      ]) {
        expect(mayIndicateCrisis(text), isFalse, reason: text);
      }
    });
  });

  group('offline copy after sign-out', () {
    Future<bool> run({required bool signedIn, required List<int> calls}) =>
        SignedOutCleanup.runAtStartup(
          signedIn: signedIn,
          clearOfflineCopy: () async => calls.add(1),
        );

    test('is cleared on the next start with nobody signed in', () async {
      final calls = <int>[];
      await SignedOutCleanup.schedule();
      expect(await run(signedIn: false, calls: calls), isTrue);
      expect(calls, hasLength(1));
      // Only once.
      expect(await run(signedIn: false, calls: calls), isFalse);
      expect(calls, hasLength(1));
    });

    test("is kept while someone is signed in (their changes may not have "
        'synced)', () async {
      final calls = <int>[];
      await SignedOutCleanup.schedule();
      expect(await run(signedIn: true, calls: calls), isFalse);
      expect(calls, isEmpty);
      // Still scheduled for a later signed-out start.
      expect(await run(signedIn: false, calls: calls), isTrue);
    });

    test('is not touched without a sign-out', () async {
      final calls = <int>[];
      expect(await run(signedIn: false, calls: calls), isFalse);
      expect(calls, isEmpty);
    });

    test('a failure is retried next time', () async {
      await SignedOutCleanup.schedule();
      expect(
        await SignedOutCleanup.runAtStartup(
          signedIn: false,
          clearOfflineCopy: () async => throw StateError('busy'),
        ),
        isFalse,
      );
      final calls = <int>[];
      expect(await run(signedIn: false, calls: calls), isTrue);
    });
  });

  group('what Alex remembers', () {
    late FakeMemoryRepository repo;

    setUp(() {
      repo = FakeMemoryRepository([
        memory('m1', 'The user is training for a half marathon.'),
        memory(
          'm2',
          'Seems to feel calmer after evening walks.',
          inferred: true,
        ),
        memory('m3', 'The user had a dog named Pip.', active: false),
      ]);
    });

    Future<void> open(WidgetTester tester) async {
      useTallScreen(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: testTheme(),
          home: BlocProvider(
            create: (_) => MemoriesCubit(repo)..load(),
            child: const MemoriesScreen(),
          ),
        ),
      );
      await settle(tester);
    }

    testWidgets('shows each memory and where it came from', (tester) async {
      await open(tester);
      expect(
        find.text('The user is training for a half marathon.'),
        findsOneWidget,
      );
      expect(find.text('You said this'), findsWidgets);
      expect(find.text("Alex's impression"), findsOneWidget);
      expect(find.textContaining('IN USE'), findsOneWidget);
      expect(find.textContaining('NO LONGER USED'), findsOneWidget);
      expect(find.textContaining('never shown to anyone else'), findsOneWidget);
      // Memories no longer in use can be deleted, not edited.
      expect(find.byTooltip('Correct this memory'), findsNWidgets(2));
      expect(find.byTooltip('Delete this memory'), findsNWidgets(3));
    });

    testWidgets('a correction replaces the wording and counts as stated', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.byTooltip('Correct this memory').at(1));
      await settle(tester);
      await tester.enterText(
        find.byType(TextField),
        'Feels calmer after walks with a friend.',
      );
      await tester.tap(find.text('Save'));
      await settle(tester);
      expect(repo.stored[1].content, 'Feels calmer after walks with a friend.');
      expect(
        find.text('Feels calmer after walks with a friend.'),
        findsOneWidget,
      );
      expect(find.text("Alex's impression"), findsNothing);
      expect(find.text('Memory updated'), findsOneWidget);
    });

    testWidgets('a correction that is too short stays in the sheet', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.byTooltip('Correct this memory').first);
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'Runs');
      await tester.tap(find.text('Save'));
      await settle(tester);
      expect(find.text('Please write at least 8 characters.'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(repo.stored.first.content, contains('half marathon'));
    });

    testWidgets('deleting asks first and the memory never comes back', (
      tester,
    ) async {
      await open(tester);
      final deleted = repo.stored.first;
      await tester.tap(find.byTooltip('Delete this memory').first);
      await settle(tester);
      expect(find.text('Delete this memory?'), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await settle(tester);
      expect(repo.stored.any((m) => m.id == 'm1'), isFalse);
      expect(find.textContaining('half marathon'), findsNothing);

      // A stale copy on this phone still has it: it must not reappear.
      repo.staleCopy = [deleted];
      final cubit = tester
          .element(find.byType(MemoriesScreen))
          .read<MemoriesCubit>();
      await cubit.load();
      await settle(tester);
      expect(find.textContaining('half marathon'), findsNothing);
    });

    testWidgets('offline: shows the saved copy and blocks changes', (
      tester,
    ) async {
      repo.offline = true;
      await open(tester);
      expect(find.textContaining("You're offline"), findsOneWidget);
      await tester.tap(find.byTooltip('Delete this memory').first);
      await settle(tester);
      await tester.tap(find.text('Delete'));
      await settle(tester);
      expect(repo.stored, hasLength(3));
      expect(
        find.textContaining('Connect to the internet to change'),
        findsOneWidget,
      );
    });

    testWidgets('nothing saved yet', (tester) async {
      repo.stored.clear();
      await open(tester);
      expect(
        find.text("Alex hasn't saved anything about you yet"),
        findsOneWidget,
      );
      expect(find.text('Delete all memories'), findsNothing);
    });
  });

  group('password confirmation', () {
    Future<bool?> openDialog(
      WidgetTester tester,
      Future<String?> Function(String) onConfirm,
    ) async {
      bool? result;
      await tester.pumpWidget(
        MaterialApp(
          theme: testTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async => result = await confirmWithPassword(
                  context,
                  title: 'Delete your account?',
                  message: 'This permanently deletes:',
                  points: const ['Every journal entry'],
                  confirmLabel: 'Delete account',
                  onConfirm: onConfirm,
                ),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await settle(tester);
      return result;
    }

    testWidgets('a wrong password keeps the dialog open with the reason', (
      tester,
    ) async {
      final tried = <String>[];
      await openDialog(tester, (pw) async {
        tried.add(pw);
        return pw == 'right-one' ? null : 'That password is incorrect.';
      });
      expect(find.text('Every journal entry'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'wrong');
      await tester.pump();
      await tester.tap(find.text('Delete account'));
      await settle(tester);
      expect(find.text('That password is incorrect.'), findsOneWidget);
      expect(find.text('Delete your account?'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'right-one');
      await tester.pump();
      await tester.tap(find.text('Delete account'));
      await settle(tester);
      expect(tried, ['wrong', 'right-one']);
      expect(find.text('Delete your account?'), findsNothing);
    });

    testWidgets('cancel does nothing', (tester) async {
      var called = false;
      await openDialog(tester, (_) async {
        called = true;
        return null;
      });
      await tester.tap(find.text('Cancel'));
      await settle(tester);
      expect(called, isFalse);
      expect(find.text('Delete your account?'), findsNothing);
    });
  });

  group('hide entry previews in the day sheet', () {
    late MoodCubit mood;
    late JournalCubit journal;
    late InsightCubit insights;
    late SettingsCubit settings;

    setUp(() async {
      final today = DateTime.now();
      mood = MoodCubit(FakeMoodRepository());
      await mood.logToday(Mood.low, note: 'My private note');
      final journalRepo = FakeJournalRepository()
        ..saved.add(
          entry(
            id: 'j1',
            title: 'Evening',
            content: 'Secret journal text',
          ).copyWith(createdAt: today, updatedAt: today),
        );
      journal = JournalCubit(journalRepo);
      await journal.load();
      insights = InsightCubit(
        FakeInsightRepository([
          DailyInsight(
            dateKey: DailyInsight.keyFor(today),
            status: 'completed',
            overview: 'A private reflection.',
          ),
        ]),
      );
      settings = SettingsCubit(FakeSettingsRepository());
      settings.setHidePreviews(true);
    });
    tearDown(() {
      mood.close();
      journal.close();
      insights.close();
      settings.close();
    });

    testWidgets('private text waits behind Show, titles stay', (tester) async {
      useTallScreen(tester);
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
            home: Scaffold(
              body: SingleChildScrollView(
                child: DayDetails(day: DateTime.now(), fullJournal: true),
              ),
            ),
          ),
        ),
      );
      await insights.loadMonth(DateTime.now());
      await settle(tester);

      expect(find.text('Evening'), findsOneWidget);
      expect(find.textContaining('Secret journal text'), findsNothing);
      expect(find.text('Open to read'), findsOneWidget);
      expect(find.text('My private note'), findsNothing);
      expect(find.text('A private reflection.'), findsNothing);
      expect(find.textContaining('Written by AI'), findsOneWidget);

      await tester.tap(find.text('Show note'));
      await settle(tester);
      expect(find.text('My private note'), findsOneWidget);
      await tester.tap(find.text('Show reflection'));
      await settle(tester);
      expect(find.text('A private reflection.'), findsOneWidget);
    });
  });

  group('chat support', () {
    testWidgets('help stays reachable, and shows when a message may signal '
        'a crisis even if Alex cannot reply', (tester) async {
      // Wide: the test font draws every letter as a full block, which
      // overflows the welcome suggestions on a phone-width screen.
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final chat = ChatCubit(FakeChatRepository(), OfflineAlex());
      addTearDown(chat.close);
      await chat.start();
      await tester.pumpWidget(
        BlocProvider.value(
          value: chat,
          child: MaterialApp(theme: testTheme(), home: const ChatScreen()),
        ),
      );
      await settle(tester);

      // Dismissing the intro notice keeps help in the header.
      await tester.tap(find.byTooltip('Dismiss'));
      await settle(tester);
      expect(find.byTooltip('Support and safety'), findsOneWidget);
      expect(find.text('Find help now'), findsNothing);

      await chat.send("I don't want to live anymore");
      await settle(tester);
      expect(find.textContaining("Couldn't reach Alex"), findsOneWidget);
      expect(find.text('Find help now'), findsOneWidget);

      await tester.tap(find.text('Find help now'));
      await settle(tester);
      expect(find.text("If you're in danger right now"), findsOneWidget);
      expect(find.textContaining('findahelpline.com'), findsWidgets);
      expect(
        find.textContaining("Alex is an AI, not a person"),
        findsOneWidget,
      );
      expect(find.textContaining("it isn't therapy"), findsOneWidget);
    });
  });
}
