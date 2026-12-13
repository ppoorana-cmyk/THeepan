import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'models/health_document.dart';
import 'models/user_profile.dart';
import 'models/vision_prescription.dart';
import 'services/auth_service.dart';
import 'services/document_repository.dart';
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
