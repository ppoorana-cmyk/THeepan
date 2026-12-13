import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_health_records/demo.dart';
import 'package:personal_health_records/widgets/session_timeout.dart';

import 'fake_notifications.dart';

import 'package:personal_health_records/main.dart';
import 'package:personal_health_records/providers.dart';
import 'package:personal_health_records/router.dart';

void main() {
  testWidgets('add a medication and reminder, then mark the dose taken', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final notifications = FakeNotificationService();
    final container = ProviderContainer(
      overrides: [
        ...demoOverrides(),
        sessionTimeoutProvider.overrideWithValue(null),
        notificationServiceProvider.overrideWithValue(notifications),
      ],
    );
    addTearDown(container.dispose);
    await container.read(authServiceProvider).signIn('a@b.co', 'pw123456');
    final uid = container.read(authServiceProvider).currentUser!.uid;
    await container
        .read(profileRepositoryProvider)
        .acceptConsent(uid, currentConsentVersion);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const HealthRecordsApp(),
      ),
    );
    await tester.pumpAndSettle();
    container.read(routerProvider).go('/medications');
    await tester.pumpAndSettle();
    expect(find.textContaining('No medications yet'), findsOneWidget);

    await tester.tap(find.text('Add medication'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Metformin');
    await tester.enterText(find.byType(TextFormField).at(1), '500 mg');
    final save = find.widgetWithText(FilledButton, 'Save medication');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(find.text('Metformin 500 mg'), findsOneWidget);
    expect(find.text('No reminders set.'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Add').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Notifications are on'), findsOneWidget);
    final review = find.widgetWithText(FilledButton, 'Review and save');
    await tester.ensureVisible(review);
    await tester.tap(review);
    await tester.pumpAndSettle();
    expect(find.text('Review your reminder'), findsOneWidget);
    expect(find.textContaining('Every day at 8:00'), findsOneWidget);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('No reminders set.'), findsNothing);
    // The reminder is handed to the phone after a short debounce.
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(notifications.permissionRequests, greaterThan(0));
    expect(notifications.pending, isNotEmpty);
    expect(notifications.pending.first.title, 'Medication reminder');
    expect(notifications.pending.first.body, isNot(contains('Metformin')));

    container.read(routerProvider).go('/today');
    await tester.pumpAndSettle();
    // Only meaningful if 8:00 falls on today, which a daily schedule
    // starting today always does.
    expect(find.text('Metformin 500 mg'), findsOneWidget);
    expect(find.text('Not recorded'), findsOneWidget);
    expect(find.text('0 of 1 recorded'), findsOneWidget);
    await tester.tap(find.text('Taken'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 1 recorded'), findsOneWidget);
    expect(find.textContaining('Taken, recorded'), findsOneWidget);
  });
}
