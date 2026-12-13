import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_health_records/models/health_document.dart';
import 'package:personal_health_records/models/vision_prescription.dart';
import 'package:personal_health_records/providers.dart';

import 'helpers.dart';

void main() {
  testWidgets('eye prescriptions: validate, add, link, compare, edit, delete', (
    tester,
  ) async {
    final c = await pumpApp(tester);
    final u = uid(c);
    final now = DateTime.now().toUtc();
    // A prescription document to link to.
    final docs = c.read(documentRepositoryProvider);
    await docs.create(
      u,
      HealthDocument(
        id: docs.newId(u),
        category: DocumentCategory.prescription,
        title: 'Eye exam Rx',
        recordDate: DateTime.utc(2024, 5, 1),
        createdAt: now,
        updatedAt: now,
      ),
      null,
    );
    // An older prescription.
    final vision = c.read(visionRepositoryProvider);
    await vision.save(
      u,
      VisionPrescription(
        id: 'old',
        date: DateTime.utc(2023, 5, 1),
        right: const EyeValues(sphere: -1.25, cylinder: -0.5, axis: 90),
        left: const EyeValues(sphere: -1.0),
        pd: 63,
        createdAt: now,
        updatedAt: now,
      ),
      isNew: true,
    );

    await go(tester, c, '/vision');
    expect(find.textContaining('Newest first.'), findsOneWidget);
    await tapVisible(tester, find.text('Add prescription'));

    final f = find.byType(TextFormField);
    // provider, R/L sph, R/L cyl, R/L axis, R/L add, R/L prism, then PD...
    // Validation: bad number, off-step, cylinder without axis.
    await tester.enterText(f.at(1), 'abc');
    await tester.enterText(f.at(2), '-1.30');
    await tester.enterText(f.at(3), '-0.75');
    await tapVisible(
      tester,
      find.widgetWithText(FilledButton, 'Save prescription'),
    );
    expect(find.text('Enter a number like -1.25'), findsOneWidget);
    expect(find.text('Use steps of 0.25 (e.g. -1.25, -1.50)'), findsOneWidget);
    expect(find.text('Axis is needed with a cylinder'), findsOneWidget);

    // Valid values.
    await tester.enterText(f.at(1), '-1.75');
    await tester.enterText(f.at(2), 'plano');
    await tester.enterText(f.at(5), '105');
    await tester.enterText(f.at(0), 'Bright Eyes Optometry');
    final pd = find.widgetWithText(TextFormField, 'PD (mm, optional)');
    await tester.ensureVisible(pd);
    await tester.enterText(pd, '63');
    await tapVisible(tester, find.text('None'));
    await tester.tap(find.textContaining('Eye exam Rx').last);
    await tester.pumpAndSettle();
    await tapVisible(
      tester,
      find.widgetWithText(FilledButton, 'Save prescription'),
    );

    // Detail.
    expect(find.text('Glasses prescription'), findsOneWidget);
    expect(find.text('-1.75'), findsOneWidget);
    expect(find.text('0.00'), findsOneWidget);
    expect(find.text('105°'), findsOneWidget);
    expect(find.text('Entered by you'), findsOneWidget);
    expect(find.text('Eye exam Rx'), findsOneWidget); // linked record

    // History and compare.
    await go(tester, c, '/vision');
    expect(find.byType(Checkbox), findsNWidgets(2));
    await tester.tap(find.byType(Checkbox).at(0));
    await tester.pump();
    await tester.tap(find.byType(Checkbox).at(1));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Compare'));
    expect(find.text('Compare prescriptions'), findsOneWidget);
    expect(find.text('Right eye sphere'), findsOneWidget);
    expect(find.text('-0.50'), findsWidgets); // the sphere change
    expect(find.text('Right eye axis'), findsOneWidget);
    expect(find.text('+15°'), findsOneWidget);
    expect(find.text('Left eye sphere'), findsOneWidget);
    expect(find.textContaining('does not explain why'), findsOneWidget);
    for (final w in ['worse', 'better', 'improv']) {
      expect(find.textContaining(w), findsNothing);
    }

    // Edit then delete the new one.
    final newId = c
        .read(visionProvider)
        .value!
        .firstWhere((r) => r.id != 'old')
        .id;
    await go(tester, c, '/vision/$newId');
    await tapVisible(tester, find.byTooltip('Edit'));
    await tapVisible(tester, find.text('Contact lenses'));
    await tapVisible(
      tester,
      find.widgetWithText(FilledButton, 'Save prescription'),
    );
    expect(find.text('Contact lenses prescription'), findsOneWidget);
    await tapVisible(tester, find.byTooltip('Delete'));
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Delete'));
    expect(c.read(visionProvider).value!.map((r) => r.id), ['old']);
  });
}
