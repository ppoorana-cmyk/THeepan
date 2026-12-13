import '../models/appointment.dart';
import '../models/medication.dart';

/// Whether reminder notifications can reach the user on this device.
enum NotificationAvailability { enabled, permissionDenied, unsupported }

/// Delivers reminder notifications. Kept behind an interface so the app can
/// say plainly when notifications are off or cannot be confirmed (SRS 3.5).
abstract class NotificationService {
  Future<NotificationAvailability> availability();
  Future<bool> requestPermission();

  /// Replaces all pending notifications with the current plan.
  Future<void> sync({
    required List<Medication> medications,
    required List<ReminderSchedule> schedules,
    required List<Appointment> appointments,
  });

  /// Removes every pending notification (sign-out, account deletion).
  Future<void> clear();
}

/// Used on the web and desktop: reminders appear in the app only.
class InAppOnlyNotificationService implements NotificationService {
  const InAppOnlyNotificationService();
  @override
  Future<NotificationAvailability> availability() async =>
      NotificationAvailability.unsupported;
  @override
  Future<bool> requestPermission() async => false;
  @override
  Future<void> sync({
    required List<Medication> medications,
    required List<ReminderSchedule> schedules,
    required List<Appointment> appointments,
  }) async {}
  @override
  Future<void> clear() async {}
}

String availabilityMessage(NotificationAvailability a) => switch (a) {
  NotificationAvailability.enabled =>
    'Notifications are on. Delivery depends on your device settings (for '
        'example battery saving or Do Not Disturb) and cannot be confirmed by '
        'the app, and alerts can arrive a few minutes late.',
  NotificationAvailability.permissionDenied =>
    'Notifications are turned off for this app, so you will not get '
        'alerts. Reminders still appear on the Today screen.',
  NotificationAvailability.unsupported =>
    'Phone notifications are available in the Android and iOS apps. Here, '
        'reminders appear on the Today screen only, so check it at your '
        'scheduled times.',
};
