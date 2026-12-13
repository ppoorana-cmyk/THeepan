import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/appointment.dart';
import '../models/medication.dart';
import 'notification_planner.dart';
import 'notification_service.dart';

/// Phone notifications on Android and iOS (SRS 3.5, 3.7).
///
/// Notifications are scheduled on the device for the next week and replaced
/// whenever reminders or appointments change or the app opens. They use
/// inexact timing on Android, so no special alarm permission is needed;
/// alerts may arrive a few minutes late.
class LocalNotificationService implements NotificationService {
  LocalNotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  Future<void>? _ready;

  /// Set by the app to open a screen when a notification is tapped.
  void Function(String route)? onOpen;

  static const _channel = AndroidNotificationDetails(
    'reminders',
    'Reminders',
    channelDescription: 'Medication and appointment reminders you set up',
    importance: Importance.high,
    priority: Priority.high,
    // Hide the text on the lock screen until the phone is unlocked.
    visibility: NotificationVisibility.private,
    category: AndroidNotificationCategory.reminder,
  );
  static const _details = NotificationDetails(
    android: _channel,
    iOS: DarwinNotificationDetails(),
  );

  Future<void> _init() => _ready ??= () async {
    tzdata.initializeTimeZones();
    try {
      final local = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(local.identifier));
    } catch (_) {
      // Fall back to UTC offsets via the device clock.
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) {
        final route = r.payload;
        if (route != null && route.startsWith('/')) onOpen?.call(route);
      },
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    final route = launch?.notificationResponse?.payload;
    if ((launch?.didNotificationLaunchApp ?? false) &&
        route != null &&
        route.startsWith('/')) {
      // Let the first frame build before navigating.
      Future<void>.delayed(Duration.zero, () => onOpen?.call(route));
    }
  }();

  /// Call once at start-up so taps on notifications open the right screen.
  Future<void> start() => _init();

  @override
  Future<NotificationAvailability> availability() async {
    await _init();
    bool? on;
    if (defaultTargetPlatform == TargetPlatform.android) {
      on = await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.areNotificationsEnabled();
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      final p = await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.checkPermissions();
      on = p?.isEnabled;
    }
    if (on == null) return NotificationAvailability.unsupported;
    return on
        ? NotificationAvailability.enabled
        : NotificationAvailability.permissionDenied;
  }

  @override
  Future<bool> requestPermission() async {
    await _init();
    if (defaultTargetPlatform == TargetPlatform.android) {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission() ??
          false;
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, sound: true, badge: false) ??
          false;
    }
    return false;
  }

  @override
  Future<void> sync({
    required List<Medication> medications,
    required List<ReminderSchedule> schedules,
    required List<Appointment> appointments,
  }) async {
    await _init();
    final plan = planNotifications(
      now: DateTime.now(),
      medications: medications,
      schedules: schedules,
      appointments: appointments,
    );
    await _plugin.cancelAllPendingNotifications();
    for (final n in plan) {
      await _plugin.zonedSchedule(
        id: n.id,
        scheduledDate: tz.TZDateTime.from(n.at, tz.local),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: n.title,
        body: n.body,
        payload: n.route,
      );
    }
  }

  @override
  Future<void> clear() async {
    await _init();
    await _plugin.cancelAll();
  }
}
