import 'package:flutter_test/flutter_test.dart';
import 'package:personal_health_records/models/health_document.dart';

HealthDocument doc(
  String id, {
  String title = 'Record',
  DocumentCategory category = DocumentCategory.labResult,
  DateTime? date,
  String provider = '',
  String notes = '',
  List<String> tags = const [],
}) {
  final t = DateTime.utc(2026, 1, 1);
  return HealthDocument(
    id: id,
    category: category,
    title: title,
    recordDate: date ?? t,
    provider: provider,
    notes: notes,
    tags: tags,
    createdAt: t,
    updatedAt: t,
  );
}

void main() {
  group('HealthDocument', () {
    test('round-trips through a map', () {
      final d = HealthDocument(
        id: 'd1',
        category: DocumentCategory.imaging,
        title: 'Chest X-ray',
        recordDate: DateTime.utc(2025, 6, 3),
        provider: 'General Hospital',
        notes: 'Routine',
        tags: const ['xray'],
        attachment: const Attachment(
          storagePath: 'users/u/documents/d1/a-x.pdf',
          fileName: 'x.pdf',
          contentType: 'application/pdf',
          sizeBytes: 1234,
        ),
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 2),
      );
      final back = HealthDocument.fromMap('d1', d.toMap());
      expect(back.category, DocumentCategory.imaging);
      expect(back.title, 'Chest X-ray');
      expect(back.recordDate, DateTime.utc(2025, 6, 3));
      expect(back.tags, ['xray']);
      expect(back.attachment!.fileName, 'x.pdf');
      expect(back.attachment!.isPdf, isTrue);
      expect(back.updatedAt, DateTime.utc(2026, 1, 2));
    });

    test('unknown category falls back to Other', () {
      expect(
        HealthDocument.fromMap('x', {'category': 'nope'}).category,
        DocumentCategory.other,
      );
    });
  });

  group('UploadPolicy', () {
    test('accepts supported files', () {
      expect(UploadPolicy.validate('scan.PDF', 1000), isNull);
      expect(UploadPolicy.contentTypeFor('photo.jpeg'), 'image/jpeg');
    });
    test('rejects unsupported, empty and oversized files', () {
      expect(UploadPolicy.validate('notes.docx', 10), isNotNull);
      expect(UploadPolicy.validate('noext', 10), isNotNull);
      expect(UploadPolicy.validate('a.png', 0), isNotNull);
      expect(
        UploadPolicy.validate('a.png', UploadPolicy.maxBytes + 1),
        isNotNull,
      );
    });
  });

  group('DocumentFilter', () {
    final docs = [
      doc(
        'a',
        title: 'Blood work',
        date: DateTime.utc(2026, 3, 1),
        provider: 'City Lab',
        tags: const ['cholesterol'],
      ),
      doc(
        'b',
        title: 'Knee MRI',
        category: DocumentCategory.imaging,
        date: DateTime.utc(2025, 11, 20),
        provider: 'General Hospital',
      ),
      doc(
        'c',
        title: 'Flu shot',
        category: DocumentCategory.vaccination,
        date: DateTime.utc(2024, 10, 5),
        notes: 'Pharmacy clinic',
      ),
    ];

    test('empty filter returns all, newest first', () {
      expect(const DocumentFilter().apply(docs).map((d) => d.id), [
        'a',
        'b',
        'c',
      ]);
    });

    test('search matches title, notes, provider and tags, all words', () {
      ids(String q) =>
          DocumentFilter(query: q).apply(docs).map((d) => d.id).toList();
      expect(ids('mri'), ['b']);
      expect(ids('pharmacy'), ['c']);
      expect(ids('city'), ['a']);
      expect(ids('cholesterol'), ['a']);
      expect(ids('blood city'), ['a']);
      expect(ids('blood hospital'), isEmpty);
    });

    test('filters by category and provider (case-insensitive)', () {
      expect(
        const DocumentFilter(category: DocumentCategory.imaging)
            .apply(docs)
            .single
            .id,
        'b',
      );
      expect(
        const DocumentFilter(provider: 'city lab').apply(docs).single.id,
        'a',
      );
    });

    test('date range is inclusive of both ends', () {
      final f = DocumentFilter(
        from: DateTime(2025, 11, 20),
        to: DateTime(2026, 3, 1),
      );
      expect(f.apply(docs).map((d) => d.id), ['a', 'b']);
    });
  });

  test('providersOf lists distinct providers alphabetically', () {
    final list = providersOf([
      doc('1', provider: 'Zeta Clinic'),
      doc('2', provider: 'alpha lab'),
      doc('3', provider: 'Alpha Lab'),
      doc('4'),
    ]);
    expect(list, ['alpha lab', 'Zeta Clinic']);
  });

  test('parseTags trims and de-duplicates', () {
    expect(parseTags(' a, b ,, A, c '), ['a', 'b', 'c']);
  });
}
