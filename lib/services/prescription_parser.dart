import '../models/medication.dart';

/// A medication found in a prescription's text. Every field is a suggestion
/// that the user checks and edits before anything is saved.
class MedicationCandidate {
  MedicationCandidate({
    required this.name,
    this.strength = '',
    this.form = MedicationForm.other,
    this.instructions = '',
    this.quantity,
    this.refills,
  });

  String name;
  String strength;
  MedicationForm form;
  String instructions;
  int? quantity;
  int? refills;

  /// Quantity and refills as a note, since medications have no fields for them.
  String get supplyNote => [
    if (quantity != null) 'Qty $quantity',
    if (refills != null) 'Refills $refills',
  ].join(', ');
}

class ParsedPrescription {
  const ParsedPrescription({
    this.prescriber = '',
    this.date,
    this.medications = const [],
  });

  final String prescriber;

  /// Calendar date written on the prescription (UTC midnight), if found.
  final DateTime? date;
  final List<MedicationCandidate> medications;
}

const _units = r'(?:mg|mcg|µg|ug|g|ml|mL|iu|IU|units?|%|meq|mEq)';
final _drugLine = RegExp(
  r'^(?:\d+[.)]\s*)?' // optional list number, e.g. "1." or "2)"
  r'([A-Za-z][A-Za-z\-/ ]*?[A-Za-z0-9])' // name, may end in a digit (D3)
  '\\s+(\\d+(?:[.,]\\d+)?\\s?$_units(?:\\s?/\\s?\\d*(?:[.,]\\d+)?\\s?(?:ml|mL|tab|dose|h))?)'
  r'(?:\s+(.*))?$',
  caseSensitive: false,
);
final _qty = RegExp(
  r'\b(?:qty|quantity|disp(?:ense)?|mitte|m)\s*[:.#]?\s*(\d+)',
  caseSensitive: false,
);
final _refills = RegExp(
  r'\b(?:refills?|repeats?)\s*[:.#]?\s*(\d+)',
  caseSensitive: false,
);
final _prescriber = RegExp(
  r'^(?:prescriber|prescribed by|physician|doctor)\s*[:.]?\s*(.+)$',
  caseSensitive: false,
);
final _drName = RegExp(r'^(Dr\.?\s+[A-Z][A-Za-z.\- ]+)');
final _dateLine = RegExp(
  r'^(?:date(?: written| of issue| prescribed)?|rx date)\s*[:.]?\s*(.+)$',
  caseSensitive: false,
);
final _isoDate = RegExp(r'(\d{4})-(\d{1,2})-(\d{1,2})');
final _monthDate = RegExp(
  r'(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\.?\s+(\d{1,2}),?\s+(\d{4})',
  caseSensitive: false,
);
final _stop = RegExp(
  r'^(signature|signed|prescriber|patient|date|license|licence|tel|phone|fax|address|page \d)',
  caseSensitive: false,
);

const _months = [
  'jan', 'feb', 'mar', 'apr', 'may', 'jun', //
  'jul', 'aug', 'sep', 'oct', 'nov', 'dec',
];

MedicationForm _formOf(String text) {
  final t = text.toLowerCase();
  bool has(List<String> words) =>
      words.any((w) => RegExp('\\b$w\\b').hasMatch(t));
  if (has(['tablet', 'tablets', 'tab', 'tabs', 'caplet'])) {
    return MedicationForm.tablet;
  }
  if (has(['capsule', 'capsules', 'cap', 'caps'])) {
    return MedicationForm.capsule;
  }
  if (has(['solution', 'suspension', 'syrup', 'liquid', 'elixir'])) {
    return MedicationForm.liquid;
  }
  if (has(['injection', 'injectable', 'pen', 'vial'])) {
    return MedicationForm.injection;
  }
  if (has(['inhaler', 'puffer', 'inhalation'])) return MedicationForm.inhaler;
  if (has(['drops', 'drop'])) return MedicationForm.drops;
  if (has(['cream', 'ointment', 'gel', 'lotion'])) return MedicationForm.cream;
  if (has(['patch', 'patches'])) return MedicationForm.patch;
  return MedicationForm.other;
}

DateTime? _parseDate(String s) {
  final iso = _isoDate.firstMatch(s);
  if (iso != null) {
    final y = int.parse(iso[1]!),
        m = int.parse(iso[2]!),
        d = int.parse(iso[3]!);
    if (m >= 1 && m <= 12 && d >= 1 && d <= 31) return DateTime.utc(y, m, d);
  }
  final md = _monthDate.firstMatch(s);
  if (md != null) {
    final m = _months.indexOf(md[1]!.toLowerCase().substring(0, 3)) + 1;
    return DateTime.utc(int.parse(md[3]!), m, int.parse(md[2]!));
  }
  return null;
}

String _cleanName(String s) {
  // "Dr. Riley Example, MD (fictional)" -> "Dr. Riley Example"
  var out = s.split(',').first;
  out = out.replaceAll(RegExp(r'\(.*?\)'), '').trim();
  return out;
}

/// Finds medications, the prescriber and the date in a prescription's text.
///
/// Rules-based and deliberately cautious: it only proposes lines that look
/// like "Name Strength [form]". The user always reviews the result.
ParsedPrescription parsePrescription(String text) {
  final lines = text
      .split(RegExp(r'\r?\n'))
      .map((l) => l.replaceAll(RegExp(r'\s+'), ' ').trim())
      .where((l) => l.isNotEmpty)
      .toList();

  var prescriber = '';
  DateTime? date;
  final meds = <MedicationCandidate>[];
  MedicationCandidate? current;
  final directions = <String>[];

  void finish() {
    if (current != null) {
      current!.instructions = directions.join(' ').trim();
      meds.add(current!);
    }
    current = null;
    directions.clear();
  }

  for (final line in lines) {
    final lower = line.toLowerCase();
    final p = _prescriber.firstMatch(line);
    if (p != null && prescriber.isEmpty) {
      prescriber = _cleanName(p[1]!);
      finish();
      continue;
    }
    if (!lower.startsWith('date of birth') && !lower.startsWith('dob')) {
      final d = _dateLine.firstMatch(line);
      if (d != null) {
        date ??= _parseDate(d[1]!);
        finish();
        continue;
      }
    }

    final drug = _drugLine.firstMatch(line);
    if (drug != null && !_stop.hasMatch(line)) {
      finish();
      final rest = drug[3] ?? '';
      current = MedicationCandidate(
        name: drug[1]!.trim(),
        strength: drug[2]!.replaceAll(RegExp(r'\s+'), ' ').trim(),
        form: _formOf(rest),
      );
      // Directions or a quantity can be on the same line.
      _takeSupply(current!, rest);
      final restDirections = rest
          .replaceAll(_qty, '')
          .replaceAll(_refills, '')
          .replaceFirst(
            RegExp(
              r'^(tablets?|tabs?|capsules?|caps?|caplets?|solution|suspension|'
              r'syrup|liquid|injection|inhaler|drops|cream|ointment|gel|patch)'
              r'\b[,;:]?\s*',
              caseSensitive: false,
            ),
            '',
          )
          .trim();
      if (restDirections.isNotEmpty) directions.add(restDirections);
      continue;
    }

    if (current == null) {
      if (prescriber.isEmpty && _drName.hasMatch(line)) {
        prescriber = _cleanName(_drName.firstMatch(line)![1]!);
      }
      continue;
    }
    if (_stop.hasMatch(line)) {
      finish();
      continue;
    }
    final hadSupply = _takeSupply(current!, line);
    if (!hadSupply) {
      directions.add(line);
      if (current!.form == MedicationForm.other) current!.form = _formOf(line);
    }
  }
  finish();

  return ParsedPrescription(
    prescriber: prescriber,
    date: date,
    medications: meds,
  );
}

/// Reads "Qty: 30 Refills: 2" style text into [c]. True if the line was only
/// supply information.
bool _takeSupply(MedicationCandidate c, String line) {
  final q = _qty.firstMatch(line);
  final r = _refills.firstMatch(line);
  if (q != null) c.quantity ??= int.parse(q[1]!);
  if (r != null) c.refills ??= int.parse(r[1]!);
  if (q == null && r == null) return false;
  final left = line.replaceAll(_qty, '').replaceAll(_refills, '').trim();
  return left.isEmpty || RegExp(r'^[\s,;|-]*$').hasMatch(left);
}
