import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_health_records/models/medication.dart';
import 'package:personal_health_records/providers.dart';

import 'helpers.dart';

void main() {
  testWidgets(
    'medications: add, purchases with receipt, reminders, Today, status, '
    'delete',
    (tester) async {
      final c = await pumpApp(tester);
      final u = uid(c);
      final repo = c.read(medicationRepositoryProvider);

      // Add via the form, with validation.
      await go(tester, c, '/medications');
      await tapVisible(tester, find.text('Add medication'));
      await tapVisible(
        tester,
        find.widgetWithText(FilledButton, 'Save medication'),
      );
      expect(find.text('Enter your medication name'), findsOneWidget);
      final f = find.byType(TextFormField);
      await tester.enterText(f.at(0), 'Atorvastatin');
      await tester.enterText(f.at(1), '10 mg');
      await tester.enterText(f.at(2), '1 tablet once daily in the evening');
      await tester.enterText(f.at(3), 'Dr. Jamie Example');
      await tapVisible(
        tester,
        find.widgetWithText(FilledButton, 'Save medication'),
      );
      expect(find.text('Atorvastatin 10 mg'), findsOneWidget);
      expect(find.textContaining('ask your pharmacist'), findsOneWidget);
      final med = c.read(medicationsProvider).value!.single;

      // Purchase via the form (no receipt).
      await tapVisible(tester, find.widgetWithText(TextButton, 'Add').last);
      await tester.enterText(
        find.widgetWithText(TextField, 'Pharmacy (optional)'),
        'Corner Pharmacy',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Quantity (optional)'),
        '30 tablets',
      );
      await tapVisible(
        tester,
        find.widgetWithText(FilledButton, 'Save purchase'),
      );
      expect(
        find.textContaining('Corner Pharmacy · 30 tablets'),
        findsOneWidget,
      );

      // Purchase with a receipt photo (what the picker hands over).
      await repo.addPurchase(
        u,
        Purchase(
          id: '',
          medicationId: med.id,
          date: DateTime.utc(2026, 11, 2),
          pharmacy: 'Online Pharmacy',
          quantity: '90 tablets',
          createdAt: DateTime.now().toUtc(),
        ),
        fixture('sample-vitamin-d-photo-2026-11-02.jpg'),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Open receipt'), findsOneWidget);
      final withReceipt = c
          .read(purchasesProvider)
          .value!
          .firstWhere((p) => p.receipt != null);
      expect(
        await repo.receiptBytes(withReceipt.receipt!),
        fixture('sample-vitamin-d-photo-2026-11-02.jpg').bytes,
      );

      // Reminder: weekday rule needs days; then a twice-daily reminder.
      await tapVisible(tester, find.widgetWithText(TextButton, 'Add').first);
      expect(find.textContaining('Notifications are on'), findsOneWidget);
      await tapVisible(tester, find.text('Every day'));
      await tester.tap(find.text('On certain days of the week').last);
      await tester.pumpAndSettle();
      await tapVisible(
        tester,
        find.widgetWithText(FilledButton, 'Review and save'),
      );
      expect(find.text('Choose at least one day of the week.'), findsOneWidget);
      tester
          .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
          .hideCurrentSnackBar();
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('On certain days of the week'));
      await tester.tap(find.text('Every day').last);
      await tester.pumpAndSettle();
      await tapVisible(
        tester,
        find.widgetWithText(FilledButton, 'Review and save'),
      );
      expect(find.text('Review your reminder'), findsOneWidget);
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(find.text('No reminders set.'), findsNothing);

      // Second reminder added directly with two times.
      final today = DateTime.now();
      final start = DateTime.utc(today.year, today.month, today.day);
      await repo.saveReminder(
        u,
        ReminderSchedule(
          id: 'r2',
          medicationId: med.id,
          times: const [DoseTime(21, 0), DoseTime(13, 0)],
          startDate: start,
          createdAt: start,
          updatedAt: start,
        ),
        isNew: true,
      );

      // Today: three doses, mark, change, clear.
      await go(tester, c, '/today');
      expect(find.text('0 of 3 recorded'), findsOneWidget);
      await tester.tap(find.text('Taken').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Skipped').at(1));
      await tester.pumpAndSettle();
      expect(find.text('2 of 3 recorded'), findsOneWidget);
      await tester.tap(find.text('Taken').first); // tap again clears
      await tester.pumpAndSettle();
      expect(find.text('1 of 3 recorded'), findsOneWidget);
      // Yesterday has nothing (reminders start today).
      await tapVisible(tester, find.byTooltip('Previous day'));
      expect(find.text('No reminders scheduled for this day.'), findsOneWidget);
      await tapVisible(tester, find.byTooltip('Next day'));
      expect(find.text('1 of 3 recorded'), findsOneWidget);

      // Pausing a reminder removes its doses from Today.
      await go(tester, c, '/medications/${med.id}');
      await tapVisible(tester, find.byType(Switch).last);
      expect(find.text('Paused'), findsWidgets);
      await go(tester, c, '/today');
      expect(find.textContaining('of 1 recorded'), findsOneWidget);

      // Pausing the medication hides all its doses.
      await go(tester, c, '/medications/${med.id}');
      await tapVisible(tester, find.text('Paused').first);
      expect(
        c.read(medicationsProvider).value!.single.status,
        MedicationStatus.paused,
      );
      await go(tester, c, '/today');
      expect(find.text('No reminders scheduled for this day.'), findsOneWidget);
      await go(tester, c, '/medications');
      expect(find.text('Paused (1)'), findsOneWidget);

      // Delete cascades to reminders, purchases and receipt.
      await go(tester, c, '/medications/${med.id}');
      await tapVisible(tester, find.byTooltip('Delete'));
      expect(find.textContaining('mark it as discontinued'), findsOneWidget);
      await tapVisible(tester, find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(c.read(medicationsProvider).value, isEmpty);
      expect(c.read(remindersProvider).value, isEmpty);
      expect(c.read(purchasesProvider).value, isEmpty);
      expect(() => repo.receiptUrl(withReceipt.receipt!), throwsA(anything));
    },
  );
}
