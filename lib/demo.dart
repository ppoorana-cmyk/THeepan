import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:firebase_storage_mocks/firebase_storage_mocks.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'providers.dart';
import 'services/account_deletion_service.dart';
import 'services/activity_repository.dart';
import 'services/auth_service.dart';
import 'services/document_repository.dart';
import 'services/export_service.dart';
import 'services/measurement_repository.dart';
import 'services/medication_repository.dart';
import 'services/profile_repository.dart';
import 'services/vision_repository.dart';

/// Build with `--dart-define=DEMO=true` to run without a Firebase project.
/// Everything is kept in memory and lost on reload. Any email and password
/// signs in.
const kDemoMode = bool.fromEnvironment('DEMO');

List<Override> demoOverrides() {
  // A demo user with an email, so re-entering a password works.
  final auth = MockFirebaseAuth(
    mockUser: MockUser(uid: 'demo-user', email: 'demo@example.com'),
  );
  final db = FakeFirebaseFirestore();
  final storage = MockFirebaseStorage();
  return [
    authServiceProvider.overrideWithValue(AuthService(auth)),
    profileRepositoryProvider.overrideWithValue(ProfileRepository(db)),
    visionRepositoryProvider.overrideWithValue(VisionRepository(db)),
    medicationRepositoryProvider.overrideWithValue(
      MedicationRepository(db, storage),
    ),
    exportServiceProvider.overrideWithValue(ExportService(db, storage)),
    activityRepositoryProvider.overrideWithValue(ActivityRepository(db)),
    accountDeletionProvider.overrideWithValue(
      LocalAccountDeletion(db, storage, auth),
    ),
    measurementRepositoryProvider.overrideWithValue(MeasurementRepository(db)),
    appointmentRepositoryProvider.overrideWithValue(AppointmentRepository(db)),
    documentRepositoryProvider.overrideWithValue(
      DocumentRepository(db, storage),
    ),
  ];
}
