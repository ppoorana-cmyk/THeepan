/// Appointments (SRS 3.7). The user records them and chooses a reminder.
library;

enum AppointmentStatus {
  scheduled('Scheduled'),
  completed('Completed'),
  cancelled('Cancelled');

  const AppointmentStatus(this.label);
  final String label;
}

/// How long before the appointment to remind. Null means no reminder.
const reminderChoices = <int?>[null, 15, 60, 120, 1440, 2880];

String reminderLabel(int? minutes) => switch (minutes) {
  null => 'No reminder',
  < 60 => '$minutes minutes before',
  60 => '1 hour before',
  < 1440 => '${minutes ~/ 60} hours before',
  1440 => '1 day before',
  _ => '${minutes ~/ 1440} days before',
};

class Appointment {
  const Appointment({
    required this.id,
    required this.title,
    required this.provider,
    required this.startsAt,
    this.location = '',
    this.notes = '',
    this.reminderMinutes = 1440,
    this.status = AppointmentStatus.scheduled,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;

  /// What it is for, e.g. "Eye exam" or "Annual check-up".
  final String title;
  final String provider;
  final DateTime startsAt;
  final String location;
  final String notes;
  final int? reminderMinutes;
  final AppointmentStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;

  DateTime? get remindAt => reminderMinutes == null
      ? null
      : startsAt.subtract(Duration(minutes: reminderMinutes!));

  bool isUpcoming(DateTime now) =>
      status == AppointmentStatus.scheduled && startsAt.isAfter(now);

  /// True once the reminder time has passed and the appointment hasn't.
  bool reminderDue(DateTime now) {
    final r = remindAt;
    return r != null && isUpcoming(now) && !now.isBefore(r);
  }

  Appointment copyWith({AppointmentStatus? status, DateTime? updatedAt}) =>
      Appointment(
        id: id,
        title: title,
        provider: provider,
        startsAt: startsAt,
        location: location,
        notes: notes,
        reminderMinutes: reminderMinutes,
        status: status ?? this.status,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, dynamic> toMap() => {
    'title': title,
    'provider': provider,
    'startsAt': startsAt.toUtc().millisecondsSinceEpoch,
    'location': location,
    'notes': notes,
    'reminderMinutes': reminderMinutes,
    'status': status.name,
    'createdAt': createdAt.toUtc().millisecondsSinceEpoch,
    'updatedAt': updatedAt.toUtc().millisecondsSinceEpoch,
  };

  factory Appointment.fromMap(String id, Map<String, dynamic> m) {
    DateTime t(Object? v) =>
        DateTime.fromMillisecondsSinceEpoch(v is int ? v : 0, isUtc: true);
    return Appointment(
      id: id,
      title: m['title'] as String? ?? '',
      provider: m['provider'] as String? ?? '',
      startsAt: t(m['startsAt']),
      location: m['location'] as String? ?? '',
      notes: m['notes'] as String? ?? '',
      reminderMinutes: m['reminderMinutes'] as int?,
      status: AppointmentStatus.values.firstWhere(
        (s) => s.name == m['status'],
        orElse: () => AppointmentStatus.scheduled,
      ),
      createdAt: t(m['createdAt']),
      updatedAt: t(m['updatedAt']),
    );
  }
}
