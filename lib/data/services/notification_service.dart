import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/journal_entry.dart';
import '../models/mood.dart';
import '../models/mood_entry.dart';

/// Where a tapped notification should take the user.
enum NotificationTarget { journal, mood, home }

/// The notification preferences to apply (from the Notifications screen).
class NotificationPrefs {
  const NotificationPrefs({
    required this.dailyReminder,
    required this.reminderTime,
    required this.weeklySummary,
    required this.gentleNudges,
    this.hideDetails = false,
  });

  final bool dailyReminder;
  final TimeOfDay reminderTime;
  final bool weeklySummary;
  final bool gentleNudges;

  /// "Hide entry previews" is on: notifications carry no counts or moods.
  final bool hideDetails;

  bool get anyEnabled => dailyReminder || weeklySummary || gentleNudges;
}

/// All of Solace's notifications, scheduled on the device as local
/// notifications (no server needed, works offline, survives reboots):
///  - daily reminder: every day at the chosen time;
///  - weekly summary: Sunday at 19:00, with the week's real numbers;
///  - gentle nudges: three short pauses a week (Tue, Thu, Sat).
class NotificationService {
  NotificationService([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _ready = false;

  final _taps = StreamController<NotificationTarget>.broadcast();
  NotificationTarget? _launchTarget;

  static const _dailyId = 7001; // same id as the old journal reminder
  static const _weeklyIds = [7101, 7102, 7103, 7104];
  static const _nudgeIds = [7201, 7202, 7203];

  /// Weekly summary: Sunday evening.
  static const summaryWeekday = DateTime.sunday;
  static const summaryTime = TimeOfDay(hour: 19, minute: 0);

  /// Gentle nudges: weekday + local time + message.
  static const nudges = <({int weekday, TimeOfDay time, String title, String body})>[
    (
      weekday: DateTime.tuesday,
      time: TimeOfDay(hour: 15, minute: 0),
      title: 'Pause for a breath',
      body: 'One slow breath in, one slow breath out. How are you, really?',
    ),
    (
      weekday: DateTime.thursday,
      time: TimeOfDay(hour: 11, minute: 30),
      title: 'A tiny check-in',
      body: 'Unclench your jaw, drop your shoulders. A mood check-in takes ten seconds.',
    ),
    (
      weekday: DateTime.saturday,
      time: TimeOfDay(hour: 16, minute: 30),
      title: 'Be kind to yourself',
      body: "You're allowed to rest. Even five quiet minutes count.",
    ),
  ];

  /// Taps on notifications while the app is running.
  Stream<NotificationTarget> get taps => _taps.stream;

  /// The notification that launched the app, if any (returned once).
  NotificationTarget? takeLaunchTarget() {
    final t = _launchTarget;
    _launchTarget = null;
    return t;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Call once at start-up. Never throws: notifications simply stay off if
  /// the platform is unsupported.
  Future<void> init() async {
    if (_ready || kIsWeb) return;
    try {
      tzdata.initializeTimeZones();
      try {
        final zone = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(zone.identifier));
      } catch (_) {
        // Unknown zone id: fall back to UTC (rare).
        tz.setLocalLocation(tz.UTC);
      }
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
        onDidReceiveNotificationResponse: (r) {
          final target = _parse(r.payload);
          if (target != null) _taps.add(target);
        },
      );
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        _launchTarget = _parse(launch!.notificationResponse?.payload);
      }
      _ready = true;
    } catch (e) {
      debugPrint('Notifications unavailable: $e');
    }
  }

  /// Whether the system currently lets Solace show notifications.
  Future<bool> notificationsAllowed() async {
    if (!_ready) return false;
    return await _android?.areNotificationsEnabled() ?? true;
  }

  /// Asks for notification permission (Android 13+). Returns true if allowed.
  Future<bool> requestPermission() async {
    if (!_ready) return false;
    final granted = await _android?.requestNotificationsPermission();
    return granted ?? await notificationsAllowed();
  }

  /// Brings every scheduled notification in line with [prefs]. Safe to call
  /// often; the weekly summary text is recomputed from [journals] and
  /// [moods] each time.
  Future<void> sync({
    required bool signedIn,
    required NotificationPrefs prefs,
    required List<JournalEntry> journals,
    required List<MoodEntry> moods,
  }) async {
    if (!_ready) return;
    final allowed = signedIn && await notificationsAllowed();
    final now = tz.TZDateTime.now(tz.local);

    // Daily reminder.
    await _plugin.cancel(id: _dailyId);
    if (allowed && prefs.dailyReminder) {
      await _plugin.zonedSchedule(
        id: _dailyId,
        scheduledDate: nextInstanceOf(prefs.reminderTime, now),
        title: 'A quiet moment for you',
        body: 'How was your day? Take a few minutes to write in Solace.',
        payload: NotificationTarget.journal.name,
        notificationDetails: _details(
          'journal_reminder',
          'Daily reminder',
          'Your daily reminder to write or check in',
        ),
        // Inexact is fine for a gentle nudge and needs no exact-alarm permission.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }

    // Weekly summary: the next one carries this week's real numbers (kept
    // current because sync runs whenever entries change); a few more weeks
    // are queued with a generic text in case the app isn't opened.
    for (final id in _weeklyIds) {
      await _plugin.cancel(id: id);
    }
    if (allowed && prefs.weeklySummary) {
      var at = nextWeekly(summaryWeekday, summaryTime, now);
      for (var i = 0; i < _weeklyIds.length; i++) {
        final weekStart = startOfWeek(at);
        final body = i == 0 && !prefs.hideDetails
            ? weeklySummaryBody(
                weeklyStats(journals, moods, from: weekStart, to: at),
              )
            : genericWeeklyBody;
        await _plugin.zonedSchedule(
          id: _weeklyIds[i],
          scheduledDate: at,
          title: 'Your week in Solace',
          body: body,
          payload: NotificationTarget.mood.name,
          notificationDetails: _details(
            'weekly_summary',
            'Weekly summary',
            'A calm look back at your week, every Sunday evening',
            // Mentions how the week went: hidden on a locked screen when the
            // phone is set to hide sensitive notification content.
            private: true,
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
        at = at.add(const Duration(days: 7));
      }
    }

    // Gentle nudges, repeating weekly.
    for (final id in _nudgeIds) {
      await _plugin.cancel(id: id);
    }
    if (allowed && prefs.gentleNudges) {
      for (var i = 0; i < nudges.length; i++) {
        final n = nudges[i];
        await _plugin.zonedSchedule(
          id: _nudgeIds[i],
          scheduledDate: nextWeekly(n.weekday, n.time, now),
          title: n.title,
          body: n.body,
          payload: NotificationTarget.home.name,
          notificationDetails: _details(
            'gentle_nudges',
            'Gentle nudges',
            'Occasional kind reminders to pause',
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        );
      }
    }
  }

  /// Cancels everything Solace scheduled (e.g. on sign-out).
  Future<void> cancelAll() async {
    if (!_ready) return;
    await _plugin.cancelAll();
  }

  static NotificationDetails _details(
    String id,
    String name,
    String desc, {
    bool private = false,
  }) => NotificationDetails(
    android: AndroidNotificationDetails(
      id,
      name,
      channelDescription: desc,
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      visibility: private ? NotificationVisibility.private : null,
    ),
  );

  static NotificationTarget? _parse(String? payload) {
    for (final t in NotificationTarget.values) {
      if (t.name == payload) return t;
    }
    return null;
  }

  /// Next occurrence of [time] strictly after [now], in [now]'s zone.
  @visibleForTesting
  static tz.TZDateTime nextInstanceOf(TimeOfDay time, tz.TZDateTime now) {
    var at = tz.TZDateTime(
      now.location,
      now.year,
      now.month,
      now.day,
      time.hour,
      time.minute,
    );
    if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
    return at;
  }

  /// Next [weekday] (DateTime.monday..sunday) at [time], strictly after [now].
  @visibleForTesting
  static tz.TZDateTime nextWeekly(
    int weekday,
    TimeOfDay time,
    tz.TZDateTime now,
  ) {
    var at = nextInstanceOf(time, now);
    while (at.weekday != weekday) {
      at = at.add(const Duration(days: 1));
    }
    return at;
  }

  /// Monday 00:00 of the week containing [at].
  @visibleForTesting
  static tz.TZDateTime startOfWeek(tz.TZDateTime at) {
    final day = tz.TZDateTime(at.location, at.year, at.month, at.day);
    return day.subtract(Duration(days: at.weekday - DateTime.monday));
  }

  @visibleForTesting
  static ({int entries, int checkIns, Mood? topMood}) weeklyStats(
    List<JournalEntry> journals,
    List<MoodEntry> moods, {
    required DateTime from,
    required DateTime to,
  }) {
    bool inWeek(DateTime d) => !d.isBefore(from) && d.isBefore(to);
    final weekJournals = journals.where((j) => inWeek(j.createdAt)).toList();
    final weekMoods = moods.where((m) => inWeek(m.date)).toList();
    final counts = <Mood, int>{};
    for (final m in weekMoods) {
      counts[m.mood] = (counts[m.mood] ?? 0) + 1;
    }
    if (counts.isEmpty) {
      for (final j in weekJournals) {
        final mood = j.mood;
        if (mood != null) counts[mood] = (counts[mood] ?? 0) + 1;
      }
    }
    Mood? top;
    counts.forEach((mood, n) {
      final best = top == null ? 0 : counts[top]!;
      if (n > best || (n == best && mood.score > top!.score)) top = mood;
    });
    return (
      entries: weekJournals.length,
      checkIns: weekMoods.length,
      topMood: top,
    );
  }

  /// Weekly summary text with no details (also used for later weeks).
  static const genericWeeklyBody =
      'Take a moment to look back on your week in Solace.';

  @visibleForTesting
  static String weeklySummaryBody(
    ({int entries, int checkIns, Mood? topMood}) s,
  ) {
    if (s.entries == 0 && s.checkIns == 0) {
      return "A quiet week. Whenever you're ready, Solace is here for you.";
    }
    String count(int n, String one, String many) =>
        '$n ${n == 1 ? one : many}';
    final parts = <String>[
      if (s.entries > 0) count(s.entries, 'journal entry', 'journal entries'),
      if (s.checkIns > 0) count(s.checkIns, 'check-in', 'check-ins'),
    ];
    final mood = s.topMood == null
        ? ''
        : ' You felt mostly ${s.topMood!.label.toLowerCase()}.';
    return 'This week: ${parts.join(' and ')}.$mood Tap to look back.';
  }
}
