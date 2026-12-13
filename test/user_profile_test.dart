import 'package:flutter_test/flutter_test.dart';
import 'package:personal_health_records/models/user_profile.dart';

void main() {
  test('profile round-trips through a map', () {
    final p = UserProfile(
      uid: 'u1',
      displayName: 'Sam',
      dateOfBirth: DateTime.utc(1990, 4, 2),
      unitSystem: UnitSystem.imperial,
      timeZone: 'America/Chicago',
      emergencyContactName: 'Alex',
      emergencyContactPhone: '+1 555 0100',
      consentVersion: 1,
      consentAcceptedAt: DateTime.utc(2026, 12, 13),
    );
    final back = UserProfile.fromMap('u1', p.toMap());
    expect(back.displayName, 'Sam');
    expect(back.dateOfBirth, DateTime.utc(1990, 4, 2));
    expect(back.unitSystem, UnitSystem.imperial);
    expect(back.timeZone, 'America/Chicago');
    expect(back.emergencyContactPhone, '+1 555 0100');
    expect(back.consentVersion, 1);
  });

  test('missing fields fall back to defaults', () {
    final p = UserProfile.fromMap('u2', {});
    expect(p.displayName, '');
    expect(p.unitSystem, UnitSystem.metric);
    expect(p.hasAcceptedConsent(1), isFalse);
  });

  test('consent must match the current version', () {
    const p = UserProfile(uid: 'u', displayName: '', consentVersion: 1);
    expect(p.hasAcceptedConsent(1), isTrue);
    expect(p.hasAcceptedConsent(2), isFalse);
  });
}
