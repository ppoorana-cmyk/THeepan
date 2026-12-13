import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_health_records/demo.dart';
import 'package:personal_health_records/providers.dart';
import 'package:personal_health_records/widgets/session_timeout.dart';

import 'fake_notifications.dart';

import 'package:personal_health_records/main.dart';

void main() {
  testWidgets('sign in, accept consent, reach home, open records', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...demoOverrides(),
          sessionTimeoutProvider.overrideWithValue(null),
          notificationServiceProvider.overrideWithValue(
            FakeNotificationService(),
          ),
        ],
        child: const HealthRecordsApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsWidgets);

    await tester.enterText(find.byType(TextFormField).at(0), 'a@b.co');
    await tester.enterText(find.byType(TextFormField).at(1), 'password1');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('How your information is used'), findsOneWidget);
    for (final box in [
      find.byType(Checkbox).first,
      find.byType(Checkbox).last,
    ]) {
      await tester.ensureVisible(box);
      await tester.tap(box);
      await tester.pump();
    }
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Continue'));
    await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
    await tester.pumpAndSettle();

    expect(find.text('My Health Records'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('not an emergency service'),
      200,
    );
    expect(find.textContaining('not an emergency service'), findsOneWidget);
    await tester.ensureVisible(find.text('My records'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('My records'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No records yet'), findsOneWidget);
  });
}
