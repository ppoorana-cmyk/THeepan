import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:firebase_storage_mocks/firebase_storage_mocks.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'providers.dart';
import 'services/auth_service.dart';
import 'services/document_repository.dart';
import 'services/measurement_repository.dart';
import 'services/medication_repository.dart';
import 'services/profile_repository.dart';
import 'services/vision_repository.dart';

/// Build with `--dart-define=DEMO=true` to run without a Firebase project.
/// Everything is kept in memory and lost on reload. Any email and password
/// signs in.
const kDemoMode = bool.fromEnvironment('DEMO');

List<Override> demoOverrides() {
  final auth = MockFirebaseAuth();
  final db = FakeFirebaseFirestore();
  final storage = MockFirebaseStorage();
  return [
    authServiceProvider.overrideWithValue(AuthService(auth)),
    profileRepositoryProvider.overrideWithValue(ProfileRepository(db)),
    visionRepositoryProvider.overrideWithValue(VisionRepository(db)),
    medicationRepositoryProvider.overrideWithValue(
      MedicationRepository(db, storage),
    ),
    measurementRepositoryProvider.overrideWithValue(MeasurementRepository(db)),
    appointmentRepositoryProvider.overrideWithValue(AppointmentRepository(db)),
    documentRepositoryProvider.overrideWithValue(
      DocumentRepository(db, storage),
    ),
  ];
}
