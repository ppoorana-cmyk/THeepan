import 'package:flutter_test/flutter_test.dart';
import 'package:personal_health_records/models/medication.dart';

final t0 = DateTime.utc(2026, 1, 1);

Medication med(
  String id, {
  MedicationStatus status = MedicationStatus.current,
  String name = 'Med',
}) => Medication(
  id: id,
  name: name,
  startDate: t0,
  status: status,
  createdAt: t0,
  updatedAt: t0,
);

ReminderSchedule rem(
  String id,
  String medId, {
  List<DoseTime> times = const [DoseTime(8, 0)],
  Frequency frequency = Frequency.daily,
  Set<int> weekdays = const {},
  int everyN = 2,
  DateTime? start,
  DateTime? end,
  bool paused = false,
}) => ReminderSchedule(
  id: id,
  medicationId: medId,
  times: times,
  frequency: frequency,
  weekdays: weekdays,
  everyNDays: everyN,
  startDate: start ?? DateTime.utc(2026, 1, 5), // a Monday
  endDate: end,
  paused: paused,
  createdAt: t0,
  updatedAt: t0,
);

void main() {
  group('occursOn', () {
    test('daily within the date range', () {
      final r = rem('r', 'm', end: DateTime.utc(2026, 1, 10));
      expect(r.occursOn(DateTime(2026, 1, 4)), isFalse);
      expect(r.occursOn(DateTime(2026, 1, 5, 23, 59)), isTrue);
      expect(r.occursOn(DateTime(2026, 1, 10)), isTrue);
      expect(r.occursOn(DateTime(2026, 1, 11)), isFalse);
    });
    test('weekdays', () {
      final r = rem(
        'r',
        'm',
        frequency: Frequency.weekdays,
        weekdays: {DateTime.monday, DateTime.friday},
      );
      expect(r.occursOn(DateTime(2026, 1, 5)), isTrue); // Mon
      expect(r.occursOn(DateTime(2026, 1, 6)), isFalse); // Tue
      expect(r.occursOn(DateTime(2026, 1, 9)), isTrue); // Fri
    });
    test('every N days counts from the start date', () {
      final r = rem('r', 'm', frequency: Frequency.everyNDays, everyN: 3);
      expect(r.occursOn(DateTime(2026, 1, 5)), isTrue);
      expect(r.occursOn(DateTime(2026, 1, 6)), isFalse);
      expect(r.occursOn(DateTime(2026, 1, 8)), isTrue);
    });
  });

  test('summary reads plainly', () {
    final r = rem(
      'r',
      'm',
      times: const [DoseTime(20, 0), DoseTime(8, 0)],
      frequency: Frequency.weekdays,
      weekdays: {3, 1},
    );
    expect(
      r.summary(
        (t) => '${t.hour}:${t.minute.toString().padLeft(2, '0')}',
        (d) => '${d.month}/${d.day}',
      ),
      'Every Mon, Wed at 8:00, 20:00 (2 reminders a day), starting 1/5.',
    );
  });

  test('problems are reported in plain language', () {
    expect(
      rem('r', 'm', times: const []).problems(),
      contains('Add at least one reminder time.'),
    );
    expect(
      rem('r', 'm', times: const [DoseTime(8, 0), DoseTime(8, 0)]).problems(),
      contains('Two reminder times are the same.'),
    );
    expect(
      rem('r', 'm', frequency: Frequency.weekdays).problems(),
      contains('Choose at least one day of the week.'),
    );
    expect(
      rem('r', 'm', end: DateTime.utc(2025)).problems(),
      contains('The end date is before the start date.'),
    );
    expect(rem('r', 'm').problems(), isEmpty);
  });

  test('round-trips through maps', () {
    final r = rem(
      'r',
      'm',
      times: const [DoseTime(7, 30)],
      frequency: Frequency.weekdays,
      weekdays: {2, 4},
      end: DateTime.utc(2026, 2, 1),
      paused: true,
    );
    final r2 = ReminderSchedule.fromMap('r', r.toMap());
    expect(r2.times, [const DoseTime(7, 30)]);
    expect(r2.weekdays, {2, 4});
    expect(r2.paused, isTrue);
    expect(r2.endDate, DateTime.utc(2026, 2, 1));

    final m = Medication(
      id: 'm',
      name: 'Amoxicillin',
      strength: '500 mg',
      form: MedicationForm.capsule,
      startDate: t0,
      status: MedicationStatus.paused,
      createdAt: t0,
      updatedAt: t0,
    );
    final m2 = Medication.fromMap('m', m.toMap());
    expect(m2.displayName, 'Amoxicillin 500 mg');
    expect(m2.form, MedicationForm.capsule);
    expect(m2.status, MedicationStatus.paused);
  });

  group('dosesOn', () {
    final day = DateTime(2026, 1, 5);
    final meds = [
      med('a', name: 'Alpha'),
      med('b', name: 'Beta'),
      med('p', status: MedicationStatus.paused),
      med('d', status: MedicationStatus.discontinued),
    ];
    final schedules = [
      rem('ra', 'a', times: const [DoseTime(20, 0), DoseTime(8, 0)]),
      rem('rb', 'b', times: const [DoseTime(8, 0)]),
      rem('rpaused', 'a', times: const [DoseTime(12, 0)], paused: true),
      rem('rp', 'p'),
      rem('rd', 'd'),
      rem('rx', 'missing'),
    ];

    test('only current medications with active reminders, sorted by time', () {
      final d = dosesOn(day, meds, schedules, const {});
      expect(d.map((x) => '${x.time.key} ${x.medication.name}'), [
        '0800 Alpha',
        '0800 Beta',
        '2000 Alpha',
      ]);
      expect(d.every((x) => x.log == null), isTrue); // not recorded
    });

    test('attaches recorded status', () {
      final log = DoseLog(
        scheduleId: 'rb',
        medicationId: 'b',
        day: DateTime.utc(2026, 1, 5),
        time: const DoseTime(8, 0),
        status: DoseStatus.skipped,
        recordedAt: t0,
      );
      final d = dosesOn(day, meds, schedules, {log.id: log});
      expect(d[1].log?.status, DoseStatus.skipped);
      expect(d[0].log, isNull);
    });
  });
}
