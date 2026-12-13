/// Eye prescription records and comparison (SRS 3.3).
///
/// Comparison output describes recorded differences only. It never infers a
/// diagnosis or cause.
library;

enum PrescriptionType {
  glasses('Glasses'),
  contacts('Contact lenses');

  const PrescriptionType(this.label);
  final String label;
}

/// Where the values came from. Values extracted from a document (future OCR)
/// stay marked unverified until the user reviews them.
enum ValueSource {
  manual('Entered by you'),
  extracted('Extracted from a document, not yet verified'),
  extractedVerified('Extracted from a document, reviewed by you');

  const ValueSource(this.label);
  final String label;
}

enum PrismBase {
  up('BU', 'Base up'),
  down('BD', 'Base down'),
  inward('BI', 'Base in'),
  outward('BO', 'Base out');

  const PrismBase(this.code, this.label);
  final String code;
  final String label;
}

class EyeValues {
  const EyeValues({
    this.sphere,
    this.cylinder,
    this.axis,
    this.add,
    this.prism,
    this.prismBase,
  });

  final double? sphere;
  final double? cylinder;
  final int? axis;
  final double? add;
  final double? prism;
  final PrismBase? prismBase;

  bool get isEmpty =>
      sphere == null &&
      cylinder == null &&
      axis == null &&
      add == null &&
      prism == null;

  Map<String, Object?> toMap() => {
    'sphere': sphere,
    'cylinder': cylinder,
    'axis': axis,
    'add': add,
    'prism': prism,
    'prismBase': prismBase?.name,
  };

  factory EyeValues.fromMap(Map<String, Object?>? m) {
    if (m == null) return const EyeValues();
    double? d(Object? v) => v is num ? v.toDouble() : null;
    return EyeValues(
      sphere: d(m['sphere']),
      cylinder: d(m['cylinder']),
      axis: (m['axis'] as num?)?.toInt(),
      add: d(m['add']),
      prism: d(m['prism']),
      prismBase: PrismBase.values
          .where((b) => b.name == m['prismBase'])
          .firstOrNull,
    );
  }
}

class VisionPrescription {
  const VisionPrescription({
    required this.id,
    required this.date,
    this.type = PrescriptionType.glasses,
    this.provider = '',
    this.expirationDate,
    required this.right,
    required this.left,
    this.pd,
    this.pdRight,
    this.pdLeft,
    this.notes = '',
    this.source = ValueSource.manual,
    this.documentId,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final DateTime date;
  final PrescriptionType type;
  final String provider;
  final DateTime? expirationDate;

  /// Right eye (OD) and left eye (OS).
  final EyeValues right;
  final EyeValues left;

  /// Binocular pupillary distance in mm, or monocular values per eye.
  final double? pd;
  final double? pdRight;
  final double? pdLeft;
  final String notes;
  final ValueSource source;

  /// Optional link to the uploaded prescription in medical records.
  final String? documentId;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool isExpired(DateTime today) =>
      expirationDate != null &&
      DateTime.utc(today.year, today.month, today.day).isAfter(expirationDate!);

  Map<String, Object?> toMap() => {
    'date': date.toUtc().millisecondsSinceEpoch,
    'type': type.name,
    'provider': provider,
    'expirationDate': expirationDate?.toUtc().millisecondsSinceEpoch,
    'right': right.toMap(),
    'left': left.toMap(),
    'pd': pd,
    'pdRight': pdRight,
    'pdLeft': pdLeft,
    'notes': notes,
    'source': source.name,
    'documentId': documentId,
    'createdAt': createdAt.toUtc().millisecondsSinceEpoch,
    'updatedAt': updatedAt.toUtc().millisecondsSinceEpoch,
  };

  factory VisionPrescription.fromMap(String id, Map<String, Object?> m) {
    DateTime? date(Object? v) =>
        v is int ? DateTime.fromMillisecondsSinceEpoch(v, isUtc: true) : null;
    double? d(Object? v) => v is num ? v.toDouble() : null;
    Map<String, Object?>? eye(Object? v) =>
        v is Map ? Map<String, Object?>.from(v) : null;
    final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    return VisionPrescription(
      id: id,
      date: date(m['date']) ?? epoch,
      type:
          PrescriptionType.values
              .where((t) => t.name == m['type'])
              .firstOrNull ??
          PrescriptionType.glasses,
      provider: (m['provider'] as String?) ?? '',
      expirationDate: date(m['expirationDate']),
      right: EyeValues.fromMap(eye(m['right'])),
      left: EyeValues.fromMap(eye(m['left'])),
      pd: d(m['pd']),
      pdRight: d(m['pdRight']),
      pdLeft: d(m['pdLeft']),
      notes: (m['notes'] as String?) ?? '',
      source:
          ValueSource.values.where((s) => s.name == m['source']).firstOrNull ??
          ValueSource.manual,
      documentId: m['documentId'] as String?,
      createdAt: date(m['createdAt']) ?? epoch,
      updatedAt: date(m['updatedAt']) ?? epoch,
    );
  }
}

/// Parsing, validation and display of prescription numbers.
class Rx {
  /// Parses user input such as "+1.25", "-0.5", "1", "plano", "pl" or "DS".
  /// Returns null for empty input; throws [FormatException] if unreadable.
  static double? parseDiopters(String input) {
    final s = input.trim().toLowerCase().replaceAll('−', '-');
    if (s.isEmpty) return null;
    if (s == 'pl' || s == 'plano' || s == 'ds' || s == 'sph') return 0;
    final v = double.tryParse(s.startsWith('+') ? s.substring(1) : s);
    if (v == null) throw const FormatException('Enter a number like -1.25');
    return v;
  }

  static bool _quarterStep(double v) => ((v * 100).round() % 25) == 0;

  static String? validateSphere(double? v) {
    if (v == null) return null;
    if (v < -30 || v > 30) return 'Sphere is usually between -30 and +30';
    if (!_quarterStep(v)) return 'Use steps of 0.25 (e.g. -1.25, -1.50)';
    return null;
  }

  static String? validateCylinder(double? v) {
    if (v == null) return null;
    if (v < -10 || v > 10) return 'Cylinder is usually between -10 and +10';
    if (!_quarterStep(v)) return 'Use steps of 0.25';
    return null;
  }

  static String? validateAxis(int? axis, double? cylinder) {
    final needsAxis = cylinder != null && cylinder != 0;
    if (axis == null) {
      return needsAxis ? 'Axis is needed with a cylinder' : null;
    }
    if (axis < 1 || axis > 180) return 'Axis is between 1 and 180';
    return null;
  }

  static String? validateAdd(double? v) {
    if (v == null) return null;
    if (v < 0 || v > 4) return 'Add is usually between 0 and +4.00';
    if (!_quarterStep(v)) return 'Use steps of 0.25';
    return null;
  }

  static String? validatePrism(double? v) {
    if (v == null) return null;
    if (v < 0 || v > 20) return 'Prism is usually between 0 and 20';
    return null;
  }

  static String? validatePd(double? v, {bool monocular = false}) {
    if (v == null) return null;
    final (lo, hi) = monocular ? (20.0, 45.0) : (40.0, 85.0);
    if (v < lo || v > hi) {
      return 'Usually between ${lo.toInt()} and ${hi.toInt()} mm';
    }
    return null;
  }

  /// "+1.25", "-0.50", "0.00".
  static String diopters(double? v) {
    if (v == null) return '—';
    final s = v.abs().toStringAsFixed(2);
    if (v > 0) return '+$s';
    if (v < 0) return '-$s';
    return s;
  }

  static String axis(int? v) => v == null ? '—' : '$v°';

  static String prism(double? v, PrismBase? base) {
    if (v == null) return '—';
    final n = v == v.roundToDouble() ? v.toInt().toString() : v.toString();
    return base == null ? '$n Δ' : '$n Δ ${base.code}';
  }

  static String mm(double? v) {
    if (v == null) return '—';
    return '${v == v.roundToDouble() ? v.toInt() : v} mm';
  }
}

/// One recorded difference between two prescriptions.
class RxDifference {
  const RxDifference(this.label, this.earlier, this.later, this.change);
  final String label;
  final String earlier;
  final String later;

  /// Neutral numeric change such as "-0.50", "+15°", or "added"/"removed".
  final String change;

  @override
  String toString() => '$label: $earlier → $later ($change)';
}

/// Lists the fields that differ between [a] and [b], ordered earlier → later.
/// Plain recorded differences only: no interpretation of what they mean.
List<RxDifference> compareRx(VisionPrescription a, VisionPrescription b) {
  final (earlier, later) = a.date.isAfter(b.date) ? (b, a) : (a, b);
  final out = <RxDifference>[];

  void dio(String label, double? x, double? y) {
    if (x == y) return;
    final change = x == null
        ? 'added'
        : y == null
        ? 'removed'
        : Rx.diopters(y - x);
    out.add(RxDifference(label, Rx.diopters(x), Rx.diopters(y), change));
  }

  void eye(String name, EyeValues x, EyeValues y) {
    dio('$name sphere', x.sphere, y.sphere);
    dio('$name cylinder', x.cylinder, y.cylinder);
    if (x.axis != y.axis) {
      final change = x.axis == null
          ? 'added'
          : y.axis == null
          ? 'removed'
          : '${y.axis! - x.axis! > 0 ? '+' : ''}${y.axis! - x.axis!}°';
      out.add(
        RxDifference('$name axis', Rx.axis(x.axis), Rx.axis(y.axis), change),
      );
    }
    dio('$name add', x.add, y.add);
    if (x.prism != y.prism || x.prismBase != y.prismBase) {
      out.add(
        RxDifference(
          '$name prism',
          Rx.prism(x.prism, x.prismBase),
          Rx.prism(y.prism, y.prismBase),
          'changed',
        ),
      );
    }
  }

  void pd(String label, double? x, double? y) {
    if (x == y) return;
    final change = x == null
        ? 'added'
        : y == null
        ? 'removed'
        : '${y - x > 0 ? '+' : ''}${(y - x).toStringAsFixed(1)} mm';
    out.add(RxDifference(label, Rx.mm(x), Rx.mm(y), change));
  }

  eye('Right eye', earlier.right, later.right);
  eye('Left eye', earlier.left, later.left);
  pd('PD', earlier.pd, later.pd);
  pd('Right PD', earlier.pdRight, later.pdRight);
  pd('Left PD', earlier.pdLeft, later.pdLeft);
  if (earlier.type != later.type) {
    out.add(
      RxDifference('Type', earlier.type.label, later.type.label, 'changed'),
    );
  }
  return out;
}
