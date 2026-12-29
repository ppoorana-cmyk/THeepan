/// Medication records, purchases and reminders (SRS 3.4, 3.5).
///
/// These are the user's own records. The app never advises starting,
/// stopping or changing a medication, and never changes a schedule on its
/// own.
library;

import 'health_document.dart';

enum MedicationStatus {
  current('Current'),
  paused('Paused'),
  discontinued('Discontinued');

  const MedicationStatus(this.label);
  final String label;
}

enum MedicationForm {
  tablet('Tablet'),
  capsule('Capsule'),
  liquid('Liquid'),
  injection('Injection'),
  inhaler('Inhaler'),
  drops('Drops'),
  cream('Cream or ointment'),
  patch('Patch'),
  other('Other');

  const MedicationForm(this.label);
  final String label;
}

T _enum<T extends Enum>(List<T> values, Object? name, T fallback) =>
    values.where((v) => v.name == name).firstOrNull ?? fallback;

DateTime? _date(Object? v) =>
    v is int ? DateTime.fromMillisecondsSinceEpoch(v, isUtc: true) : null;
int? _ms(DateTime? d) => d?.toUtc().millisecondsSinceEpoch;
final _epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

class Medication {
  const Medication({
    required this.id,
    required this.name,
    this.strength = '',
    this.form = MedicationForm.tablet,
    this.instructions = '',
    required this.startDate,
    this.endDate,
    this.prescriber = '',
    this.status = MedicationStatus.current,
    this.notes = '',
    this.documentId,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;

  /// As written on the label, e.g. "500 mg" or "5 mg/mL".
  final String strength;
  final MedicationForm form;

  /// Directions as given by the prescriber or pharmacist.
  final String instructions;
  final DateTime startDate;
  final DateTime? endDate;
  final String prescriber;
  final MedicationStatus status;
  final String notes;

  /// The uploaded prescription record this medication came from, if any.
  final String? documentId;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get displayName => strength.isEmpty ? name : '$name $strength';

  Medication copyWith({MedicationStatus? status, DateTime? updatedAt}) =>
      Medication(
        id: id,
        name: name,
        strength: strength,
        form: form,
        instructions: instructions,
        startDate: startDate,
        endDate: endDate,
        prescriber: prescriber,
        status: status ?? this.status,
        notes: notes,
        documentId: documentId,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, Object?> toMap() => {
    'name': name,
    'strength': strength,
    'form': form.name,
    'instructions': instructions,
    'startDate': _ms(startDate),
    'endDate': _ms(endDate),
    'prescriber': prescriber,
    'status': status.name,
    'notes': notes,
    'documentId': documentId,
    'createdAt': _ms(createdAt),
    'updatedAt': _ms(updatedAt),
  };

  factory Medication.fromMap(String id, Map<String, Object?> m) => Medication(
    id: id,
    name: (m['name'] as String?) ?? '',
    strength: (m['strength'] as String?) ?? '',
    form: _enum(MedicationForm.values, m['form'], MedicationForm.other),
    instructions: (m['instructions'] as String?) ?? '',
    startDate: _date(m['startDate']) ?? _epoch,
    endDate: _date(m['endDate']),
    prescriber: (m['prescriber'] as String?) ?? '',
    status: _enum(
      MedicationStatus.values,
      m['status'],
      MedicationStatus.current,
    ),
    notes: (m['notes'] as String?) ?? '',
    documentId: m['documentId'] as String?,
    createdAt: _date(m['createdAt']) ?? _epoch,
    updatedAt: _date(m['updatedAt']) ?? _epoch,
  );
}

class Purchase {
  const Purchase({
    required this.id,
    required this.medicationId,
    required this.date,
    this.pharmacy = '',
    this.quantity = '',
    this.receipt,
    required this.createdAt,
  });

  final String id;
  final String medicationId;
  final DateTime date;
  final String pharmacy;

  /// As written, e.g. "30 tablets" or "100 mL".
  final String quantity;

  /// Optional photo of the receipt or package.
  final Attachment? receipt;
  final DateTime createdAt;

  Map<String, Object?> toMap() => {
    'medicationId': medicationId,
    'date': _ms(date),
    'pharmacy': pharmacy,
    'quantity': quantity,
    'receipt': receipt?.toMap(),
    'createdAt': _ms(createdAt),
  };

  factory Purchase.fromMap(String id, Map<String, Object?> m) {
    final r = m['receipt'];
    return Purchase(
      id: id,
      medicationId: (m['medicationId'] as String?) ?? '',
      date: _date(m['date']) ?? _epoch,
      pharmacy: (m['pharmacy'] as String?) ?? '',
      quantity: (m['quantity'] as String?) ?? '',
      receipt: r is Map
          ? Attachment.fromMap(Map<String, Object?>.from(r))
          : null,
      createdAt: _date(m['createdAt']) ?? _epoch,
    );
  }
}

/// A time of day, stored as minutes after midnight.
class DoseTime implements Comparable<DoseTime> {
  const DoseTime(this.hour, this.minute);
  factory DoseTime.fromMinutes(int m) => DoseTime(m ~/ 60, m % 60);

  final int hour;
  final int minute;
  int get minutes => hour * 60 + minute;

  @override
  int compareTo(DoseTime other) => minutes.compareTo(other.minutes);
  @override
  bool operator ==(Object other) =>
      other is DoseTime && other.minutes == minutes;
  @override
  int get hashCode => minutes;

  /// "08:00" style, for ids and sorting.
  String get key =>
      '${hour.toString().padLeft(2, '0')}${minute.toString().padLeft(2, '0')}';
}

enum Frequency {
  daily('Every day'),
  weekdays('On certain days of the week'),
  everyNDays('Every few days');

  const Frequency(this.label);
  final String label;
}

/// A user-configured reminder schedule. The app does not alter it based on
/// any inferred health data (SRS 3.5).
class ReminderSchedule {
  const ReminderSchedule({
    required this.id,
    required this.medicationId,
    required this.times,
    this.frequency = Frequency.daily,
    this.weekdays = const {},
    this.everyNDays = 2,
    required this.startDate,
    this.endDate,
    this.instructions = '',
    this.paused = false,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String medicationId;
  final List<DoseTime> times;
  final Frequency frequency;

  /// DateTime.monday (1) .. DateTime.sunday (7), for [Frequency.weekdays].
  final Set<int> weekdays;
  final int everyNDays;

  /// Calendar dates (stored as UTC midnight).
  final DateTime startDate;
  final DateTime? endDate;
  final String instructions;
  final bool paused;
  final DateTime createdAt;
  final DateTime updatedAt;

  ReminderSchedule copyWith({bool? paused, DateTime? updatedAt}) =>
      ReminderSchedule(
        id: id,
        medicationId: medicationId,
        times: times,
        frequency: frequency,
        weekdays: weekdays,
        everyNDays: everyNDays,
        startDate: startDate,
        endDate: endDate,
        instructions: instructions,
        paused: paused ?? this.paused,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  /// Whether doses are scheduled on [day] (only the date part is used).
  bool occursOn(DateTime day) {
    final d = DateTime.utc(day.year, day.month, day.day);
    if (d.isBefore(startDate)) return false;
    if (endDate != null && d.isAfter(endDate!)) return false;
    switch (frequency) {
      case Frequency.daily:
        return true;
      case Frequency.weekdays:
        return weekdays.contains(d.weekday);
      case Frequency.everyNDays:
        final n = everyNDays < 1 ? 1 : everyNDays;
        return d.difference(startDate).inDays % n == 0;
    }
  }

  /// Plain-language summary for review before saving (SRS 9, flow step 7).
  String summary(
    String Function(DoseTime) formatTime,
    String Function(DateTime) formatDate,
  ) {
    final sorted = [...times]..sort();
    final at = sorted.map(formatTime).join(', ');
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final when = switch (frequency) {
      Frequency.daily => 'Every day',
      Frequency.weekdays =>
        'Every ${([...weekdays]..sort()).map((d) => names[d - 1]).join(', ')}',
      Frequency.everyNDays => 'Every $everyNDays days',
    };
    final range = endDate == null
        ? 'starting ${formatDate(startDate)}'
        : 'from ${formatDate(startDate)} to ${formatDate(endDate!)}';
    final n = sorted.length;
    return '$when at $at ($n reminder${n == 1 ? '' : 's'} a day), $range.';
  }

  Map<String, Object?> toMap() => {
    'medicationId': medicationId,
    'times': [for (final t in times) t.minutes],
    'frequency': frequency.name,
    'weekdays': weekdays.toList()..sort(),
    'everyNDays': everyNDays,
    'startDate': _ms(startDate),
    'endDate': _ms(endDate),
    'instructions': instructions,
    'paused': paused,
    'createdAt': _ms(createdAt),
    'updatedAt': _ms(updatedAt),
  };

  factory ReminderSchedule.fromMap(String id, Map<String, Object?> m) =>
      ReminderSchedule(
        id: id,
        medicationId: (m['medicationId'] as String?) ?? '',
        times: [
          for (final t in (m['times'] as List?) ?? const [])
            if (t is int) DoseTime.fromMinutes(t),
        ],
        frequency: _enum(Frequency.values, m['frequency'], Frequency.daily),
        weekdays: {
          for (final d in (m['weekdays'] as List?) ?? const [])
            if (d is int) d,
        },
        everyNDays: (m['everyNDays'] as int?) ?? 2,
        startDate: _date(m['startDate']) ?? _epoch,
        endDate: _date(m['endDate']),
        instructions: (m['instructions'] as String?) ?? '',
        paused: (m['paused'] as bool?) ?? false,
        createdAt: _date(m['createdAt']) ?? _epoch,
        updatedAt: _date(m['updatedAt']) ?? _epoch,
      );

  /// Problems with the schedule, in plain language.
  List<String> problems() => [
    if (times.isEmpty) 'Add at least one reminder time.',
    if (times.toSet().length != times.length)
      'Two reminder times are the same.',
    if (frequency == Frequency.weekdays && weekdays.isEmpty)
      'Choose at least one day of the week.',
    if (frequency == Frequency.everyNDays &&
        (everyNDays < 2 || everyNDays > 90))
      'Choose a number of days from 2 to 90.',
    if (endDate != null && endDate!.isBefore(startDate))
      'The end date is before the start date.',
  ];
}

/// What the user recorded for a scheduled dose. A dose with no log is
/// "not recorded". Reminders are prompts; a log does not verify use.
enum DoseStatus {
  taken('Taken'),
  skipped('Skipped');

  const DoseStatus(this.label);
  final String label;
}

class DoseLog {
  const DoseLog({
    required this.scheduleId,
    required this.medicationId,
    required this.day,
    required this.time,
    required this.status,
    required this.recordedAt,
  });

  final String scheduleId;
  final String medicationId;

  /// Calendar date of the scheduled dose (UTC midnight).
  final DateTime day;
  final DoseTime time;
  final DoseStatus status;
  final DateTime recordedAt;

  String get id => doseId(scheduleId, day, time);

  Map<String, Object?> toMap() => {
    'scheduleId': scheduleId,
    'medicationId': medicationId,
    'day': _ms(day),
    'time': time.minutes,
    'status': status.name,
    'recordedAt': _ms(recordedAt),
  };

  factory DoseLog.fromMap(Map<String, Object?> m) => DoseLog(
    scheduleId: (m['scheduleId'] as String?) ?? '',
    medicationId: (m['medicationId'] as String?) ?? '',
    day: _date(m['day']) ?? _epoch,
    time: DoseTime.fromMinutes((m['time'] as int?) ?? 0),
    status: _enum(DoseStatus.values, m['status'], DoseStatus.taken),
    recordedAt: _date(m['recordedAt']) ?? _epoch,
  );
}

String doseId(String scheduleId, DateTime day, DoseTime time) =>
    '${scheduleId}_${day.year}${day.month.toString().padLeft(2, '0')}'
    '${day.day.toString().padLeft(2, '0')}_${time.key}';

/// One scheduled dose on a given day, with what (if anything) was recorded.
class ScheduledDose {
  const ScheduledDose({
    required this.medication,
    required this.schedule,
    required this.day,
    required this.time,
    this.log,
  });

  final Medication medication;
  final ReminderSchedule schedule;
  final DateTime day;
  final DoseTime time;
  final DoseLog? log;

  String get id => doseId(schedule.id, day, time);
}

/// The doses scheduled on [day] for current medications with active
/// reminders, sorted by time. Paused reminders and paused or discontinued
/// medications are left out.
List<ScheduledDose> dosesOn(
  DateTime day,
  List<Medication> meds,
  List<ReminderSchedule> schedules,
  Map<String, DoseLog> logs,
) {
  final d = DateTime.utc(day.year, day.month, day.day);
  final byId = {for (final m in meds) m.id: m};
  final out = <ScheduledDose>[];
  for (final s in schedules) {
    final med = byId[s.medicationId];
    if (med == null || med.status != MedicationStatus.current) continue;
    if (s.paused || !s.occursOn(d)) continue;
    for (final t in s.times) {
      out.add(
        ScheduledDose(
          medication: med,
          schedule: s,
          day: d,
          time: t,
          log: logs[doseId(s.id, d, t)],
        ),
      );
    }
  }
  out.sort((a, b) {
    final c = a.time.compareTo(b.time);
    return c != 0 ? c : a.medication.name.compareTo(b.medication.name);
  });
  return out;
}
