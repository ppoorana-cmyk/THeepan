import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_health_records/models/user_profile.dart';
import 'package:personal_health_records/providers.dart';

import 'helpers.dart';

void main() {
  testWidgets('sign up, consent gate, profile, sign out, password reset', (
    tester,
  ) async {
    final c = await pumpApp(tester, signedIn: false);
    expect(find.text('Sign in'), findsWidgets);

    // Validation on empty sign-in.
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Sign in'));
    expect(find.text('Enter your email'), findsOneWidget);

    // Password reset never reveals whether an account exists.
    await tapVisible(tester, find.text('Forgot password?'));
    await tester.enterText(find.byType(TextFormField), 'alex@example.com');
    await tapVisible(tester, find.text('Send reset link'));
    expect(find.textContaining('If an account exists'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Sign up.
    await tapVisible(tester, find.text('Create an account'));
    final f = find.byType(TextFormField);
    await tester.enterText(f.at(0), 'alex@example.com');
    await tester.enterText(f.at(1), 'short');
    await tester.enterText(f.at(2), 'different');
    await tapVisible(
      tester,
      find.widgetWithText(FilledButton, 'Create account'),
    );
    expect(find.text('Use at least 8 characters'), findsOneWidget);
    expect(find.text('Passwords do not match'), findsOneWidget);
    await tester.enterText(f.at(1), 'password123');
    await tester.enterText(f.at(2), 'password123');
    await tapVisible(
      tester,
      find.widgetWithText(FilledButton, 'Create account'),
    );

    // Consent gate blocks the app until accepted.
    expect(find.text('How your information is used'), findsOneWidget);
    await go(tester, c, '/records');
    expect(find.text('How your information is used'), findsOneWidget);
    final cont = find.widgetWithText(FilledButton, 'Continue');
    await tester.ensureVisible(cont);
    expect(tester.widget<FilledButton>(cont).onPressed, isNull);
    await tapVisible(tester, find.byType(Checkbox).last);
    // Both boxes are needed, including the adults-only confirmation.
    expect(tester.widget<FilledButton>(cont).onPressed, isNull);
    await tapVisible(tester, find.byType(Checkbox).first);
    await tapVisible(tester, cont);
    expect(find.text('Hi there'), findsOneWidget);
    expect(find.textContaining('not an emergency service'), findsOneWidget);

    // Profile.
    await tapVisible(tester, find.byTooltip('Profile and settings'));
    await tester.enterText(find.byType(TextFormField).at(0), 'Alex');
    await tester.enterText(find.byType(TextFormField).at(1), 'Sam Sample');
    await tester.enterText(find.byType(TextFormField).at(2), '+1 555 0100');
    await tapVisible(tester, find.text('Metric (kg, cm, mmol/L)'));
    await tester.tap(find.text('Imperial (lb, in, mg/dL)').last);
    await tester.pumpAndSettle();
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(find.text('Profile saved'), findsOneWidget);
    final p = c.read(profileProvider).value!;
    expect(p.displayName, 'Alex');
    expect(p.unitSystem, UnitSystem.imperial);
    expect(p.emergencyContactPhone, '+1 555 0100');
    expect(p.hasAcceptedConsent(1), isTrue);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Hi Alex'), findsOneWidget);

    // Sign out returns to sign-in and protects pages.
    await tapVisible(tester, find.byTooltip('Profile and settings'));
    await tapVisible(tester, find.widgetWithText(OutlinedButton, 'Sign out'));
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
    await go(tester, c, '/medications');
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
  });
}
