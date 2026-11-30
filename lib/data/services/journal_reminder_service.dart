import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Daily journal reminder as a local notification, repeating every day at
/// the chosen local time. Scheduled on the device, so it works offline and
/// survives app restarts and reboots.
class JournalReminderService {
  JournalReminderService([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _ready = false;

  static const _reminderId = 7001;
  static const _channelId = 'journal_reminder';

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Call once at start-up. Never throws: reminders simply stay off if the
  /// platform is unsupported.
  Future<void> init() async {
    if (_ready || kIsWeb) return;
    try {
      tzdata.initializeTimeZones();
      try {
        final zone = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(zone.identifier));
      } catch (_) {
        // Unknown zone id: fall back to UTC offset matching (rare).
        tz.setLocalLocation(tz.UTC);
      }
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );
      _ready = true;
    } catch (e) {
      debugPrint('Journal reminders unavailable: $e');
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

  /// Schedules (or reschedules) the daily reminder at [time] local time.
  Future<void> scheduleDaily(TimeOfDay time) async {
    if (!_ready) return;
    await _plugin.cancel(id: _reminderId);
    await _plugin.zonedSchedule(
      id: _reminderId,
      scheduledDate: nextInstanceOf(time, tz.TZDateTime.now(tz.local)),
      title: 'A quiet moment for you',
      body: 'How was your day? Take a few minutes to write in Solace.',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Journal reminders',
          channelDescription: 'Your daily reminder to write in your journal',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
      ),
      // Inexact is fine for a gentle nudge and needs no exact-alarm permission.
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> cancel() async {
    if (!_ready) return;
    await _plugin.cancel(id: _reminderId);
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
}
