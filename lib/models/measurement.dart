/// Health measurements (SRS 3.6).
///
/// Values are the user's own readings. The app shows them as a list and a
/// chart, and never interprets them as normal, abnormal or a diagnosis.
library;

enum MeasurementSource {
  entered('Entered by you'),
  imported('Imported');

  const MeasurementSource(this.label);
  final String label;
}

/// A unit for a measurement type. [toBase] converts a value in this unit to
/// the type's base unit, and [fromBase] converts back.
class MeasurementUnit {
  const MeasurementUnit(
    this.symbol, {
    this.factor = 1,
    this.offset = 0,
    this.decimals = 1,
  });
  final String symbol;
  final double factor;
  final double offset;
  final int decimals;

  double toBase(double v) => v * factor + offset;
  double fromBase(double v) => (v - offset) / factor;
  String format(double v) => v.toStringAsFixed(decimals);
}

enum MeasurementType {
  weight(
    'Weight',
    [MeasurementUnit('kg'), MeasurementUnit('lb', factor: 0.45359237)],
    min: 1,
    max: 700,
  ),
  bloodPressure(
    'Blood pressure',
    [MeasurementUnit('mmHg', decimals: 0)],
    min: 20,
    max: 300,
  ),
  heartRate(
    'Heart rate',
    [MeasurementUnit('bpm', decimals: 0)],
    min: 20,
    max: 250,
  ),
  bloodGlucose(
    'Blood glucose',
    [
      MeasurementUnit('mmol/L'),
      MeasurementUnit('mg/dL', factor: 1 / 18.0, decimals: 0),
    ],
    min: 0.5,
    max: 60,
  ),
  temperature(
    'Temperature',
    [
      MeasurementUnit('°C'),
      MeasurementUnit('°F', factor: 5 / 9, offset: -32 * 5 / 9),
    ],
    min: 25,
    max: 45,
  );

  const MeasurementType(
    this.label,
    this.units, {
    required this.min,
    required this.max,
  });
  final String label;

  /// The first unit is the base unit values are compared in.
  final List<MeasurementUnit> units;

  /// Plausible range in the base unit, used only to catch typing mistakes.
  final double min;
  final double max;

  bool get hasTwoValues => this == MeasurementType.bloodPressure;

  MeasurementUnit unit(String symbol) =>
      units.where((u) => u.symbol == symbol).firstOrNull ?? units.first;

  static MeasurementType fromName(String? name) => MeasurementType.values
      .firstWhere((t) => t.name == name, orElse: () => MeasurementType.weight);
}

class Measurement {
  const Measurement({
    required this.id,
    required this.type,
    required this.value,
    this.value2,
    required this.unit,
    required this.takenAt,
    this.source = MeasurementSource.entered,
    this.sourceDetail = '',
    this.note = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final MeasurementType type;

  /// The reading in [unit]. For blood pressure this is the systolic value.
  final double value;

  /// Diastolic value for blood pressure; null for other types.
  final double? value2;
  final String unit;
  final DateTime takenAt;
  final MeasurementSource source;

  /// Where it came from, e.g. "Home monitor" or "Clinic visit".
  final String sourceDetail;
  final String note;
  final DateTime createdAt;
  final DateTime updatedAt;

  MeasurementUnit get unitInfo => type.unit(unit);

  /// Value converted to [target]'s unit (same type).
  double valueIn(MeasurementUnit target) =>
      target.fromBase(unitInfo.toBase(value));
  double? value2In(MeasurementUnit target) =>
      value2 == null ? null : target.fromBase(unitInfo.toBase(value2!));

  String get display {
    final u = unitInfo;
    if (type.hasTwoValues && value2 != null) {
      return '${u.format(value)}/${u.format(value2!)} ${u.symbol}';
    }
    return '${u.format(value)} ${u.symbol}';
  }

  Map<String, dynamic> toMap() => {
    'type': type.name,
    'value': value,
    'value2': value2,
    'unit': unit,
    'takenAt': takenAt.toUtc().millisecondsSinceEpoch,
    'source': source.name,
    'sourceDetail': sourceDetail,
    'note': note,
    'createdAt': createdAt.toUtc().millisecondsSinceEpoch,
    'updatedAt': updatedAt.toUtc().millisecondsSinceEpoch,
  };

  factory Measurement.fromMap(String id, Map<String, dynamic> m) {
    DateTime t(Object? v) =>
        DateTime.fromMillisecondsSinceEpoch(v is int ? v : 0, isUtc: true);
    return Measurement(
      id: id,
      type: MeasurementType.fromName(m['type'] as String?),
      value: (m['value'] as num?)?.toDouble() ?? 0,
      value2: (m['value2'] as num?)?.toDouble(),
      unit: m['unit'] as String? ?? '',
      takenAt: t(m['takenAt']),
      source: MeasurementSource.values.firstWhere(
        (s) => s.name == m['source'],
        orElse: () => MeasurementSource.entered,
      ),
      sourceDetail: m['sourceDetail'] as String? ?? '',
      note: m['note'] as String? ?? '',
      createdAt: t(m['createdAt']),
      updatedAt: t(m['updatedAt']),
    );
  }
}

/// Checks a typed value; returns an error message or null.
String? checkMeasurementValue(
  MeasurementType type,
  MeasurementUnit unit,
  String text, {
  String label = 'a value',
}) {
  final v = double.tryParse(text.trim().replaceAll(',', '.'));
  if (v == null) return 'Enter $label as a number';
  final base = unit.toBase(v);
  if (base < type.min || base > type.max) {
    return 'That looks outside the range this field accepts. '
        'Check the number and unit.';
  }
  return null;
}

/// Chart periods (SRS 3.6: "trend chart over a selected period").
enum ChartPeriod {
  month('1 month', 30),
  quarter('3 months', 91),
  year('1 year', 365),
  all('All', null);

  const ChartPeriod(this.label, this.days);
  final String label;
  final int? days;

  DateTime? startFrom(DateTime now) =>
      days == null ? null : now.subtract(Duration(days: days!));
}

/// A point on the chart, in one display unit.
class ChartPoint {
  const ChartPoint(this.at, this.value, [this.value2]);
  final DateTime at;
  final double value;
  final double? value2;
}

class ChartSeries {
  const ChartSeries({
    required this.points,
    required this.unit,
    required this.start,
    required this.end,
    required this.gaps,
  });
  final List<ChartPoint> points;
  final MeasurementUnit unit;
  final DateTime start;
  final DateTime end;

  /// Stretches with no readings that are long enough to point out, so the
  /// chart does not imply data that wasn't recorded (SRS 3.6).
  final List<(DateTime, DateTime)> gaps;
}

/// Builds the chart data for [type] over [period], in [unit].
ChartSeries buildSeries(
  List<Measurement> all,
  MeasurementType type,
  MeasurementUnit unit,
  ChartPeriod period,
  DateTime now,
) {
  final from = period.startFrom(now);
  final pts = [
    for (final m in all)
      if (m.type == type && (from == null || !m.takenAt.isBefore(from)))
        ChartPoint(m.takenAt, m.valueIn(unit), m.value2In(unit)),
  ]..sort((a, b) => a.at.compareTo(b.at));
  final start = from ?? (pts.isEmpty ? now : pts.first.at);
  final span = now.difference(start);
  // A gap is a stretch longer than a fifth of the period and at least a week.
  final minGap =
      Duration(milliseconds: (span.inMilliseconds / 5).round())
              .compareTo(const Duration(days: 7)) >
          0
      ? Duration(milliseconds: (span.inMilliseconds / 5).round())
      : const Duration(days: 7);
  final gaps = <(DateTime, DateTime)>[];
  var prev = start;
  for (final p in [...pts.map((p) => p.at), now]) {
    if (p.difference(prev) >= minGap) gaps.add((prev, p));
    prev = p;
  }
  return ChartSeries(
    points: pts,
    unit: unit,
    start: start,
    end: now,
    gaps: gaps,
  );
}
