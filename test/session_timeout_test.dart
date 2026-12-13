import 'package:flutter_test/flutter_test.dart';
import 'package:personal_health_records/providers.dart';

import 'helpers.dart';

void main() {
  testWidgets('signs out after inactivity and says why', (tester) async {
    final c = await pumpApp(tester, timeout: const Duration(minutes: 15));
    expect(find.text('My Health Records'), findsOneWidget);

    // Activity resets the timer.
    await tester.pump(const Duration(minutes: 10));
    await tester.tap(find.text('My records'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(minutes: 10));
    expect(c.read(authServiceProvider).currentUser, isNotNull);

    // 15 quiet minutes signs out.
    await tester.pump(const Duration(minutes: 6));
    await tester.pumpAndSettle();
    expect(c.read(authServiceProvider).currentUser, isNull);
    expect(find.textContaining('signed out after 15 minutes'), findsOneWidget);
  });
}
