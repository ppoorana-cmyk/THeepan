import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:personal_health_records/services/document_text_reader.dart';
import 'package:personal_health_records/services/prescription_parser.dart';

void main() {
  test('reads the sample prescription PDF on the device', () async {
    await pdfrxInitialize();
    final bytes = File('test/fixtures/sample-medication-rx-2026-12-01.pdf')
        .readAsBytesSync();
    final text = await readPdfText(bytes);
    expect(text, contains('Atorvastatin 20 mg tablet'));
    final p = parsePrescription(text!);
    expect(p.medications.map((m) => '${m.name} ${m.strength}'), [
      'Atorvastatin 20 mg',
      'Metformin 500 mg',
      'Vitamin D3 1000 IU',
    ]);
    expect(p.prescriber, 'Dr. Riley Example');
    expect(p.date, DateTime.utc(2026, 12, 1));
  });
}
