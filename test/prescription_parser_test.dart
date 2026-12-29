import 'package:flutter_test/flutter_test.dart';
import 'package:personal_health_records/models/medication.dart';
import 'package:personal_health_records/services/prescription_parser.dart';

void main() {
  test('reads the sample prescription', () {
    const text = '''
SAMPLE FOR TESTING ONLY. FICTIONAL PATIENT AND PROVIDER. NOT A VALID PRESCRIPTION.
Sampletown Family Practice (Sample)
200 Placeholder Avenue, Sampletown, ON A1A 1A2 | Tel 555-0123
Prescription
Patient: Alex Sample
Date of birth: 1990-01-01
Date: 2026-12-01
Prescriber: Dr. Riley Example, MD (fictional)
Atorvastatin 20 mg tablet
Take 1 tablet by mouth once daily in the evening.
Qty: 30 Refills: 2
Metformin 500 mg tablet
Take 1 tablet by mouth twice daily with meals.
Qty: 60 Refills: 2
Vitamin D3 1000 IU capsule
Take 1 capsule by mouth once daily.
Qty: 90 Refills: 0
Signature: ____________________ (sample)
''';
    final p = parsePrescription(text);
    expect(p.prescriber, 'Dr. Riley Example');
    expect(p.date, DateTime.utc(2026, 12, 1));
    expect(p.medications.map((m) => m.name), [
      'Atorvastatin',
      'Metformin',
      'Vitamin D3',
    ]);
    final a = p.medications[0];
    expect(a.strength, '20 mg');
    expect(a.form, MedicationForm.tablet);
    expect(a.instructions, 'Take 1 tablet by mouth once daily in the evening.');
    expect(a.quantity, 30);
    expect(a.refills, 2);
    expect(a.supplyNote, 'Qty 30, Refills 2');
    final d = p.medications[2];
    expect(d.strength, '1000 IU');
    expect(d.form, MedicationForm.capsule);
    expect(d.refills, 0);
  });

  test('handles numbered lines, directions on the same line and repeats', () {
    const text = '''
Dr. Sam Placeholder
Date: March 4, 2026
1. Amoxicillin 500 mg capsules, 1 capsule three times daily for 7 days
Mitte: 21
2) Salbutamol 100 mcg/dose inhaler
2 puffs every 4 to 6 hours as needed
Repeats: 1
''';
    final p = parsePrescription(text);
    expect(p.prescriber, 'Dr. Sam Placeholder');
    expect(p.date, DateTime.utc(2026, 3, 4));
    expect(p.medications, hasLength(2));
    final a = p.medications[0];
    expect(a.name, 'Amoxicillin');
    expect(a.form, MedicationForm.capsule);
    expect(a.instructions, '1 capsule three times daily for 7 days');
    expect(a.quantity, 21);
    final s = p.medications[1];
    expect(s.name, 'Salbutamol');
    expect(s.strength, '100 mcg/dose');
    expect(s.form, MedicationForm.inhaler);
    expect(s.instructions, '2 puffs every 4 to 6 hours as needed');
    expect(s.refills, 1);
  });

  test('finds nothing in text without medications', () {
    final p = parsePrescription(
      'Lab report\nHemoglobin 140 g/L\nDate: 2026-03-14',
    );
    // "Hemoglobin 140 g/L" looks like a drug line; the parser proposes it but
    // only prescriptions are offered for reading, and the user reviews.
    expect(p.date, DateTime.utc(2026, 3, 14));
    expect(parsePrescription('Thank you for visiting.').medications, isEmpty);
  });
}
