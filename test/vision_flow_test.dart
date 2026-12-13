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
  testWidgets('add a prescription and see it in vision history', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(
      overrides: [
        ...demoOverrides(),
        sessionTimeoutProvider.overrideWithValue(null),
        notificationServiceProvider.overrideWithValue(
          FakeNotificationService(),
        ),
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
    container.read(routerProvider).go('/vision');
    await tester.pumpAndSettle();
    expect(find.textContaining('No prescriptions yet'), findsOneWidget);

    await tester.tap(find.text('Add prescription'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    // provider, then R/L sphere, R/L cylinder, R/L axis ...
    await tester.enterText(fields.at(1), '-1.25');
    await tester.enterText(fields.at(2), '-1.00');
    await tester.enterText(fields.at(3), '-0.50');
    await tester.enterText(fields.at(5), '90');
    final save = find.widgetWithText(FilledButton, 'Save prescription');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(find.text('Glasses prescription'), findsOneWidget);
    expect(find.text('-1.25'), findsOneWidget);
    expect(find.text('90°'), findsOneWidget);
    expect(find.text('Entered by you'), findsOneWidget);
  });
}
