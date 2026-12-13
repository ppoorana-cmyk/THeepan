import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_profile.dart';

/// Stores profiles at users/{uid}. Health records will live in
/// subcollections under the same document so security rules can scope
/// everything to the owner.
class ProfileRepository {
  ProfileRepository(this._db);
  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _db.collection('users').doc(uid);

  Stream<UserProfile?> watch(String uid) =>
      _doc(uid)
          .snapshots()
          .map((s) => s.exists ? UserProfile.fromMap(uid, s.data()!) : null);

  Future<void> save(UserProfile profile) async {
    await _doc(profile.uid).set(profile.toMap(), SetOptions(merge: true));
    await _audit(profile.uid, 'profile.updated');
  }

  Future<void> saveWellnessPrefs(String uid, WellnessPrefs prefs) async {
    await _doc(uid).set({'wellness': prefs.toMap()}, SetOptions(merge: true));
    await _audit(uid, 'profile.updated');
  }

  Future<void> acceptConsent(String uid, int version) async {
    await _doc(uid).set({
      'consentVersion': version,
      'consentAcceptedAt': DateTime.now().toUtc().millisecondsSinceEpoch,
    }, SetOptions(merge: true));
    await _audit(uid, 'consent.accepted', {'version': version});
  }

  /// Audit events record the action only, never record content (SRS 6).
  Future<void> _audit(
    String uid,
    String action, [
    Map<String, Object?> details = const {},
  ]) {
    return _doc(uid).collection('audit').add({
      'action': action,
      'at': FieldValue.serverTimestamp(),
      ...details,
    });
  }
}
