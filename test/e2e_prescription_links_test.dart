import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_health_records/models/health_document.dart';
import 'package:personal_health_records/providers.dart';

import 'helpers.dart';

void main() {
  Future<String> addRecord(
    WidgetTester tester,
    dynamic c,
    String title,
    DateTime date,
    String provider,
    String file,
  ) async {
    final repo = c.read(documentRepositoryProvider);
    final u = uid(c);
    final now = DateTime.now().toUtc();
    final id = repo.newId(u);
    await repo.create(
      u,
      HealthDocument(
        id: id,
        category: DocumentCategory.prescription,
        title: title,
        recordDate: date,
        provider: provider,
        createdAt: now,
        updatedAt: now,
      ),
      fixture(file),
    );
    return id;
  }

  testWidgets('a medication prescription record becomes a linked medication', (
    tester,
  ) async {
    final c = await pumpApp(tester);
    final docId = await addRecord(
      tester,
      c,
      'Prescription from Dr. Example',
      DateTime.utc(2026, 12, 1),
      'Dr. Riley Example',
      'sample-medication-rx-2026-12-01.pdf',
    );
    await go(tester, c, '/records/$docId');
    expect(find.text('Add to your history'), findsOneWidget);

    await tapVisible(tester, find.text('Add to my medications'));
    expect(find.text('Add medication'), findsWidgets);
    // Prescriber and date come from the record.
    expect(find.text('Dr. Riley Example'), findsOneWidget);
    expect(find.text('December 1, 2026'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), 'Atorvastatin');
    await tester.enterText(find.byType(TextFormField).at(1), '20 mg');
    await tapVisible(
      tester,
      find.widgetWithText(FilledButton, 'Save medication'),
    );

    final med = c
        .read(medicationsProvider)
        .value!
        .singleWhere((m) => m.name == 'Atorvastatin');
    expect(med.documentId, docId);
    expect(med.prescriber, 'Dr. Riley Example');
    expect(med.startDate, DateTime.utc(2026, 12, 1));

    // The medication shows where it came from, and links back.
    expect(find.text('From this prescription record'), findsOneWidget);
    await tapVisible(tester, find.text('Prescription from Dr. Example'));
    expect(find.text('Added from this record'), findsOneWidget);
    expect(find.text('Atorvastatin 20 mg'), findsOneWidget);
  });

  testWidgets('an eye prescription record becomes linked vision history', (
    tester,
  ) async {
    final c = await pumpApp(tester);
    final docId = await addRecord(
      tester,
      c,
      'Glasses prescription Nov 2026',
      DateTime.utc(2026, 11, 20),
      'Maple Grove Eye Clinic',
      'sample-eye-glasses-rx-2026-11-20.pdf',
    );
    await go(tester, c, '/records/$docId');
    await tapVisible(tester, find.text('Add to vision history'));

    expect(find.text('Maple Grove Eye Clinic'), findsOneWidget);
    final fields = find.byType(TextFormField);
    // provider, then R/L sphere, R/L cylinder, R/L axis ...
    await tester.enterText(fields.at(1), '-2.25');
    await tester.enterText(fields.at(2), '-2.00');
    await tester.enterText(fields.at(3), '-0.75');
    await tester.enterText(fields.at(4), '-0.50');
    await tester.enterText(fields.at(5), '180');
    await tester.enterText(fields.at(6), '175');
    await tapVisible(
      tester,
      find.widgetWithText(FilledButton, 'Save prescription'),
    );

    final rx = c.read(visionProvider).value!.single;
    expect(rx.documentId, docId);
    expect(rx.provider, 'Maple Grove Eye Clinic');
    expect(rx.date, DateTime.utc(2026, 11, 20));

    await go(tester, c, '/records/$docId');
    expect(find.text('Added from this record'), findsOneWidget);
    expect(find.text('Glasses prescription'), findsOneWidget);
  });

  testWidgets('other record types do not offer to add to history', (
    tester,
  ) async {
    final c = await pumpApp(tester);
    final repo = c.read(documentRepositoryProvider);
    final u = uid(c);
    final now = DateTime.now().toUtc();
    final id = repo.newId(u);
    await repo.create(
      u,
      HealthDocument(
        id: id,
        category: DocumentCategory.labResult,
        title: 'CBC',
        recordDate: DateTime.utc(2026, 3, 14),
        createdAt: now,
        updatedAt: now,
      ),
      fixture('sample-cbc-2026-03-14.pdf'),
    );
    await go(tester, c, '/records/$id');
    expect(find.text('Add to your history'), findsNothing);
  });
}
