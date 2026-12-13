import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/appointment.dart';
import '../models/measurement.dart';

/// Stores users/{uid}/measurements/{id} and users/{uid}/appointments/{id}.
class MeasurementRepository {
  MeasurementRepository(this._db);
  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _user(String uid) =>
      _db.collection('users').doc(uid);
  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _user(uid).collection('measurements');

  String newId(String uid) => _col(uid).doc().id;

  Stream<List<Measurement>> watchAll(String uid) => _col(uid).snapshots().map(
    (s) =>
        [for (final d in s.docs) Measurement.fromMap(d.id, d.data())]
          ..sort((a, b) => b.takenAt.compareTo(a.takenAt)),
  );

  Future<void> save(String uid, Measurement m, {required bool isNew}) async {
    await _col(uid).doc(m.id).set(m.toMap());
    await _audit(
      _user(uid),
      isNew ? 'measurement.created' : 'measurement.updated',
      {'measurementId': m.id},
    );
  }

  Future<void> delete(String uid, String id) async {
    await _col(uid).doc(id).delete();
    await _audit(_user(uid), 'measurement.deleted', {'measurementId': id});
  }
}

class AppointmentRepository {
  AppointmentRepository(this._db);
  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _user(String uid) =>
      _db.collection('users').doc(uid);
  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _user(uid).collection('appointments');

  String newId(String uid) => _col(uid).doc().id;

  Stream<List<Appointment>> watchAll(String uid) => _col(uid).snapshots().map(
    (s) =>
        [for (final d in s.docs) Appointment.fromMap(d.id, d.data())]
          ..sort((a, b) => a.startsAt.compareTo(b.startsAt)),
  );

  Future<void> save(String uid, Appointment a, {required bool isNew}) async {
    await _col(uid).doc(a.id).set(a.toMap());
    await _audit(
      _user(uid),
      isNew ? 'appointment.created' : 'appointment.updated',
      {'appointmentId': a.id},
    );
  }

  Future<void> delete(String uid, String id) async {
    await _col(uid).doc(id).delete();
    await _audit(_user(uid), 'appointment.deleted', {'appointmentId': id});
  }
}

/// The audit log stores ids only, never health values.
Future<void> _audit(
  DocumentReference<Map<String, dynamic>> user,
  String action,
  Map<String, String> ids,
) => user.collection('audit').add({
  'action': action,
  ...ids,
  'at': FieldValue.serverTimestamp(),
});
