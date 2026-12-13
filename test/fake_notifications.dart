import 'package:personal_health_records/models/appointment.dart';
import 'package:personal_health_records/models/medication.dart';
import 'package:personal_health_records/services/notification_planner.dart';
import 'package:personal_health_records/services/notification_service.dart';

/// Records what would be scheduled on a phone.
class FakeNotificationService implements NotificationService {
  bool granted = true;
  int permissionRequests = 0;
  int clears = 0;
  List<PlannedNotification> pending = const [];

  @override
  Future<NotificationAvailability> availability() async => granted
      ? NotificationAvailability.enabled
      : NotificationAvailability.permissionDenied;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return granted;
  }

  @override
  Future<void> sync({
    required List<Medication> medications,
    required List<ReminderSchedule> schedules,
    required List<Appointment> appointments,
  }) async {
    pending = planNotifications(
      now: DateTime.now(),
      medications: medications,
      schedules: schedules,
      appointments: appointments,
    );
  }

  @override
  Future<void> clear() async {
    clears++;
    pending = const [];
  }
}
