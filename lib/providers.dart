import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'models/appointment.dart';
import 'models/health_document.dart';
import 'models/measurement.dart';
import 'models/medication.dart';
import 'models/user_profile.dart';
import 'models/vision_prescription.dart';
import 'services/auth_service.dart';
import 'services/document_repository.dart';
import 'services/measurement_repository.dart';
import 'services/medication_repository.dart';
import 'services/notification_service.dart';
import 'services/profile_repository.dart';
import 'services/vision_repository.dart';

/// Bump when the data-use notice changes so users re-accept it.
const currentConsentVersion = 1;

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

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => const InAppOnlyNotificationService(),
);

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
