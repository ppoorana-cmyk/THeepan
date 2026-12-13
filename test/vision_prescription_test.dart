import 'package:flutter_test/flutter_test.dart';
import 'package:personal_health_records/models/vision_prescription.dart';

VisionPrescription rx(
  String id,
  DateTime date, {
  EyeValues right = const EyeValues(),
  EyeValues left = const EyeValues(),
  double? pd,
  DateTime? expires,
  PrescriptionType type = PrescriptionType.glasses,
}) => VisionPrescription(
  id: id,
  date: date,
  right: right,
  left: left,
  pd: pd,
  type: type,
  expirationDate: expires,
  createdAt: date,
  updatedAt: date,
);

void main() {
  group('parseDiopters', () {
    test('reads signed numbers and plano', () {
      expect(Rx.parseDiopters('+1.25'), 1.25);
      expect(Rx.parseDiopters('-0.5'), -0.5);
      expect(Rx.parseDiopters('−2.00'), -2.0);
      expect(Rx.parseDiopters('plano'), 0);
      expect(Rx.parseDiopters('PL'), 0);
      expect(Rx.parseDiopters('  '), isNull);
    });
    test('rejects text', () {
      expect(() => Rx.parseDiopters('abc'), throwsFormatException);
    });
  });

  group('validation', () {
    test('sphere range and quarter steps', () {
      expect(Rx.validateSphere(-1.25), isNull);
      expect(Rx.validateSphere(-1.3), isNotNull);
      expect(Rx.validateSphere(31), isNotNull);
    });
    test('axis required with non-zero cylinder', () {
      expect(Rx.validateAxis(null, -0.5), isNotNull);
      expect(Rx.validateAxis(null, 0), isNull);
      expect(Rx.validateAxis(null, null), isNull);
      expect(Rx.validateAxis(181, -0.5), isNotNull);
      expect(Rx.validateAxis(90, -0.5), isNull);
    });
    test('add, prism and PD ranges', () {
      expect(Rx.validateAdd(2.25), isNull);
      expect(Rx.validateAdd(-1), isNotNull);
      expect(Rx.validatePrism(25), isNotNull);
      expect(Rx.validatePd(63), isNull);
      expect(Rx.validatePd(63, monocular: true), isNotNull);
      expect(Rx.validatePd(31.5, monocular: true), isNull);
    });
  });

  test('formats values', () {
    expect(Rx.diopters(1.25), '+1.25');
    expect(Rx.diopters(-0.5), '-0.50');
    expect(Rx.diopters(0), '0.00');
    expect(Rx.diopters(null), '—');
    expect(Rx.prism(1, PrismBase.inward), '1 Δ BI');
    expect(Rx.mm(31.5), '31.5 mm');
  });

  test('round-trips through a map', () {
    final a = VisionPrescription(
      id: 'v1',
      date: DateTime.utc(2025, 3, 1),
      type: PrescriptionType.contacts,
      provider: 'Clinic',
      expirationDate: DateTime.utc(2027, 3, 1),
      right: const EyeValues(sphere: -1.25, cylinder: -0.5, axis: 90),
      left: const EyeValues(
        sphere: -1.0,
        add: 1.5,
        prism: 1,
        prismBase: PrismBase.down,
      ),
      pdRight: 31.5,
      pdLeft: 32,
      source: ValueSource.extracted,
      documentId: 'd9',
      createdAt: DateTime.utc(2025, 3, 2),
      updatedAt: DateTime.utc(2025, 3, 2),
    );
    final b = VisionPrescription.fromMap('v1', a.toMap());
    expect(b.type, PrescriptionType.contacts);
    expect(b.right.axis, 90);
    expect(b.left.prismBase, PrismBase.down);
    expect(b.pdLeft, 32);
    expect(b.source, ValueSource.extracted);
    expect(b.documentId, 'd9');
    expect(b.expirationDate, DateTime.utc(2027, 3, 1));
  });

  test('expiry is checked by day', () {
    final r = rx('a', DateTime.utc(2024), expires: DateTime.utc(2026, 5, 1));
    expect(r.isExpired(DateTime(2026, 5, 1, 23)), isFalse);
    expect(r.isExpired(DateTime(2026, 5, 2)), isTrue);
  });

  group('compareRx', () {
    final older = rx(
      'o',
      DateTime.utc(2023, 1, 1),
      right: const EyeValues(sphere: -1.25, cylinder: -0.5, axis: 90),
      left: const EyeValues(sphere: -1.0),
      pd: 63,
    );
    final newer = rx(
      'n',
      DateTime.utc(2025, 1, 1),
      right: const EyeValues(sphere: -1.75, cylinder: -0.5, axis: 105),
      left: const EyeValues(sphere: -1.0, cylinder: -0.25, axis: 180),
      pd: 63,
    );

    test('lists only changed values, earlier to later', () {
      final d = compareRx(newer, older); // order of arguments does not matter
      expect(d.map((x) => x.toString()), [
        'Right eye sphere: -1.25 → -1.75 (-0.50)',
        'Right eye axis: 90° → 105° (+15°)',
        'Left eye cylinder: — → -0.25 (added)',
        'Left eye axis: — → 180° (added)',
      ]);
    });

    test('identical prescriptions have no differences', () {
      expect(compareRx(older, older), isEmpty);
    });

    test('output stays neutral', () {
      final words = compareRx(older, newer).join(' ').toLowerCase();
      for (final w in ['worse', 'better', 'improv', 'progress', 'myopia']) {
        expect(words.contains(w), isFalse, reason: w);
      }
    });
  });
}
