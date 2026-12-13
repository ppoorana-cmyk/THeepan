import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

/// Deletes the signed-in user's account and everything stored for it
/// (SRS 3.1, 3.8). The caller must re-authenticate first.
abstract class AccountDeletionService {
  Future<void> deleteAccount(String uid);
}

/// Production: a Cloud Function (functions/index.js) deletes the Firestore
/// data, the uploaded files and the sign-in account with admin rights. The
/// security rules don't let the app itself delete the audit log, so this
/// can't be done from the client.
class CloudAccountDeletion implements AccountDeletionService {
  CloudAccountDeletion(this._functions, this._auth);
  final FirebaseFunctions _functions;
  final FirebaseAuth _auth;

  @override
  Future<void> deleteAccount(String uid) async {
    await _functions.httpsCallable('deleteAccount').call<void>();
    await _auth.signOut();
  }
}

/// Collections stored under users/{uid}. Keep in step with functions/index.js
/// (which deletes recursively, so it doesn't need the list).
const userCollections = [
  'documents',
  'vision',
  'medications',
  'purchases',
  'reminders',
  'doseLogs',
  'measurements',
  'appointments',
  'contentReports',
  'audit',
];

/// Demo mode and tests: does the same work directly against the in-memory
/// services.
class LocalAccountDeletion implements AccountDeletionService {
  LocalAccountDeletion(this._db, this._storage, this._auth);
  final FirebaseFirestore _db;
  final FirebaseStorage _storage;
  final FirebaseAuth _auth;

  @override
  Future<void> deleteAccount(String uid) async {
    final user = _db.collection('users').doc(uid);
    for (final name in userCollections) {
      final docs = await user.collection(name).get();
      for (final d in docs.docs) {
        for (final key in ['attachment', 'receipt']) {
          final a = d.data()[key];
          if (a is Map && a['storagePath'] is String) {
            try {
              await _storage.ref(a['storagePath'] as String).delete();
            } catch (_) {}
          }
        }
        await d.reference.delete();
      }
    }
    await user.delete();
    await _auth.currentUser?.delete();
    await _auth.signOut();
  }
}
