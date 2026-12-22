import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Schedules reminder notifications through Android's alarm manager.
class ReminderService {
  static const _channelId = 'buffy_reminders';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;

  bool get isReady => _ready;

  Future<void> init() async {
    tzdata.initializeTimeZones();
    // The app passes UTC instants, so the timezone database only needs UTC.
    tz.setLocalLocation(tz.getLocation('UTC'));
    try {
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      );
      await _plugin.initialize(settings: settings);
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  /// Asks for notification and exact-alarm permission, when the system asks.
  Future<void> requestPermissions() async {
    if (!_ready) return;
    try {
      await _android?.requestNotificationsPermission();
      await _android?.requestExactAlarmsPermission();
    } catch (_) {}
  }

  Future<bool> canScheduleExact() async {
    if (!_ready) return false;
    try {
      return await _android?.canScheduleExactNotifications() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Schedules one notification. Returns the mode it used.
  Future<String> schedule(int id, String title, DateTime when) async {
    if (!_ready) return 'unavailable';
    final exact = await canScheduleExact();
    await _plugin.zonedSchedule(
      id: id,
      title: 'Reminder',
      body: title,
      scheduledDate: tz.TZDateTime.from(when.toUtc(), tz.local),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Reminders',
          channelDescription: 'Timed reminders from Buffy',
          importance: Importance.max,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
    );
    return exact ? 'exact' : 'inexact';
  }

  Future<void> cancel(int id) async {
    if (!_ready) return;
    await _plugin.cancel(id: id);
  }
}
