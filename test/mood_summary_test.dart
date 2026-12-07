import 'package:flutter_test/flutter_test.dart';
import 'package:solace/data/data.dart';
import 'package:solace/features/mood_tracking/cubit/mood_stats.dart';
import 'package:solace/features/mood_tracking/ui/widgets/check_in_sheet.dart';
import 'package:solace/features/mood_tracking/ui/widgets/day_index.dart';

final start = DateTime(2026, 11, 30); // a Monday

MoodEntry log(int day, Mood mood) => MoodEntry(
  id: 'm$day',
  mood: mood,
  date: start.add(Duration(days: day, hours: 20)),
);

MoodSummary summarize(List<MoodEntry> logs) => MoodSummary.of(
  MoodStats(logs),
  start: start,
  days: 7,
  periodName: 'this week',
);

void main() {
  group('MoodSummary', () {
    test('explains when there are no check-ins', () {
      final s = summarize([]);
      expect(s.daysLogged, 0);
      expect(s.enoughForTrend, isFalse);
      expect(s.lines.first, 'No check-ins this week yet.');
    });

    test('one day describes that day only', () {
      final s = summarize([log(0, Mood.calm)]);
      expect(s.lines, contains('That day felt calm.'));
      expect(s.enoughForTrend, isFalse);
      expect(s.lines.last, contains('not enough to show one yet'));
    });

    test('names a tie between two moods', () {
      final s = summarize([log(0, Mood.calm), log(1, Mood.low)]);
      expect(s.lines, contains('Your days were split between calm and low.'));
    });

    test('steady with enough check-ins', () {
      final s = summarize([
        log(0, Mood.okay),
        log(1, Mood.calm),
        log(2, Mood.okay),
        log(3, Mood.calm),
      ]);
      expect(s.enoughForTrend, isTrue);
      expect(s.lines.last, 'Your mood has been fairly steady.');
    });

    test('describes lighter and heavier directions without judging', () {
      final lighter = summarize([
        log(0, Mood.stressed),
        log(1, Mood.low),
        log(4, Mood.calm),
        log(5, Mood.joyful),
      ]);
      expect(lighter.lines.last, contains('felt lighter'));
      expect(lighter.lines.first, 'You checked in on 4 days this week.');

      final heavier = summarize([
        log(0, Mood.joyful),
        log(2, Mood.calm),
        log(5, Mood.low),
        log(6, Mood.stressed),
      ]);
      expect(heavier.lines.last, contains('felt heavier'));
      expect(heavier.lines.join(' '), isNot(contains('should')));
    });

    test('ignores check-ins outside the period', () {
      final s = summarize([
        MoodEntry(id: 'old', mood: Mood.low, date: DateTime(2026, 11, 2)),
        log(1, Mood.calm),
      ]);
      expect(s.daysLogged, 1);
    });
  });

  test('mood scale is listed heaviest to lightest everywhere', () {
    expect(Mood.scale, [
      Mood.stressed,
      Mood.low,
      Mood.okay,
      Mood.calm,
      Mood.joyful,
    ]);
    expect(MoodStats(const []).distribution(const []).keys, Mood.scale);
    expect(Mood.calm.description, 'Calm, peaceful and steady');
  });

  test('heavier moods offer heavier feelings first', () {
    expect(emotionGroupsFor(Mood.stressed).first.key, 'Heavy');
    expect(emotionGroupsFor(Mood.joyful).first.key, 'Uplifting');
    expect(emotionGroupsFor(null).first.key, 'Steady');
  });

  test('history includes days with only a check-in', () {
    final index = DayIndex(
      moods: [log(2, Mood.calm)],
      journals: [
        JournalEntry(
          id: 'j',
          title: 't',
          content: 'c',
          createdAt: start.add(const Duration(days: 1)),
          updatedAt: start.add(const Duration(days: 1)),
        ),
      ],
    );
    expect(index.recentDays(7), [
      start.add(const Duration(days: 2)),
      start.add(const Duration(days: 1)),
    ]);
    expect(index.recentJournalDays(7), [start.add(const Duration(days: 1))]);
  });
}
