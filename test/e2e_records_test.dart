import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_health_records/models/health_document.dart';
import 'package:personal_health_records/providers.dart';

import 'helpers.dart';

void main() {
  testWidgets(
    'sample lab results: upload, search, filter, view, edit, delete',
    (tester) async {
      final c = await pumpApp(tester);
      final repo = c.read(documentRepositoryProvider);
      final u = uid(c);
      final now = DateTime.now().toUtc();

      Future<void> add(
        String title,
        DateTime date,
        String file, {
        DocumentCategory cat = DocumentCategory.labResult,
        String provider = 'Maplewood Sample Diagnostics',
        List<String> tags = const [],
      }) async {
        await repo.create(
          u,
          HealthDocument(
            id: repo.newId(u),
            category: cat,
            title: title,
            recordDate: date,
            provider: provider,
            tags: tags,
            createdAt: now,
            updatedAt: now,
          ),
          fixture(file),
        );
      }

      // The same uploads the add-record screen performs after picking a file.
      await add('CBC', DateTime.utc(2026, 3, 14), 'sample-cbc-2026-03-14.pdf');
      await add(
        'Lipid panel',
        DateTime.utc(2026, 3, 14),
        'sample-lipid-panel-2026-03-14.pdf',
        tags: const ['cholesterol'],
      );
      await add(
        'Metabolic panel and A1c',
        DateTime.utc(2025, 9, 2),
        'sample-metabolic-a1c-2025-09-02.pdf',
      );
      await add(
        'Vitamin D',
        DateTime.utc(2026, 11, 2),
        'sample-vitamin-d-photo-2026-11-02.jpg',
      );

      await go(tester, c, '/records');
      for (final t in [
        'CBC',
        'Lipid panel',
        'Metabolic panel and A1c',
        'Vitamin D',
      ]) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      // Newest first.
      final ys = [
        'Vitamin D',
        'CBC',
        'Metabolic panel and A1c',
      ].map((t) => tester.getTopLeft(find.text(t)).dy).toList();
      expect(ys[0] < ys[1] && ys[1] < ys[2], isTrue);

      // Search by tag and by words.
      await tester.enterText(find.byType(TextField).first, 'cholesterol');
      await tester.pumpAndSettle();
      expect(find.text('Lipid panel'), findsOneWidget);
      expect(find.text('CBC'), findsNothing);
      await tester.enterText(find.byType(TextField).first, 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('No records match your search.'), findsOneWidget);
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      expect(find.text('CBC'), findsOneWidget);

      // Add a record by hand (no file) with another type and provider.
      await tapVisible(tester, find.text('Add record'));
      await tapVisible(tester, find.text('Lab result'));
      await tester.tap(find.text('Visit summary').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'Annual physical',
      );
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'Dr. Jamie Example',
      );
      await tapVisible(
        tester,
        find.widgetWithText(FilledButton, 'Save record'),
      );
      expect(find.text('Annual physical'), findsOneWidget); // detail page
      expect(find.textContaining('Visit summary'), findsOneWidget);
      await go(tester, c, '/records');
      expect(find.text('Annual physical'), findsOneWidget);

      // Filter by type.
      await tapVisible(tester, find.text('All types'));
      await tester.tap(find.text('Visit summary').last);
      await tester.pumpAndSettle();
      expect(find.text('Annual physical'), findsOneWidget);
      expect(find.text('CBC'), findsNothing);
      await tapVisible(tester, find.text('Visit summary').first);
      await tester.tap(find.text('All types').last);
      await tester.pumpAndSettle();

      // Filter by provider.
      await tapVisible(tester, find.text('All providers'));
      await tester.tap(find.text('Dr. Jamie Example').last);
      await tester.pumpAndSettle();
      expect(find.text('Annual physical'), findsOneWidget);
      expect(find.text('Lipid panel'), findsNothing);
      await tapVisible(tester, find.text('Dr. Jamie Example').first);
      await tester.tap(find.text('All providers').last);
      await tester.pumpAndSettle();
      expect(find.text('Lipid panel'), findsOneWidget);

      // View a PDF record: original file kept, byte for byte.
      await tapVisible(tester, find.text('Lipid panel'));
      expect(find.text('sample-lipid-panel-2026-03-14.pdf'), findsOneWidget);
      expect(find.textContaining('Original file'), findsOneWidget);
      expect(find.textContaining('Added'), findsOneWidget);
      final doc = c
          .read(documentsProvider)
          .value!
          .firstWhere((d) => d.title == 'Lipid panel');
      final bytes = await repo.downloadBytes(doc.attachment!);
      expect(bytes, fixture('sample-lipid-panel-2026-03-14.pdf').bytes);
      expect(find.text('Open'), findsOneWidget);

      // Edit.
      await tapVisible(tester, find.byTooltip('Edit'));
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'Lipid panel (fasting)',
      );
      await tapVisible(
        tester,
        find.widgetWithText(FilledButton, 'Save record'),
      );
      expect(find.text('Lipid panel (fasting)'), findsOneWidget);

      // Image record shows a preview.
      await go(tester, c, '/records');
      await tapVisible(tester, find.text('Vitamin D'));
      expect(find.byType(Image), findsOneWidget);

      // Delete removes the record and its file.
      final vit = c
          .read(documentsProvider)
          .value!
          .firstWhere((d) => d.title == 'Vitamin D');
      await tapVisible(tester, find.byTooltip('Delete'));
      expect(find.text('Delete this record?'), findsOneWidget);
      await tapVisible(tester, find.widgetWithText(FilledButton, 'Delete'));
      expect(find.text('Vitamin D'), findsNothing);
      expect(c.read(documentsProvider).value!.length, 4);
      expect(() => repo.downloadUrl(vit.attachment!), throwsA(anything));
    },
  );
}
