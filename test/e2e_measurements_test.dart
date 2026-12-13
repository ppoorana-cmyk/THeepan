import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_health_records/models/appointment.dart';
import 'package:personal_health_records/models/measurement.dart';
import 'package:personal_health_records/providers.dart';
import 'package:personal_health_records/widgets/trend_chart.dart';

import 'helpers.dart';

void main() {
  testWidgets('measurements: add, validate, chart, edit, delete', (
    tester,
  ) async {
    final c = await pumpApp(tester);
    final u = uid(c);
    final repo = c.read(measurementRepositoryProvider);
    final now = DateTime.now().toUtc();
    await repo.save(
      u,
      Measurement(
        id: 'w1',
        type: MeasurementType.weight,
        value: 72,
        unit: 'kg',
        takenAt: now.subtract(const Duration(days: 20)),
        source: MeasurementSource.imported,
        createdAt: now,
        updatedAt: now,
      ),
      isNew: true,
    );

    await go(tester, c, '/');
    await tapVisible(tester, find.text('Measurements'));
    expect(find.byType(TrendChart), findsOneWidget);
    expect(find.text('72.0 kg'), findsOneWidget);
    expect(find.textContaining('Imported'), findsWidgets);

    // Blood pressure: validation then save.
    await tapVisible(tester, find.text('Blood pressure'));
    expect(find.text('No readings in this period'), findsOneWidget);
    await tapVisible(tester, find.text('Add blood pressure'));
    await tester.enterText(find.byType(TextFormField).at(0), '500');
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(find.textContaining('outside the range'), findsOneWidget);
    expect(find.text('Enter the diastolic value as a number'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), '118');
    await tester.enterText(find.byType(TextFormField).at(1), '76');
    await tester.enterText(find.byType(TextFormField).at(2), 'Home monitor');
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(find.text('118/76 mmHg'), findsOneWidget);
    expect(
      find.textContaining('Entered by you · Home monitor'),
      findsOneWidget,
    );
    expect(find.textContaining('systolic'), findsOneWidget);

    // Weight in pounds; chart switches unit.
    await tapVisible(tester, find.text('Weight'));
    await tapVisible(tester, find.text('Add weight'));
    await tapVisible(tester, find.text('lb'));
    await tester.enterText(find.byType(TextFormField).at(0), '160');
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(find.text('160.0 lb'), findsOneWidget);
    expect(find.text('Weight (lb)'), findsOneWidget);
    await tapVisible(tester, find.text('kg').first);
    expect(find.text('Weight (kg)'), findsOneWidget);

    // Edit, then delete.
    await tapVisible(tester, find.text('160.0 lb'));
    await tester.enterText(find.byType(TextFormField).at(0), '158');
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(find.text('158.0 lb'), findsOneWidget);
    await tapVisible(tester, find.text('158.0 lb'));
    await tapVisible(tester, find.byTooltip('Delete reading'));
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Delete'));
    expect(find.text('158.0 lb'), findsNothing);

    final stored = await repo.watchAll(u).first;
    expect(
      stored.map((m) => m.display),
      containsAll(['72.0 kg', '118/76 mmHg']),
    );
  });

  testWidgets('appointments: add, reminder shows, cancel, delete', (
    tester,
  ) async {
    final c = await pumpApp(tester);
    final u = uid(c);
    final repo = c.read(appointmentRepositoryProvider);
    final now = DateTime.now().toUtc();
    // Within its 1-day reminder window.
    await repo.save(
      u,
      Appointment(
        id: 'soon',
        title: 'Eye exam',
        provider: 'Bright Eyes Optometry',
        startsAt: now.add(const Duration(hours: 3)),
        location: '12 Main St',
        createdAt: now,
        updatedAt: now,
      ),
      isNew: true,
    );
    await go(tester, c, '/');
    expect(find.text('Coming up: Eye exam'), findsOneWidget);
    await go(tester, c, '/today');
    expect(find.text('Coming up: Eye exam'), findsOneWidget);

    await go(tester, c, '/');
    await tapVisible(tester, find.text('Appointments'));
    await tapVisible(tester, find.text('Add appointment'));
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(
      find.text('Enter a provider or what the appointment is for'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextFormField).at(0), 'Annual check-up');
    await tester.enterText(find.byType(TextFormField).at(1), 'Dr. Sample');
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(find.text('Annual check-up'), findsOneWidget);
    expect(find.textContaining('1 day before'), findsWidgets);

    // Cancel the eye exam: it moves to past and its reminder stops.
    await tapVisible(tester, find.text('Eye exam').last);
    await tapVisible(tester, find.text('Scheduled'));
    await tester.tap(find.text('Cancelled').last);
    await tester.pumpAndSettle();
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(find.text('Past and cancelled'), findsOneWidget);
    expect(find.text('Coming up: Eye exam'), findsNothing);

    // Delete it.
    await tapVisible(tester, find.text('Eye exam'));
    await tapVisible(tester, find.byTooltip('Delete appointment'));
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Delete'));
    expect(find.text('Eye exam'), findsNothing);
    final left = await repo.watchAll(u).first;
    expect(left.map((a) => a.title), ['Annual check-up']);
  });
}
