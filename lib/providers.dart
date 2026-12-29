import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart'
    show Uint8List, TargetPlatform, defaultTargetPlatform, kIsWeb;

import 'models/appointment.dart';
import 'models/health_document.dart';
import 'models/measurement.dart';
import 'models/medication.dart';
import 'models/user_profile.dart';
import 'models/vision_prescription.dart';
import 'services/account_deletion_service.dart';
import 'services/activity_repository.dart';
import 'services/auth_service.dart';
import 'services/document_repository.dart';
import 'services/export_service.dart';
import 'services/file_saver.dart';
import 'services/measurement_repository.dart';
import 'services/medication_repository.dart';
import 'services/local_notification_service.dart';
import 'services/notification_service.dart';
import 'services/profile_repository.dart';
import 'services/vision_repository.dart';
import 'services/document_text_reader.dart';

/// Bump when the data-use notice changes so users re-accept it.
/// Version 2 adds the adults-only, own-records confirmation (SRS 2).
const currentConsentVersion = 2;

final authServiceProvider = Provider<AuthService>(
  (ref) => AuthService(FirebaseAuth.instance),
);

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(FirebaseFirestore.instance),
);

final authStateProvider = StreamProvider<User?>(
  (ref) => ref.watch(authServiceProvider).authStateChanges(),
);

final profileProvider = StreamProvider<UserProfile?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(null);
  return ref.watch(profileRepositoryProvider).watch(user.uid);
});

final documentRepositoryProvider = Provider<DocumentRepository>(
  (ref) =>
      DocumentRepository(FirebaseFirestore.instance, FirebaseStorage.instance),
);

final documentsProvider = StreamProvider<List<HealthDocument>>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(const []);
  return ref.watch(documentRepositoryProvider).watchAll(user.uid);
});

final documentProvider = StreamProvider.family<HealthDocument?, String>((
  ref,
  id,
) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(null);
  return ref.watch(documentRepositoryProvider).watch(user.uid, id);
});

final visionRepositoryProvider = Provider<VisionRepository>(
  (ref) => VisionRepository(FirebaseFirestore.instance),
);

final visionProvider = StreamProvider<List<VisionPrescription>>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(const []);
  return ref.watch(visionRepositoryProvider).watchAll(user.uid);
});

final medicationRepositoryProvider = Provider<MedicationRepository>(
  (ref) => MedicationRepository(
    FirebaseFirestore.instance,
    FirebaseStorage.instance,
  ),
);

/// Phone notifications on Android and iOS; in-app only elsewhere.
final notificationServiceProvider = Provider<NotificationService>((ref) {
  if (kIsWeb) return const InAppOnlyNotificationService();
  return switch (defaultTargetPlatform) {
    TargetPlatform.android || TargetPlatform.iOS => LocalNotificationService(),
    _ => const InAppOnlyNotificationService(),
  };
});

final notificationAvailabilityProvider =
    FutureProvider<NotificationAvailability>(
      (ref) => ref.watch(notificationServiceProvider).availability(),
    );

String? _uid(Ref ref) => ref.watch(authStateProvider).value?.uid;

final medicationsProvider = StreamProvider<List<Medication>>((ref) {
  final uid = _uid(ref);
  if (uid == null) return Stream.value(const []);
  return ref.watch(medicationRepositoryProvider).watchMedications(uid);
});

final purchasesProvider = StreamProvider<List<Purchase>>((ref) {
  final uid = _uid(ref);
  if (uid == null) return Stream.value(const []);
  return ref.watch(medicationRepositoryProvider).watchPurchases(uid);
});

final remindersProvider = StreamProvider<List<ReminderSchedule>>((ref) {
  final uid = _uid(ref);
  if (uid == null) return Stream.value(const []);
  return ref.watch(medicationRepositoryProvider).watchReminders(uid);
});

/// Dose logs for a calendar day (local date, passed as y/m/d).
final doseLogsProvider = StreamProvider.family<Map<String, DoseLog>, DateTime>((
  ref,
  day,
) {
  final uid = _uid(ref);
  if (uid == null) return Stream.value(const {});
  return ref.watch(medicationRepositoryProvider).watchLogsOn(uid, day);
});

final measurementRepositoryProvider = Provider<MeasurementRepository>(
  (ref) => MeasurementRepository(FirebaseFirestore.instance),
);

final measurementsProvider = StreamProvider<List<Measurement>>((ref) {
  final uid = _uid(ref);
  if (uid == null) return Stream.value(const []);
  return ref.watch(measurementRepositoryProvider).watchAll(uid);
});

final appointmentRepositoryProvider = Provider<AppointmentRepository>(
  (ref) => AppointmentRepository(FirebaseFirestore.instance),
);

final appointmentsProvider = StreamProvider<List<Appointment>>((ref) {
  final uid = _uid(ref);
  if (uid == null) return Stream.value(const []);
  return ref.watch(appointmentRepositoryProvider).watchAll(uid);
});

final exportServiceProvider = Provider<ExportService>(
  (ref) => ExportService(FirebaseFirestore.instance, FirebaseStorage.instance),
);

final accountDeletionProvider = Provider<AccountDeletionService>(
  (ref) => CloudAccountDeletion(
    FirebaseFunctions.instanceFor(region: 'northamerica-northeast1'),
    FirebaseAuth.instance,
  ),
);

/// Saves an export file. Replaced in tests.
typedef SaveFile = Future<bool> Function(
  String fileName,
  Uint8List bytes,
  String mimeType,
);
final saveFileProvider = Provider<SaveFile>((ref) => saveBytes);

/// Reads prescription files on the device (PDF text, and photos on phones).
final documentTextReaderProvider = Provider<DocumentTextReader>(
  (ref) => const DeviceTextReader(),
);

final activityRepositoryProvider = Provider<ActivityRepository>(
  (ref) => ActivityRepository(FirebaseFirestore.instance),
);

/// The user's activity log, newest first (SRS 6: audit records).
final activityProvider = StreamProvider<List<ActivityEvent>>((ref) {
  final uid = _uid(ref);
  if (uid == null) return Stream.value(const []);
  return ref.watch(activityRepositoryProvider).watch(uid);
});
