import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solace/data/data.dart';
import 'package:solace/features/journal/cubit/journal_cubit.dart';
import 'package:solace/features/mood_tracking/cubit/insight_cubit.dart';
import 'package:solace/features/mood_tracking/cubit/mood_cubit.dart';
import 'package:solace/features/mood_tracking/ui/widgets/day_details.dart';
import 'package:solace/features/settings/cubit/settings_cubit.dart';

import 'support/fakes.dart';

/// A daily_analyses document as the backend writes it (schemaVersion 2).
Map<String, dynamic> analysisDoc(String date, {Map<String, Object?>? reflection}) => {
  'date': date,
  'status': 'completed',
  'schemaVersion': 2,
  'analysis': {
    'overview': 'The user described a tiring day and felt low by evening.',
    'themes': [
      {'theme': 'work stress', 'description': ''},
      {'theme': 'rest', 'description': ''},
    ],
    'reflection':
        reflection ??
        {
          'assessment': 'Today you seem to have carried a lot of tiredness.',
          'patterns': 'Your entries grew heavier as the day went on.',
          'interpretation': 'This may suggest you need more rest than you get.',
          'insight': 'You still made time to write, which matters.',
          'guidance': 'Tomorrow, try letting one small task go.',
        },
  },
};

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('reading a saved reflection', () {
    test('parts come in reading order, empty ones left out', () {
      final i = DailyInsight.fromDoc(
        '2026-12-10',
        analysisDoc(
          '2026-12-10',
          reflection: {
            'guidance': 'Be gentle with yourself tonight.',
            'insight': null,
            'patterns': '  ',
            'assessment': 'You felt okay today.',
          },
        ),
      );
      expect(i.dateKey, '2026-12-10');
      expect(i.isReady, isTrue);
      expect(i.reflection, [
        'You felt okay today.',
        'Be gentle with yourself tonight.',
      ]);
      expect(i.paragraphs, i.reflection, reason: 'not the private overview');
      expect(i.themes, ['work stress', 'rest']);
    });

    test('a reflection saved before the new format shows its overview', () {
      final doc = analysisDoc('2026-11-02');
      (doc['analysis'] as Map).remove('reflection');
      final i = DailyInsight.fromDoc('2026-11-02', doc);
      expect(i.reflection, isEmpty);
      expect(i.paragraphs, [
        'The user described a tiring day and felt low by evening.',
      ]);
      expect(i.isReady, isTrue);
    });

    test('days without a finished reflection are not shown as one', () {
      final none = DailyInsight.fromDoc('2026-12-09', {
        'date': '2026-12-09',
        'status': 'no_activity',
        'analysis': null,
      });
      expect(none.isReady, isFalse);
      expect(none.paragraphs, isEmpty);

      final failed = DailyInsight.fromDoc('2026-12-08', {
        'status': 'failed',
        'willRetry': false,
      });
      expect(failed.dateKey, '2026-12-08', reason: 'falls back to the id');
      expect(failed.willRetry, isFalse);
      expect(
        DailyInsight.fromDoc('x', {'status': 'failed'}).willRetry,
        isTrue,
        reason: 'older failures did not say',
      );
    });
  });

  group('Daily reflection in the day sheet', () {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final key = DailyInsight.keyFor(yesterday);

    Future<void> pumpDay(WidgetTester tester, DailyInsight insight) async {
      tester.view.physicalSize = const Size(420, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final mood = MoodCubit(FakeMoodRepository());
      final journal = JournalCubit(FakeJournalRepository());
      final insights = InsightCubit(FakeInsightRepository([insight]));
      final settings = SettingsCubit(FakeSettingsRepository());
      addTearDown(() {
        mood.close();
        journal.close();
        insights.close();
        settings.close();
      });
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
                child: DayDetails(day: yesterday, fullJournal: true),
              ),
            ),
          ),
        ),
      );
      await insights.loadMonth(yesterday);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('shows the saved reflection, spoken to you, in order', (
      tester,
    ) async {
      await pumpDay(tester, DailyInsight.fromDoc(key, analysisDoc(key)));

      final shown = [
        'Today you seem to have carried a lot of tiredness.',
        'Your entries grew heavier as the day went on.',
        'This may suggest you need more rest than you get.',
        'You still made time to write, which matters.',
        'Tomorrow, try letting one small task go.',
      ];
      for (final p in shown) {
        expect(find.text(p), findsOneWidget);
      }
      final tops = [for (final p in shown) tester.getTopLeft(find.text(p)).dy];
      expect(tops, [...tops]..sort(), reason: 'read top to bottom');
      expect(find.textContaining('The user'), findsNothing);
      expect(find.textContaining('not a diagnosis'), findsOneWidget);
    });

    testWidgets('a failed day says whether it will be tried again', (
      tester,
    ) async {
      await pumpDay(
        tester,
        DailyInsight(dateKey: key, status: 'failed', willRetry: false),
      );
      expect(
        find.text("We couldn't prepare a reflection for this day."),
        findsOneWidget,
      );
      expect(find.textContaining('retried automatically'), findsNothing);
    });

    testWidgets('a failed day that will be retried says so', (tester) async {
      await pumpDay(tester, DailyInsight(dateKey: key, status: 'failed'));
      expect(find.textContaining('retried automatically'), findsOneWidget);
    });

    testWidgets('a day with nothing recorded has no reflection', (
      tester,
    ) async {
      await pumpDay(tester, DailyInsight(dateKey: key, status: 'no_activity'));
      expect(find.text('No reflection for this day.'), findsOneWidget);
    });
  });
}
