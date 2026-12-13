import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/vision_prescription.dart';

/// Stores prescriptions at users/{uid}/vision/{id}.
class VisionRepository {
  VisionRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('users').doc(uid).collection('vision');

  Stream<List<VisionPrescription>> watchAll(String uid) => _col(uid)
      .orderBy('date', descending: true)
      .snapshots()
      .map(
        (s) => [
          for (final d in s.docs) VisionPrescription.fromMap(d.id, d.data()),
        ],
      );

  String newId(String uid) => _col(uid).doc().id;

  Future<void> save(
    String uid,
    VisionPrescription rx, {
    required bool isNew,
  }) async {
    await _col(uid).doc(rx.id).set(rx.toMap());
    await _audit(uid, isNew ? 'vision.created' : 'vision.updated', rx.id);
  }

  Future<void> delete(String uid, String id) async {
    await _col(uid).doc(id).delete();
    await _audit(uid, 'vision.deleted', id);
  }

  Future<void> _audit(String uid, String action, String id) =>
      _db.collection('users').doc(uid).collection('audit').add({
        'action': action,
        'prescriptionId': id,
        'at': FieldValue.serverTimestamp(),
      });
}
