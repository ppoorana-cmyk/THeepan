import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_health_records/models/appointment.dart';
import 'package:personal_health_records/models/measurement.dart';
import 'package:personal_health_records/providers.dart';

import 'helpers.dart';

const screens = [
  '/',
  '/profile',
  '/records',
  '/records/new',
  '/vision',
  '/vision/new',
  '/medications',
  '/medications/new',
  '/today',
  '/measurements',
  '/measurements/new?type=bloodPressure',
  '/appointments',
  '/appointments/new',
  '/wellness',
  '/wellness/eating-variety',
  '/wellness/preferences',
  '/export',
  '/activity',
  '/delete-account',
  '/privacy',
  '/change-password',
];

Future<void> seed(dynamic c) async {
  final u = uid(c);
  final now = DateTime.now().toUtc();
  await c
      .read(measurementRepositoryProvider)
      .save(
        u,
        Measurement(
          id: 'm',
          type: MeasurementType.weight,
          value: 70,
          unit: 'kg',
          takenAt: now.subtract(const Duration(days: 3)),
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
          id: 'a',
          title: 'Check-up',
          provider: 'Clinic',
          startsAt: now.add(const Duration(hours: 2)),
          createdAt: now,
          updatedAt: now,
        ),
        isNew: true,
      );
}

void main() {
  for (final path in screens) {
    testWidgets('accessibility guidelines: $path', (tester) async {
      final handle = tester.ensureSemantics();
      final c = await pumpApp(tester);
      await seed(c);
      await go(tester, c, path);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });

    testWidgets('small phone, large text (200%), no overflow: $path', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final c = await pumpApp(tester);
      // A small phone (320 x 640 points).
      tester.view.physicalSize = const Size(800, 1600);
      await seed(c);
      await go(tester, c, path);
      final ctx = tester.element(find.byType(Scaffold).last);
      expect(MediaQuery.textScalerOf(ctx).scale(10), 20);
      expect(MediaQuery.sizeOf(ctx).width, 320);
      expect(tester.takeException(), isNull);
    });
  }
}
