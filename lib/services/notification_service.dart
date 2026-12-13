import '../models/medication.dart';

/// Whether reminder notifications can reach the user on this device.
enum NotificationAvailability { enabled, permissionDenied, unsupported }

/// Delivers reminder notifications. Kept behind an interface so the app can
/// say plainly when notifications are off or cannot be confirmed (SRS 3.5).
abstract class NotificationService {
  Future<NotificationAvailability> availability();
  Future<bool> requestPermission();
  Future<void> sync(List<Medication> meds, List<ReminderSchedule> schedules);
}

/// Used on the web and until device notifications are set up: reminders
/// appear in the app's Today list only.
class InAppOnlyNotificationService implements NotificationService {
  const InAppOnlyNotificationService();
  @override
  Future<NotificationAvailability> availability() async =>
      NotificationAvailability.unsupported;
  @override
  Future<bool> requestPermission() async => false;
  @override
  Future<void> sync(List<Medication> meds, List<ReminderSchedule> s) async {}
}

String availabilityMessage(NotificationAvailability a) => switch (a) {
  NotificationAvailability.enabled =>
    'Notifications are on. Delivery depends on your device settings and '
        'cannot be confirmed by the app.',
  NotificationAvailability.permissionDenied =>
    'Notifications are turned off for this app, so you will not get '
        'alerts. Reminders still appear on the Today screen.',
  NotificationAvailability.unsupported =>
    'This version does not send notifications yet. Reminders appear on '
        'the Today screen only, so check it at your scheduled times.',
};
