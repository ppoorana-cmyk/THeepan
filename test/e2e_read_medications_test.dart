import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_health_records/models/health_document.dart';
import 'package:personal_health_records/models/medication.dart';
import 'package:personal_health_records/providers.dart';
import 'package:personal_health_records/services/document_text_reader.dart';

import 'helpers.dart';

/// Returns fixed text instead of running PDFium inside widget tests.
class FakeTextReader implements DocumentTextReader {
  FakeTextReader(this.text);
  final String? text;
  int reads = 0;
  @override
  bool canRead(String contentType) => contentType == 'application/pdf';
  @override
  Future<String?> readText(Uint8List bytes, String contentType) async {
    reads++;
    return text;
  }
}

const sampleText = '''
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
Signature: ____ (sample)
''';

void main() {
  Future<String> addRecord(dynamic c) async {
    final repo = c.read(documentRepositoryProvider);
    final u = uid(c);
    final now = DateTime.now().toUtc();
    final id = repo.newId(u);
    await repo.create(
      u,
      HealthDocument(
        id: id,
        category: DocumentCategory.prescription,
        title: 'Medical',
        recordDate: DateTime.utc(2026, 12, 27),
        createdAt: now,
        updatedAt: now,
      ),
      fixture('sample-medication-rx-2026-12-01.pdf'),
    );
    return id;
  }

  testWidgets('review and add the medications read from a prescription', (
    tester,
  ) async {
    final reader = FakeTextReader(sampleText);
    final c = await pumpApp(
      tester,
      overrides: [documentTextReaderProvider.overrideWithValue(reader)],
    );
    final docId = await addRecord(c);
    // Metformin is already on the list, so it is offered unticked.
    final repo = c.read(medicationRepositoryProvider);
    final now = DateTime.now().toUtc();
    await repo.saveMedication(
      uid(c),
      Medication(
        id: repo.newId(uid(c)),
        name: 'Metformin',
        strength: '500 mg',
        startDate: DateTime.utc(2026, 1, 1),
        createdAt: now,
        updatedAt: now,
      ),
      isNew: true,
    );
    await tester.pumpAndSettle();

    await go(tester, c, '/records/$docId');
    await tapVisible(tester, find.text('Read medications from the file'));
    expect(reader.reads, 1);
    expect(find.textContaining('may be wrong or incomplete'), findsOneWidget);
    expect(find.text('Dr. Riley Example'), findsOneWidget);
    expect(find.text('December 1, 2026'), findsOneWidget);
    expect(find.text('Atorvastatin'), findsOneWidget);
    expect(find.text('Already in your medication list'), findsOneWidget);
    expect(find.text('Add 2 medications'), findsOneWidget);

    // Correct a value before adding.
    await tester.enterText(
      find.widgetWithText(TextField, 'Take 1 capsule by mouth once daily.'),
      'Take 1 capsule by mouth once daily with food.',
    );
    await tapVisible(tester, find.text('Add 2 medications'));

    final meds = c.read(medicationsProvider).value!;
    expect(meds.map((m) => m.name).toSet(), {
      'Metformin',
      'Atorvastatin',
      'Vitamin D3',
    });
    final a = meds.singleWhere((m) => m.name == 'Atorvastatin');
    expect(a.strength, '20 mg');
    expect(a.form, MedicationForm.tablet);
    expect(a.instructions, 'Take 1 tablet by mouth once daily in the evening.');
    expect(a.prescriber, 'Dr. Riley Example');
    expect(a.startDate, DateTime.utc(2026, 12, 1));
    expect(a.documentId, docId);
    expect(a.notes, startsWith('Qty 30, Refills 2'));
    final d = meds.singleWhere((m) => m.name == 'Vitamin D3');
    expect(d.form, MedicationForm.capsule);
    expect(d.instructions, 'Take 1 capsule by mouth once daily with food.');
    // Back on the record, which lists what was added.
    expect(find.text('Added from this record'), findsOneWidget);
  });

  testWidgets('nothing found offers to add by hand or to vision history', (
    tester,
  ) async {
    final c = await pumpApp(
      tester,
      overrides: [
        documentTextReaderProvider.overrideWithValue(
          FakeTextReader('OD -2.25 -0.75 x 180'),
        ),
      ],
    );
    final docId = await addRecord(c);
    await go(tester, c, '/records/$docId/read-medications');
    await tester.pumpAndSettle();
    expect(find.textContaining('No medications were found'), findsOneWidget);
    expect(find.text('Add a medication myself'), findsOneWidget);
    expect(find.text('Add to vision history'), findsOneWidget);
    expect(c.read(medicationsProvider).value, isEmpty);
  });
}
