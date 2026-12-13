import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:uuid/uuid.dart';

import '../models/health_document.dart';

/// A file chosen by the user, ready to upload.
class PickedFile {
  const PickedFile({
    required this.name,
    required this.bytes,
    required this.contentType,
  });
  final String name;
  final Uint8List bytes;
  final String contentType;
}

/// Stores records at users/{uid}/documents/{id} and files at
/// users/{uid}/documents/{id}/{uuid}-{fileName}.
///
/// The file is uploaded before the record is written, so a failed upload
/// never appears as a complete record (SRS 8).
class DocumentRepository {
  DocumentRepository(this._db, this._storage);
  final FirebaseFirestore _db;
  final FirebaseStorage _storage;
  static const _uuid = Uuid();

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('users').doc(uid).collection('documents');

  Stream<List<HealthDocument>> watchAll(String uid) => _col(uid)
      .orderBy('recordDate', descending: true)
      .snapshots()
      .map(
        (s) => [for (final d in s.docs) HealthDocument.fromMap(d.id, d.data())],
      );

  Stream<HealthDocument?> watch(String uid, String id) => _col(uid)
      .doc(id)
      .snapshots()
      .map((s) => s.exists ? HealthDocument.fromMap(s.id, s.data()!) : null);

  String newId(String uid) => _col(uid).doc().id;

  Future<Attachment> _upload(String uid, String docId, PickedFile file) async {
    final safeName = file.name.replaceAll(RegExp(r'[^\w.\- ]'), '_');
    final path = 'users/$uid/documents/$docId/${_uuid.v4()}-$safeName';
    await _storage
        .ref(path)
        .putData(file.bytes, SettableMetadata(contentType: file.contentType));
    return Attachment(
      storagePath: path,
      fileName: file.name,
      contentType: file.contentType,
      sizeBytes: file.bytes.length,
    );
  }

  Future<void> create(String uid, HealthDocument doc, PickedFile? file) async {
    final attachment = file == null ? null : await _upload(uid, doc.id, file);
    final now = DateTime.now().toUtc();
    final record = HealthDocument(
      id: doc.id,
      category: doc.category,
      title: doc.title,
      recordDate: doc.recordDate,
      provider: doc.provider,
      notes: doc.notes,
      tags: doc.tags,
      attachment: attachment,
      createdAt: now,
      updatedAt: now,
    );
    try {
      await _col(uid).doc(doc.id).set(record.toMap());
    } catch (_) {
      // Don't leave an orphaned file if the record could not be saved.
      if (attachment != null) await _deleteFile(attachment.storagePath);
      rethrow;
    }
    await _audit(uid, 'document.created', doc.id);
  }

  /// Saves edits. If [replacement] is given, the new file is uploaded first;
  /// the previous file is removed only after the record points to the new one.
  Future<void> update(
    String uid,
    HealthDocument doc,
    PickedFile? replacement,
  ) async {
    final old = doc.attachment;
    final attachment = replacement == null
        ? old
        : await _upload(uid, doc.id, replacement);
    final updated = HealthDocument(
      id: doc.id,
      category: doc.category,
      title: doc.title,
      recordDate: doc.recordDate,
      provider: doc.provider,
      notes: doc.notes,
      tags: doc.tags,
      attachment: attachment,
      createdAt: doc.createdAt,
      updatedAt: DateTime.now().toUtc(),
    );
    try {
      await _col(uid).doc(doc.id).set(updated.toMap());
    } catch (_) {
      if (replacement != null && attachment != null) {
        await _deleteFile(attachment.storagePath);
      }
      rethrow;
    }
    if (replacement != null && old != null) {
      await _deleteFile(old.storagePath);
      await _audit(uid, 'document.attachment_replaced', doc.id);
    }
    await _audit(uid, 'document.updated', doc.id);
  }

  Future<void> delete(String uid, HealthDocument doc) async {
    await _col(uid).doc(doc.id).delete();
    if (doc.attachment != null) await _deleteFile(doc.attachment!.storagePath);
    await _audit(uid, 'document.deleted', doc.id);
  }

  Future<Uint8List?> downloadBytes(Attachment a) =>
      _storage.ref(a.storagePath).getData(UploadPolicy.maxBytes);

  /// Opening a file is recorded in the activity log (SRS 6).
  Future<void> recordFileOpened(String uid, String docId) =>
      _audit(uid, 'document.file_opened', docId);

  Future<String> downloadUrl(Attachment a) =>
      _storage.ref(a.storagePath).getDownloadURL();

  Future<void> _deleteFile(String path) async {
    try {
      await _storage.ref(path).delete();
    } on FirebaseException catch (e) {
      if (e.code != 'object-not-found') rethrow;
    }
  }

  /// Audit events name the record id only, never its content (SRS 6).
  Future<void> _audit(String uid, String action, String docId) {
    return _db.collection('users').doc(uid).collection('audit').add({
      'action': action,
      'documentId': docId,
      'at': FieldValue.serverTimestamp(),
    });
  }
}
