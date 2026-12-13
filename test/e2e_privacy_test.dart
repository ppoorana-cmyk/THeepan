import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_health_records/main.dart';
import 'package:personal_health_records/models/appointment.dart';
import 'package:personal_health_records/models/health_document.dart';
import 'package:personal_health_records/models/measurement.dart';
import 'package:personal_health_records/models/medication.dart';
import 'package:personal_health_records/providers.dart';

import 'helpers.dart';

Future<void> seed(ProviderContainer c) async {
  final u = uid(c);
  final now = DateTime.now().toUtc();
  final docs = c.read(documentRepositoryProvider);
  await docs.create(
    u,
    HealthDocument(
      id: 'cbc',
      category: DocumentCategory.labResult,
      title: 'CBC <sample>',
      recordDate: DateTime.utc(2026, 3, 14),
      provider: 'Maplewood Sample Diagnostics',
      createdAt: now,
      updatedAt: now,
    ),
    fixture('sample-cbc-2026-03-14.pdf'),
  );
  final meds = c.read(medicationRepositoryProvider);
  await meds.saveMedication(
    u,
    Medication(
      id: 'm1',
      name: 'Samplemycin',
      strength: '250 mg',
      startDate: DateTime.utc(2026, 1, 1),
      createdAt: now,
      updatedAt: now,
    ),
    isNew: true,
  );
  await c
      .read(measurementRepositoryProvider)
      .save(
        u,
        Measurement(
          id: 'bp',
          type: MeasurementType.bloodPressure,
          value: 118,
          value2: 76,
          unit: 'mmHg',
          takenAt: DateTime.utc(2026, 11, 1, 8),
          note: 'after "walk"',
          createdAt: now,
          updatedAt: now,
        ),
        isNew: true,
      );
  await c
      .read(appointmentRepositoryProvider)
      .save(
        u,
        Appointment(
          id: 'a1',
          title: 'Eye exam',
          provider: 'Bright Eyes',
          startsAt: DateTime.utc(2026, 12, 20, 15),
          createdAt: now,
          updatedAt: now,
        ),
        isNew: true,
      );
}

void main() {
  testWidgets('export: shows what is included, then saves a readable zip', (
    tester,
  ) async {
    late Uint8List saved;
    late String savedName;
    final c = await pumpApp(tester);
    await seed(c);
    // Capture the file instead of opening a save dialog.
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: ProviderContainer(
          parent: c,
          overrides: [
            saveFileProvider.overrideWithValue((name, bytes, _) async {
              savedName = name;
              saved = bytes;
              return true;
            }),
          ],
        ),
        child: const HealthRecordsApp(),
      ),
    );
    await tester.pumpAndSettle();

    await go(tester, c, '/profile');
    await tapVisible(tester, find.text('Export your information'));
    expect(find.text('Records (1)'), findsOneWidget);
    expect(find.text('Measurements (1)'), findsOneWidget);
    expect(find.text('Include uploaded files (1)'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('This export will include:'),
      200,
    );
    expect(find.textContaining('This export will include:'), findsOneWidget);

    // Leave out appointments; the summary updates.
    await tapVisible(tester, find.text('Appointments (1)'));
    expect(find.textContaining('appointments (1)'), findsNothing);

    await tapVisible(tester, find.text('Create export'));
    expect(find.textContaining('Saved health-records-'), findsOneWidget);
    expect(savedName, endsWith('.zip'));

    final zip = ZipDecoder().decodeBytes(saved);
    final names = zip.files.map((f) => f.name).toSet();
    expect(
      names,
      containsAll([
        'report.html',
        'data.json',
        'measurements.csv',
        'README.txt',
        'files/cbc-sample-cbc-2026-03-14.pdf',
      ]),
    );
    String text(String n) =>
        utf8.decode(zip.files.firstWhere((f) => f.name == n).content);
    final html = text('report.html');
    expect(html, contains('CBC &lt;sample&gt;')); // escaped
    expect(html, contains('118/76 mmHg'));
    expect(html, contains('Samplemycin 250 mg'));
    expect(html, isNot(contains('Eye exam')));
    final json = jsonDecode(text('data.json')) as Map<String, dynamic>;
    expect(json.containsKey('appointments'), isFalse);
    expect(
      (json['documents'] as List).single['recordDate'],
      startsWith('2026-03-14'),
    );
    expect(text('measurements.csv'), contains('"after ""walk"""'));

    // The export is in the activity log.
    await go(tester, c, '/activity');
    expect(find.text('Created an export of your information'), findsOneWidget);
    expect(find.text('Added a measurement'), findsOneWidget);
  });

  testWidgets('opening a file is logged', (tester) async {
    final c = await pumpApp(tester);
    await seed(c);
    await c.read(documentRepositoryProvider).recordFileOpened(uid(c), 'cbc');
    await go(tester, c, '/activity');
    expect(find.text('Opened the file of a record'), findsOneWidget);
  });

  testWidgets('delete account: needs password and DELETE, removes all data', (
    tester,
  ) async {
    final c = await pumpApp(tester);
    await seed(c);
    final u = uid(c);
    await go(tester, c, '/profile');
    await tapVisible(tester, find.text('Delete account'));
    final button = find.widgetWithText(FilledButton, 'Delete my account');
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.enterText(find.byType(TextField).at(0), 'pw123456');
    await tester.enterText(find.byType(TextField).at(1), 'delete');
    await tester.pump();
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.enterText(find.byType(TextField).at(1), 'DELETE');
    await tester.pump();
    await tapVisible(tester, button);

    expect(find.text('Sign in'), findsWidgets);
    expect(c.read(authServiceProvider).currentUser, isNull);
    final data = await c.read(exportServiceProvider).load(u);
    expect(data.profile, isNull);
    expect(data.documents, isEmpty);
    expect(data.medications, isEmpty);
    expect(data.measurements, isEmpty);
    expect(data.appointments, isEmpty);
    expect(data.activity, isEmpty);
  });

  testWidgets('privacy: sign-in logged, notice viewable, password change', (
    tester,
  ) async {
    final c = await pumpApp(tester, signedIn: false);
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'demo@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'pw123456');
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Sign in'));
    await c
        .read(profileRepositoryProvider)
        .acceptConsent(uid(c), currentConsentVersion);
    await tester.pumpAndSettle();

    await go(tester, c, '/privacy');
    expect(find.textContaining('You accepted version 2'), findsOneWidget);
    expect(find.text('Your control'), findsOneWidget);

    await go(tester, c, '/change-password');
    await tester.enterText(find.byType(TextFormField).at(0), 'pw123456');
    await tester.enterText(find.byType(TextFormField).at(1), 'newpass123');
    await tester.enterText(find.byType(TextFormField).at(2), 'different1');
    await tapVisible(
      tester,
      find.widgetWithText(FilledButton, 'Change password'),
    );
    expect(find.text('The passwords do not match'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(2), 'newpass123');
    await tapVisible(
      tester,
      find.widgetWithText(FilledButton, 'Change password'),
    );

    await go(tester, c, '/activity');
    expect(find.text('Signed in'), findsOneWidget);
    expect(find.textContaining(' on '), findsWidgets);
    expect(find.text('Changed the password'), findsOneWidget);
    expect(find.text('Accepted the data-use notice'), findsOneWidget);
  });
}
