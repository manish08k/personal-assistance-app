import 'dart:typed_data';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest_all.dart' as tzdata;

class NotificationService {
  static final NotificationService _i = NotificationService._();
  factory NotificationService() => _i;
  NotificationService._();

  final FlutterLocalNotificationsPlugin plugin = FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    tzdata.initializeTimeZones();
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: android);
    await plugin.initialize(settings);

    const channel = AndroidNotificationChannel(
      'reminders_channel',
      'Reminders',
      description: 'Reminder alarms',
      importance: Importance.max,
      playSound: true,
    );
    final androidPlugin =
        plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(channel);

    // Without these, scheduleReminder() below can succeed silently while the
    // OS quietly refuses to ever show the notification (Android 13+ requires
    // POST_NOTIFICATIONS; Android 12+ requires the exact-alarm permission to
    // actually fire at the requested time instead of being dropped/delayed).
    await androidPlugin?.requestNotificationsPermission();
    await androidPlugin?.requestExactAlarmsPermission();
  }

  Future<void> scheduleReminder({
    required String id,
    required String title,
    required DateTime when,
    bool vibrate = true,
  }) async {
    final androidDetails = AndroidNotificationDetails(
      'reminders_channel',
      'Reminders',
      channelDescription: 'Reminder alarms',
      importance: Importance.max,
      priority: Priority.high,
      fullScreenIntent: true,
      ongoing: true,
      autoCancel: false,
      category: AndroidNotificationCategory.alarm,
      vibrationPattern: vibrate ? Int64List.fromList([0, 500, 250, 500]) : null,
      actions: const [
        AndroidNotificationAction('done', 'Done'),
        AndroidNotificationAction('snooze', 'Snooze'),
        AndroidNotificationAction('open', 'Open App'),
      ],
    );
    await plugin.zonedSchedule(
      id.hashCode,
      title,
      'Tap for details',
      tz.TZDateTime.from(when, tz.local),
      NotificationDetails(android: androidDetails),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    ).catchError((Object e) async {
      // If exact-alarm permission was denied, still schedule something
      // (slightly inexact) rather than failing the whole reminder.
      await plugin.zonedSchedule(
        id.hashCode,
        title,
        'Tap for details',
        tz.TZDateTime.from(when, tz.local),
        NotificationDetails(android: androidDetails),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    });
  }

  Future<void> cancel(String id) => plugin.cancel(id.hashCode);
}
