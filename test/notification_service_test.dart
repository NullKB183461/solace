import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:solace/data/data.dart';
import 'package:solace/data/services/notification_service.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

JournalEntry _journal(DateTime at, {Mood? mood}) => JournalEntry(
  id: 'j${at.millisecondsSinceEpoch}',
  title: 't',
  content: 'c',
  createdAt: at,
  updatedAt: at,
  mood: mood,
  category: 'General',
  tags: const [],
);

MoodEntry _mood(DateTime at, Mood mood) => MoodEntry(
  id: 'm${at.millisecondsSinceEpoch}',
  mood: mood,
  emotions: const [],
  note: '',
  date: at,
);

void main() {
  setUpAll(tzdata.initializeTimeZones);
  late tz.Location manila;
  setUp(() => manila = tz.getLocation('Asia/Manila'));

  group('daily reminder', () {
    test('later today is scheduled for today', () {
      final now = tz.TZDateTime(manila, 2026, 11, 28, 18, 0);
      final next = NotificationService.nextInstanceOf(
        const TimeOfDay(hour: 21, minute: 0),
        now,
      );
      expect(next, tz.TZDateTime(manila, 2026, 11, 28, 21, 0));
    });

    test('time already passed moves to tomorrow', () {
      final now = tz.TZDateTime(manila, 2026, 11, 28, 21, 30);
      final next = NotificationService.nextInstanceOf(
        const TimeOfDay(hour: 21, minute: 0),
        now,
      );
      expect(next, tz.TZDateTime(manila, 2026, 11, 29, 21, 0));
    });

    test('exactly at the time schedules the next day', () {
      final now = tz.TZDateTime(tz.UTC, 2026, 12, 31, 9, 0);
      final next = NotificationService.nextInstanceOf(
        const TimeOfDay(hour: 9, minute: 0),
        now,
      );
      expect(next, tz.TZDateTime(tz.UTC, 2027, 1, 1, 9, 0));
    });
  });

  group('weekly schedule', () {
    test('next Sunday 19:00 from a Wednesday', () {
      // 2026-12-02 is a Wednesday.
      final now = tz.TZDateTime(manila, 2026, 12, 2, 10, 0);
      final next = NotificationService.nextWeekly(
        DateTime.sunday,
        const TimeOfDay(hour: 19, minute: 0),
        now,
      );
      expect(next, tz.TZDateTime(manila, 2026, 12, 6, 19, 0));
    });

    test('on Sunday after 19:00 it moves to the following Sunday', () {
      final now = tz.TZDateTime(manila, 2026, 12, 6, 19, 30);
      final next = NotificationService.nextWeekly(
        DateTime.sunday,
        const TimeOfDay(hour: 19, minute: 0),
        now,
      );
      expect(next, tz.TZDateTime(manila, 2026, 12, 13, 19, 0));
    });

    test('on Sunday before 19:00 it is the same day', () {
      final now = tz.TZDateTime(manila, 2026, 12, 6, 9, 0);
      final next = NotificationService.nextWeekly(
        DateTime.sunday,
        const TimeOfDay(hour: 19, minute: 0),
        now,
      );
      expect(next, tz.TZDateTime(manila, 2026, 12, 6, 19, 0));
    });

    test('week starts Monday 00:00', () {
      final sunday = tz.TZDateTime(manila, 2026, 12, 6, 19, 0);
      expect(
        NotificationService.startOfWeek(sunday),
        tz.TZDateTime(manila, 2026, 11, 30),
      );
    });
  });

  group('weekly summary text', () {
    final from = DateTime(2026, 11, 30);
    final to = DateTime(2026, 12, 6, 19);

    test('counts only this week, most common check-in mood wins', () {
      final stats = NotificationService.weeklyStats(
        [
          _journal(DateTime(2026, 12, 1, 0, 14)),
          _journal(DateTime(2026, 12, 1, 20, 26)),
          _journal(DateTime(2026, 11, 29, 23, 59)), // last week
          _journal(DateTime(2026, 12, 6, 20)), // after the summary
        ],
        [
          _mood(DateTime(2026, 12, 1, 9), Mood.calm),
          _mood(DateTime(2026, 12, 3, 9), Mood.calm),
          _mood(DateTime(2026, 12, 4, 9), Mood.stressed),
        ],
        from: from,
        to: to,
      );
      expect(stats.entries, 2);
      expect(stats.checkIns, 3);
      expect(stats.topMood, Mood.calm);
      expect(
        NotificationService.weeklySummaryBody(stats),
        'This week: 2 journal entries and 3 check-ins. You felt mostly calm. Tap to look back.',
      );
    });

    test('singular wording, mood from journals when there are no check-ins', () {
      final stats = NotificationService.weeklyStats(
        [_journal(DateTime(2026, 12, 2, 8), mood: Mood.low)],
        const [],
        from: from,
        to: to,
      );
      expect(
        NotificationService.weeklySummaryBody(stats),
        'This week: 1 journal entry. You felt mostly low. Tap to look back.',
      );
    });

    test('a quiet week gets a kind message', () {
      final stats = NotificationService.weeklyStats(
        const [],
        const [],
        from: from,
        to: to,
      );
      expect(
        NotificationService.weeklySummaryBody(stats),
        "A quiet week. Whenever you're ready, Solace is here for you.",
      );
    });
  });
}
