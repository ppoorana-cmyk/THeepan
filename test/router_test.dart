import 'package:flutter_test/flutter_test.dart';
import 'package:personal_health_records/providers.dart';
import 'package:personal_health_records/models/user_profile.dart';
import 'package:personal_health_records/router.dart';

void main() {
  const consented = UserProfile(
    uid: 'u',
    displayName: 'A',
    consentVersion: currentConsentVersion,
  );
  const notConsented = UserProfile(uid: 'u', displayName: 'A');

  String? go(
    String loc, {
    bool signedIn = true,
    UserProfile? profile,
    bool loading = false,
    bool error = false,
  }) => authRedirect(
    location: loc,
    signedIn: signedIn,
    profileLoading: loading,
    profile: profile,
    profileError: error,
  );

  test('signed-out users are sent to sign in', () {
    expect(go('/', signedIn: false), '/sign-in');
    expect(go('/profile', signedIn: false), '/sign-in');
    expect(go('/sign-up', signedIn: false), isNull);
    expect(go('/forgot-password', signedIn: false), isNull);
  });

  test('signed-in users without consent see the consent screen', () {
    expect(go('/'), '/consent');
    expect(go('/', profile: notConsented), '/consent');
    expect(go('/consent', profile: notConsented), isNull);
  });

  test('consented users reach the app', () {
    expect(go('/', profile: consented), isNull);
    expect(go('/sign-in', profile: consented), '/');
    expect(go('/consent', profile: consented), '/');
  });

  test('no redirect while the profile is loading', () {
    expect(go('/', loading: true), isNull);
  });

  test(
    'a failed profile load shows the problem screen, even while retrying',
    () {
      expect(go('/sign-in', error: true, loading: true), '/account-problem');
      expect(go('/account-problem', error: true), isNull);
      // Recovered: leave the problem screen.
      expect(go('/account-problem', profile: consented), '/');
      expect(go('/account-problem', profile: notConsented), '/consent');
      // A stale error with data already loaded doesn't interrupt the user.
      expect(go('/', profile: consented, error: true), isNull);
    },
  );
}
