import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:solace/data/services/journal_reminder_service.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(tzdata.initializeTimeZones);

  test('reminder later today is scheduled for today', () {
    final manila = tz.getLocation('Asia/Manila');
    final now = tz.TZDateTime(manila, 2026, 11, 28, 18, 0);
    final next = JournalReminderService.nextInstanceOf(
      const TimeOfDay(hour: 21, minute: 0),
      now,
    );
    expect(next, tz.TZDateTime(manila, 2026, 11, 28, 21, 0));
  });

  test('reminder time already passed moves to tomorrow', () {
    final manila = tz.getLocation('Asia/Manila');
    final now = tz.TZDateTime(manila, 2026, 11, 28, 21, 30);
    final next = JournalReminderService.nextInstanceOf(
      const TimeOfDay(hour: 21, minute: 0),
      now,
    );
    expect(next, tz.TZDateTime(manila, 2026, 11, 29, 21, 0));
  });

  test('exactly at the reminder time schedules the next day', () {
    final utc = tz.UTC;
    final now = tz.TZDateTime(utc, 2026, 12, 31, 9, 0);
    final next = JournalReminderService.nextInstanceOf(
      const TimeOfDay(hour: 9, minute: 0),
      now,
    );
    expect(next, tz.TZDateTime(utc, 2027, 1, 1, 9, 0));
  });
}
