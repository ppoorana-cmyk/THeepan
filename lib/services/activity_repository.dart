import 'package:cloud_firestore/cloud_firestore.dart';

/// One entry of the user's activity log. Entries hold the action, the time
/// and record ids only, never health values.
class ActivityEvent {
  const ActivityEvent(this.action, this.at);
  final String action;

  /// Null briefly while the server time is being set.
  final DateTime? at;
}

/// Reads users/{uid}/audit, and records views of uploaded files (SRS 6:
/// audit records for access and sensitive changes).
class ActivityRepository {
  ActivityRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('users').doc(uid).collection('audit');

  Stream<List<ActivityEvent>> watch(String uid) => _col(uid).snapshots().map(
    (s) =>
        [
          for (final d in s.docs)
            ActivityEvent(d.data()['action'] as String? ?? '', switch (d
                .data()['at']) {
              final Timestamp t => t.toDate(),
              final DateTime t => t,
              _ => null,
            }),
        ]..sort(
          (a, b) => (b.at ?? DateTime(9999)).compareTo(a.at ?? DateTime(9999)),
        ),
  );

  Future<void> record(String uid, String action, Map<String, Object?> ids) =>
      _col(uid)
          .add({'action': action, ...ids, 'at': FieldValue.serverTimestamp()});

  /// A user's report about a wellness article, kept for the content
  /// correction process (SRS 5). Stored in users/{uid}/contentReports.
  Future<void> reportContent(
    String uid, {
    required String articleId,
    required String message,
  }) async {
    await _db.collection('users').doc(uid).collection('contentReports').add({
      'articleId': articleId,
      'message': message,
      'at': FieldValue.serverTimestamp(),
    });
    await record(uid, 'wellness.reported', {'articleId': articleId});
  }
}
