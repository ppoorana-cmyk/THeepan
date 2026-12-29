import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'models/measurement.dart';
import 'models/user_profile.dart';
import 'providers.dart';
import 'screens/appointments/appointment_edit_screen.dart';
import 'screens/appointments/appointments_screen.dart';
import 'screens/auth/account_problem_screen.dart';
import 'screens/auth/forgot_password_screen.dart';
import 'screens/auth/sign_in_screen.dart';
import 'screens/auth/sign_up_screen.dart';
import 'screens/consent_screen.dart';
import 'screens/documents/document_detail_screen.dart';
import 'screens/documents/document_edit_screen.dart';
import 'screens/documents/documents_list_screen.dart';
import 'screens/documents/read_medications_screen.dart';
import 'screens/home_screen.dart';
import 'screens/medications/medication_detail_screen.dart';
import 'screens/medications/medication_edit_screen.dart';
import 'screens/medications/medications_list_screen.dart';
import 'screens/medications/purchase_edit_screen.dart';
import 'screens/medications/reminder_edit_screen.dart';
import 'screens/measurements/measurement_edit_screen.dart';
import 'screens/measurements/measurements_screen.dart';
import 'screens/medications/today_screen.dart';
import 'screens/privacy/activity_screen.dart';
import 'screens/privacy/delete_account_screen.dart';
import 'screens/privacy/export_screen.dart';
import 'screens/privacy/privacy_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/wellness/wellness_article_screen.dart';
import 'screens/wellness/wellness_prefs_screen.dart';
import 'screens/wellness/wellness_screen.dart';
import 'screens/vision/vision_compare_screen.dart';
import 'screens/vision/vision_detail_screen.dart';
import 'screens/vision/vision_edit_screen.dart';
import 'screens/vision/vision_history_screen.dart';

const _publicRoutes = {'/sign-in', '/sign-up', '/forgot-password'};

/// Decides where a user may go based on sign-in and consent state.
/// Pure function so it can be unit tested.
String? authRedirect({
  required String location,
  required bool signedIn,
  required bool profileLoading,
  required UserProfile? profile,
  bool profileError = false,
}) {
  final isPublic = _publicRoutes.contains(location);
  if (!signedIn) return isPublic ? null : '/sign-in';
  // A failed load (for example refused by the database) must not leave the
  // user stuck on the sign-in screen while it retries.
  if (profileError && profile == null) {
    return location == '/account-problem' ? null : '/account-problem';
  }
  if (profileLoading) return null;
  final consented = profile?.hasAcceptedConsent(currentConsentVersion) ?? false;
  if (!consented) return location == '/consent' ? null : '/consent';
  if (isPublic || location == '/consent' || location == '/account-problem') {
    return '/';
  }
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen<AsyncValue<User?>>(authStateProvider, (_, _) => refresh.value++);
  ref.listen<AsyncValue<UserProfile?>>(
    profileProvider,
    (_, _) => refresh.value++,
  );
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authStateProvider);
      if (auth.isLoading) return null;
      final profile = ref.read(profileProvider);
      return authRedirect(
        location: state.matchedLocation,
        signedIn: auth.value != null,
        profileLoading: profile.isLoading,
        profile: profile.value,
        profileError: profile.hasError,
      );
    },
    routes: [
      GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
      GoRoute(path: '/sign-in', builder: (_, _) => const SignInScreen()),
      GoRoute(path: '/sign-up', builder: (_, _) => const SignUpScreen()),
      GoRoute(
        path: '/forgot-password',
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      GoRoute(path: '/consent', builder: (_, _) => const ConsentScreen()),
      GoRoute(
        path: '/account-problem',
        builder: (_, _) => const AccountProblemScreen(),
      ),
      GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
      GoRoute(path: '/wellness', builder: (_, _) => const WellnessScreen()),
      GoRoute(
        path: '/wellness/preferences',
        builder: (_, _) => const WellnessPrefsScreen(),
      ),
      GoRoute(
        path: '/wellness/:id',
        builder: (_, s) => WellnessArticleScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(path: '/privacy', builder: (_, _) => const PrivacyScreen()),
      GoRoute(
        path: '/change-password',
        builder: (_, _) => const ChangePasswordScreen(),
      ),
      GoRoute(path: '/export', builder: (_, _) => const ExportScreen()),
      GoRoute(path: '/activity', builder: (_, _) => const ActivityScreen()),
      GoRoute(
        path: '/delete-account',
        builder: (_, _) => const DeleteAccountScreen(),
      ),
      GoRoute(path: '/records', builder: (_, _) => const DocumentsListScreen()),
      GoRoute(
        path: '/records/new',
        builder: (_, _) => const DocumentEditScreen(),
      ),
      GoRoute(
        path: '/records/:id',
        builder: (_, s) =>
            DocumentDetailScreen(documentId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/records/:id/read-medications',
        builder: (_, s) => ReadMedicationsScreen(
          documentId: s.pathParameters['id']!,
          afterSave: s.uri.queryParameters['after'] == 'save',
        ),
      ),
      GoRoute(
        path: '/records/:id/edit',
        builder: (_, s) =>
            DocumentEditScreen(documentId: s.pathParameters['id']!),
      ),
      GoRoute(path: '/vision', builder: (_, _) => const VisionHistoryScreen()),
      GoRoute(
        path: '/vision/new',
        builder: (_, s) =>
            VisionEditScreen(fromDocument: s.uri.queryParameters['document']),
      ),
      GoRoute(
        path: '/vision/compare',
        builder: (_, s) => VisionCompareScreen(
          a: s.uri.queryParameters['a'] ?? '',
          b: s.uri.queryParameters['b'] ?? '',
        ),
      ),
      GoRoute(
        path: '/vision/:id',
        builder: (_, s) => VisionDetailScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/vision/:id/edit',
        builder: (_, s) => VisionEditScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/measurements',
        builder: (_, s) => MeasurementsScreen(
          initialType: s.uri.queryParameters['type'] == null
              ? null
              : MeasurementType.fromName(s.uri.queryParameters['type']),
        ),
      ),
      GoRoute(
        path: '/measurements/new',
        builder: (_, s) => MeasurementEditScreen(
          type: MeasurementType.fromName(s.uri.queryParameters['type']),
        ),
      ),
      GoRoute(
        path: '/measurements/:id/edit',
        builder: (_, s) => MeasurementEditScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/appointments',
        builder: (_, _) => const AppointmentsScreen(),
      ),
      GoRoute(
        path: '/appointments/new',
        builder: (_, _) => const AppointmentEditScreen(),
      ),
      GoRoute(
        path: '/appointments/:id/edit',
        builder: (_, s) => AppointmentEditScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(path: '/today', builder: (_, _) => const TodayScreen()),
      GoRoute(
        path: '/medications',
        builder: (_, _) => const MedicationsListScreen(),
      ),
      GoRoute(
        path: '/medications/new',
        builder: (_, s) => MedicationEditScreen(
          fromDocument: s.uri.queryParameters['document'],
        ),
      ),
      GoRoute(
        path: '/medications/:id',
        builder: (_, s) => MedicationDetailScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/medications/:id/edit',
        builder: (_, s) => MedicationEditScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/medications/:id/reminders/new',
        builder: (_, s) =>
            ReminderEditScreen(medicationId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/medications/:id/reminders/:rid',
        builder: (_, s) => ReminderEditScreen(
          medicationId: s.pathParameters['id']!,
          reminderId: s.pathParameters['rid']!,
        ),
      ),
      GoRoute(
        path: '/medications/:id/purchases/new',
        builder: (_, s) =>
            PurchaseEditScreen(medicationId: s.pathParameters['id']!),
      ),
    ],
  );
});
