import 'package:flutter_test/flutter_test.dart';
import 'package:personal_health_records/models/appointment.dart';
import 'package:personal_health_records/models/medication.dart';
import 'package:personal_health_records/services/notification_planner.dart';

void main() {
  final now = DateTime(2026, 12, 13, 9, 30);
  final created = DateTime.utc(2026, 12, 1);

  Medication med(
    String id, {
    MedicationStatus status = MedicationStatus.current,
  }) => Medication(
    id: id,
    name: 'Secret-$id',
    strength: '10 mg',
    startDate: DateTime.utc(2026, 12, 1),
    status: status,
    createdAt: created,
    updatedAt: created,
  );

  ReminderSchedule schedule(
    String id,
    String medId,
    List<DoseTime> times, {
    bool paused = false,
  }) => ReminderSchedule(
    id: id,
    medicationId: medId,
    times: times,
    startDate: DateTime.utc(2026, 12, 1),
    paused: paused,
    createdAt: created,
    updatedAt: created,
  );

  Appointment appt(String id, DateTime startsAt, {int? remind = 60}) =>
      Appointment(
        id: id,
        title: 'Eye exam',
        provider: 'Dr Private',
        startsAt: startsAt,
        reminderMinutes: remind,
        createdAt: created,
        updatedAt: created,
      );

  String fmt(DateTime t) => '${t.hour}:${t.minute.toString().padLeft(2, '0')}';

  test('skips past doses today and plans the next 7 days', () {
    final plan = planNotifications(
      now: now,
      medications: [med('a')],
      schedules: [
        schedule('s', 'a', const [DoseTime(8, 0), DoseTime(20, 0)]),
      ],
      appointments: const [],
      formatTime: fmt,
    );
    // Today 20:00, then 8:00 and 20:00 on each of the next 7 days.
    expect(plan.length, 15);
    expect(plan.first.at, DateTime(2026, 12, 13, 20));
    expect(plan.every((p) => p.at.isAfter(now)), isTrue);
    expect(plan.map((p) => p.id), List.generate(15, (i) => i + 1));
    expect(plan.first.route, '/today');
  });

  test('groups doses at the same minute and never names medications', () {
    final plan = planNotifications(
      now: now,
      medications: [med('a'), med('b')],
      schedules: [
        schedule('s1', 'a', const [DoseTime(20, 0)]),
        schedule('s2', 'b', const [DoseTime(20, 0)]),
      ],
      appointments: const [],
      formatTime: fmt,
    );
    expect(plan.first.body, contains('2 doses scheduled at 20:00'));
    for (final p in plan) {
      expect(p.title, 'Medication reminder');
      expect('${p.title} ${p.body}', isNot(contains('Secret')));
      expect(p.body, isNot(contains('10 mg')));
    }
  });

  test('ignores paused schedules and discontinued medications', () {
    final plan = planNotifications(
      now: now,
      medications: [
        med('a'),
        med('b', status: MedicationStatus.discontinued),
      ],
      schedules: [
        schedule('s1', 'a', const [DoseTime(20, 0)], paused: true),
        schedule('s2', 'b', const [DoseTime(20, 0)]),
      ],
      appointments: const [],
    );
    expect(plan, isEmpty);
  });

  test('appointment reminders are general and open the appointment', () {
    final plan = planNotifications(
      now: now,
      medications: const [],
      schedules: const [],
      appointments: [
        appt('x', DateTime(2026, 12, 13, 15)),
        appt('past', DateTime(2026, 12, 13, 10)), // reminder at 9:00 passed
        appt('none', DateTime(2026, 12, 14, 15), remind: null),
      ],
      formatTime: fmt,
    );
    expect(plan.length, 1);
    expect(plan.single.title, 'Appointment reminder');
    expect(plan.single.at, DateTime(2026, 12, 13, 14));
    expect(plan.single.body, 'You have an appointment today at 15:00.');
    expect(plan.single.body, isNot(contains('Eye exam')));
    expect(plan.single.body, isNot(contains('Dr Private')));
    expect(plan.single.route, '/appointments/x/edit');
  });

  test('caps the plan below the iOS pending limit, earliest first', () {
    final times = [for (var h = 0; h < 24; h++) DoseTime(h, 45)];
    final plan = planNotifications(
      now: now,
      medications: [med('a')],
      schedules: [schedule('s', 'a', times)],
      appointments: const [],
    );
    expect(plan.length, maxPendingNotifications);
    for (var i = 1; i < plan.length; i++) {
      expect(plan[i].at.isAfter(plan[i - 1].at), isTrue);
    }
  });
}
