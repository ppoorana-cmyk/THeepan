import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:uuid/uuid.dart';

import '../models/health_document.dart';
import '../models/medication.dart';
import 'document_repository.dart';

/// Firestore layout under users/{uid}:
///   medications/{id}
///   purchases/{id}        (medicationId field)
///   reminders/{id}        (medicationId field)
///   doseLogs/{doseId}     (one per scheduled dose the user recorded)
class MedicationRepository {
  MedicationRepository(this._db, this._storage);
  final FirebaseFirestore _db;
  final FirebaseStorage _storage;
  static const _uuid = Uuid();

  DocumentReference<Map<String, dynamic>> _user(String uid) =>
      _db.collection('users').doc(uid);
  CollectionReference<Map<String, dynamic>> _meds(String uid) =>
      _user(uid).collection('medications');
  CollectionReference<Map<String, dynamic>> _purchases(String uid) =>
      _user(uid).collection('purchases');
  CollectionReference<Map<String, dynamic>> _reminders(String uid) =>
      _user(uid).collection('reminders');
  CollectionReference<Map<String, dynamic>> _logs(String uid) =>
      _user(uid).collection('doseLogs');

  String newId(String uid) => _meds(uid).doc().id;

  Stream<List<Medication>> watchMedications(String uid) => _meds(uid)
      .snapshots()
      .map(
        (s) => [
          for (final d in s.docs) Medication.fromMap(d.id, d.data()),
        ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
      );

  Stream<List<Purchase>> watchPurchases(String uid) =>
      _purchases(uid).snapshots().map(
        (s) =>
            [for (final d in s.docs) Purchase.fromMap(d.id, d.data())]
              ..sort((a, b) => b.date.compareTo(a.date)),
      );

  Stream<List<ReminderSchedule>> watchReminders(String uid) => _reminders(uid)
      .snapshots()
      .map(
        (s) => [
          for (final d in s.docs) ReminderSchedule.fromMap(d.id, d.data()),
        ],
      );

  /// Dose logs for one calendar day, keyed by dose id.
  Stream<Map<String, DoseLog>> watchLogsOn(String uid, DateTime day) {
    final d = DateTime.utc(day.year, day.month, day.day);
    return _logs(uid)
        .where('day', isEqualTo: d.millisecondsSinceEpoch)
        .snapshots()
        .map(
          (s) => {
            for (final doc in s.docs) doc.id: DoseLog.fromMap(doc.data()),
          },
        );
  }

  Future<void> saveMedication(
    String uid,
    Medication m, {
    required bool isNew,
  }) async {
    await _meds(uid).doc(m.id).set(m.toMap());
    await _audit(uid, isNew ? 'medication.created' : 'medication.updated', {
      'medicationId': m.id,
    });
  }

  /// Deletes a medication with its reminders, purchases and receipt files.
  /// Dose logs are kept only as long as the medication exists.
  Future<void> deleteMedication(String uid, String id) async {
    final batch = _db.batch();
    final purchases = await _purchases(uid)
        .where('medicationId', isEqualTo: id)
        .get();
    for (final p in purchases.docs) {
      final receipt = Purchase.fromMap(p.id, p.data()).receipt;
      if (receipt != null) await _deleteFile(receipt.storagePath);
      batch.delete(p.reference);
    }
    for (final col in [_reminders(uid), _logs(uid)]) {
      final q = await col.where('medicationId', isEqualTo: id).get();
      for (final d in q.docs) {
        batch.delete(d.reference);
      }
    }
    batch.delete(_meds(uid).doc(id));
    await batch.commit();
    await _audit(uid, 'medication.deleted', {'medicationId': id});
  }

  Future<void> addPurchase(String uid, Purchase p, PickedFile? receipt) async {
    final ref = _purchases(uid).doc();
    Attachment? att;
    if (receipt != null) {
      final path =
          'users/$uid/purchases/${ref.id}/${_uuid.v4()}-'
          '${receipt.name.replaceAll(RegExp(r'[^\w.\- ]'), '_')}';
      await _storage
          .ref(path)
          .putData(
            receipt.bytes,
            SettableMetadata(contentType: receipt.contentType),
          );
      att = Attachment(
        storagePath: path,
        fileName: receipt.name,
        contentType: receipt.contentType,
        sizeBytes: receipt.bytes.length,
      );
    }
    final saved = Purchase(
      id: ref.id,
      medicationId: p.medicationId,
      date: p.date,
      pharmacy: p.pharmacy,
      quantity: p.quantity,
      receipt: att,
      createdAt: DateTime.now().toUtc(),
    );
    try {
      await ref.set(saved.toMap());
    } catch (_) {
      if (att != null) await _deleteFile(att.storagePath);
      rethrow;
    }
    await _audit(uid, 'purchase.created', {
      'purchaseId': ref.id,
      'medicationId': p.medicationId,
    });
  }

  Future<void> deletePurchase(String uid, Purchase p) async {
    await _purchases(uid).doc(p.id).delete();
    if (p.receipt != null) await _deleteFile(p.receipt!.storagePath);
    await _audit(uid, 'purchase.deleted', {'purchaseId': p.id});
  }

  Future<String> receiptUrl(Attachment a) =>
      _storage.ref(a.storagePath).getDownloadURL();

  Future<Uint8List?> receiptBytes(Attachment a) =>
      _storage.ref(a.storagePath).getData(UploadPolicy.maxBytes);

  String newReminderId(String uid) => _reminders(uid).doc().id;

  Future<void> saveReminder(
    String uid,
    ReminderSchedule r, {
    required bool isNew,
  }) async {
    await _reminders(uid).doc(r.id).set(r.toMap());
    await _audit(uid, isNew ? 'reminder.created' : 'reminder.updated', {
      'reminderId': r.id,
    });
  }

  Future<void> deleteReminder(String uid, String id) async {
    await _reminders(uid).doc(id).delete();
    await _audit(uid, 'reminder.deleted', {'reminderId': id});
  }

  /// Records taken/skipped, or clears the record (back to "not recorded")
  /// when [status] is null.
  Future<void> recordDose(String uid, ScheduledDose dose, DoseStatus? status) {
    final ref = _logs(uid).doc(dose.id);
    if (status == null) return ref.delete();
    return ref.set(
      DoseLog(
        scheduleId: dose.schedule.id,
        medicationId: dose.medication.id,
        day: dose.day,
        time: dose.time,
        status: status,
        recordedAt: DateTime.now().toUtc(),
      ).toMap(),
    );
  }

  Future<void> _deleteFile(String path) async {
    try {
      await _storage.ref(path).delete();
    } on FirebaseException catch (e) {
      if (e.code != 'object-not-found') rethrow;
    }
  }

  Future<void> _audit(String uid, String action, Map<String, Object?> ids) =>
      _user(uid)
          .collection('audit')
          .add({'action': action, ...ids, 'at': FieldValue.serverTimestamp()});
}
