// lib/services/notification_service.dart
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  NotificationService._();
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static bool _timeZoneReady = false;
  static Future<void>? _initInFlight;

  /// Called from main() before the app opens, and again (lazily) the first
  /// time reminders are synced if the start-up attempt did not finish.
  /// Safe to call repeatedly. It throws if the plugin cannot start, so the
  /// caller decides what to do; main() just logs it and carries on.
  static Future<void> init() {
    if (kIsWeb || _ready) return Future<void>.value();
    return _initInFlight ??= _initOnce().whenComplete(
      () => _initInFlight = null,
    );
  }

  static Future<void> _initOnce() async {
    // A time zone problem must not stop the plugin itself from starting.
    // Without the right zone reminders would fire at the wrong hour, so
    // scheduling is skipped in that case (see syncReminders).
    try {
      tzdata.initializeTimeZones();
      // The app targets Iraq, so use Baghdad time (UTC+3).
      tz.setLocalLocation(tz.getLocation('Asia/Baghdad'));
      _timeZoneReady = true;
    } catch (error) {
      _timeZoneReady = false;
      debugPrint('[notifications] time zone setup failed: $error');
    }
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );
    await _plugin.initialize(settings: settings);
    _ready = true;
  }

  /// Asks the user for notification permission (Android 13+ / iOS).
  /// Never throws: a failure just means "no permission".
  static Future<bool> requestPermission() async {
    if (kIsWeb) return false;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      final a = await android?.requestNotificationsPermission();
      final i = await ios?.requestPermissions(alert: true, badge: true, sound: true);
      return (a ?? i ?? false);
    } catch (error) {
      debugPrint('[notifications] permission request failed: $error');
      return false;
    }
  }

  /// Re-creates one daily notification per enabled reminder row
  /// (rows from ReminderRepository.loadAll()).
  static Future<void> syncReminders(List<Map<String, dynamic>> rows) async {
    if (kIsWeb) return;
    if (!_ready) {
      // The start-up attempt may have timed out; try once more, briefly.
      try {
        await init().timeout(const Duration(seconds: 5));
      } catch (error) {
        debugPrint('[notifications] not available, reminders not synced: $error');
        return;
      }
    }
    if (!_ready || !_timeZoneReady) return;
    await _plugin.cancelAll();
    for (final row in rows) {
      if (row['enabled'] != true) continue;
      final parts = (row['time_of_day']?.toString() ?? '').split(':');
      if (parts.length < 2) continue;
      final hour = int.tryParse(parts[0]);
      final minute = int.tryParse(parts[1]);
      if (hour == null || minute == null) continue;

      final now = tz.TZDateTime.now(tz.local);
      var when = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
      if (when.isBefore(now)) when = when.add(const Duration(days: 1));

      await _plugin.zonedSchedule(
        id: row['id'].toString().hashCode & 0x7fffffff,
        title: 'Asthma Care',
        body: row['title']?.toString() ?? '',
        scheduledDate: when,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'reminders',
            'Reminders',
            channelDescription: 'Daily medication and check reminders',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time, // repeats daily
      );
    }
  }
}