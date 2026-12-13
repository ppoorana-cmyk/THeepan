import 'package:flutter_test/flutter_test.dart';
import 'package:personal_health_records/models/appointment.dart';
import 'package:personal_health_records/models/measurement.dart';

Measurement m(
  MeasurementType t,
  double v,
  String unit,
  DateTime at, [
  double? v2,
]) => Measurement(
  id: '${at.millisecondsSinceEpoch}',
  type: t,
  value: v,
  value2: v2,
  unit: unit,
  takenAt: at,
  createdAt: at,
  updatedAt: at,
);

void main() {
  test('unit conversions', () {
    final w = m(MeasurementType.weight, 154, 'lb', DateTime.utc(2026));
    expect(w.valueIn(MeasurementType.weight.unit('kg')), closeTo(69.85, 0.01));
    final g = m(MeasurementType.bloodGlucose, 90, 'mg/dL', DateTime.utc(2026));
    expect(
      g.valueIn(MeasurementType.bloodGlucose.unit('mmol/L')),
      closeTo(5.0, 0.01),
    );
    final t = m(MeasurementType.temperature, 98.6, '°F', DateTime.utc(2026));
    expect(
      t.valueIn(MeasurementType.temperature.unit('°C')),
      closeTo(37, 0.01),
    );
    final bp = m(
      MeasurementType.bloodPressure,
      120,
      'mmHg',
      DateTime.utc(2026),
      80,
    );
    expect(bp.display, '120/80 mmHg');
  });

  test('round trip and validation', () {
    final a = m(MeasurementType.weight, 70.5, 'kg', DateTime.utc(2026, 1, 2));
    final b = Measurement.fromMap(a.id, a.toMap());
    expect(b.value, 70.5);
    expect(b.unit, 'kg');
    expect(b.takenAt, a.takenAt);
    final kg = MeasurementType.weight.units.first;
    expect(checkMeasurementValue(MeasurementType.weight, kg, 'x'), isNotNull);
    expect(
      checkMeasurementValue(MeasurementType.weight, kg, '7000'),
      isNotNull,
    );
    expect(checkMeasurementValue(MeasurementType.weight, kg, '70,5'), isNull);
  });

  test('series filters by period and marks gaps', () {
    final now = DateTime.utc(2026, 6, 1);
    final kg = MeasurementType.weight.units.first;
    final all = [
      m(MeasurementType.weight, 70, 'kg', DateTime.utc(2025, 1, 1)),
      m(MeasurementType.weight, 71, 'kg', DateTime.utc(2026, 3, 5)),
      m(MeasurementType.weight, 72, 'kg', DateTime.utc(2026, 3, 10)),
      m(MeasurementType.heartRate, 60, 'bpm', DateTime.utc(2026, 3, 10)),
    ];
    final s = buildSeries(
      all,
      MeasurementType.weight,
      kg,
      ChartPeriod.quarter,
      now,
    );
    expect(s.points.map((p) => p.value), [71, 72]);
    // No readings from 10 March to 1 June is a gap.
    expect(s.gaps.any((g) => g.$1 == DateTime.utc(2026, 3, 10)), isTrue);
    final everything = buildSeries(
      all,
      MeasurementType.weight,
      kg,
      ChartPeriod.all,
      now,
    );
    expect(everything.points, hasLength(3));
  });

  test('appointment reminders', () {
    final at = DateTime.utc(2026, 6, 2, 9);
    final a = Appointment(
      id: 'a',
      title: 'Eye exam',
      provider: 'Clinic',
      startsAt: at,
      reminderMinutes: 1440,
      createdAt: at,
      updatedAt: at,
    );
    expect(a.reminderDue(DateTime.utc(2026, 6, 1, 8)), isFalse);
    expect(a.reminderDue(DateTime.utc(2026, 6, 1, 10)), isTrue);
    expect(a.reminderDue(DateTime.utc(2026, 6, 2, 10)), isFalse);
    expect(
      a
          .copyWith(status: AppointmentStatus.cancelled)
          .reminderDue(DateTime.utc(2026, 6, 1, 10)),
      isFalse,
    );
    expect(Appointment.fromMap('a', a.toMap()).reminderMinutes, 1440);
    expect(reminderLabel(120), '2 hours before');
    expect(reminderLabel(2880), '2 days before');
  });
}
