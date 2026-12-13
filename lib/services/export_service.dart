import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:intl/intl.dart';

import '../models/appointment.dart';
import '../models/health_document.dart';
import '../models/measurement.dart';
import '../models/medication.dart';
import '../models/user_profile.dart';
import '../models/vision_prescription.dart';

/// What the user can choose to include in an export (SRS 3.8).
enum ExportSection {
  profile('Profile', 'Name, date of birth, preferences, emergency contact'),
  documents('Records', 'Titles, dates, providers, notes and tags'),
  vision('Eye prescriptions', 'All prescription values and dates'),
  medications(
    'Medications',
    'Medication list, purchases, reminder schedules and dose history',
  ),
  measurements('Measurements', 'All readings with dates and units'),
  appointments('Appointments', 'Dates, providers, locations and notes'),
  activity('Activity log', 'What was added, changed or exported, and when');

  const ExportSection(this.label, this.description);
  final String label;
  final String description;
}

/// Everything held for one user, loaded once.
class ExportData {
  ExportData({
    required this.profile,
    required this.documents,
    required this.vision,
    required this.medications,
    required this.purchases,
    required this.reminders,
    required this.doseLogs,
    required this.measurements,
    required this.appointments,
    required this.activity,
  });
  final UserProfile? profile;
  final List<HealthDocument> documents;
  final List<VisionPrescription> vision;
  final List<Medication> medications;
  final List<Purchase> purchases;
  final List<ReminderSchedule> reminders;
  final List<DoseLog> doseLogs;
  final List<Measurement> measurements;
  final List<Appointment> appointments;
  final List<Map<String, Object?>> activity;

  /// Item count per section, shown before export.
  int count(ExportSection s) => switch (s) {
    ExportSection.profile => profile == null ? 0 : 1,
    ExportSection.documents => documents.length,
    ExportSection.vision => vision.length,
    ExportSection.medications => medications.length,
    ExportSection.measurements => measurements.length,
    ExportSection.appointments => appointments.length,
    ExportSection.activity => activity.length,
  };

  int get fileCount =>
      documents.where((d) => d.attachment != null).length +
      purchases.where((p) => p.receipt != null).length;
}

class ExportOptions {
  const ExportOptions({required this.sections, this.includeFiles = true});
  final Set<ExportSection> sections;

  /// Attach uploaded files (records and receipts) to the export.
  final bool includeFiles;
}

class ExportResult {
  const ExportResult(this.fileName, this.bytes, this.missingFiles);
  final String fileName;
  final Uint8List bytes;

  /// Uploaded files that could not be read and were left out.
  final int missingFiles;
}

/// Builds a ZIP with a readable report (HTML), the data (JSON), measurements
/// (CSV) and, optionally, the uploaded files. All are formats that open
/// without this app (SRS 7, portability).
class ExportService {
  ExportService(this._db, this._storage);
  final FirebaseFirestore _db;
  final FirebaseStorage _storage;

  DocumentReference<Map<String, dynamic>> _user(String uid) =>
      _db.collection('users').doc(uid);

  Future<List<T>> _all<T>(
    String uid,
    String name,
    T Function(String id, Map<String, dynamic> m) parse,
  ) async {
    final s = await _user(uid).collection(name).get();
    return [for (final d in s.docs) parse(d.id, d.data())];
  }

  Future<ExportData> load(String uid) async {
    final p = await _user(uid).get();
    final audit = await _user(uid).collection('audit').get();
    return ExportData(
      profile: p.exists ? UserProfile.fromMap(uid, p.data()!) : null,
      documents: await _all(uid, 'documents', HealthDocument.fromMap),
      vision: await _all(uid, 'vision', VisionPrescription.fromMap),
      medications: await _all(uid, 'medications', Medication.fromMap),
      purchases: await _all(uid, 'purchases', Purchase.fromMap),
      reminders: await _all(uid, 'reminders', ReminderSchedule.fromMap),
      doseLogs: await _all(uid, 'doseLogs', (_, m) => DoseLog.fromMap(m)),
      measurements: await _all(uid, 'measurements', Measurement.fromMap),
      appointments: await _all(uid, 'appointments', Appointment.fromMap),
      activity: [
        for (final d in audit.docs) {'id': d.id, ..._plain(d.data())},
      ]..sort((a, b) => '${b['at']}'.compareTo('${a['at']}')),
    );
  }

  Future<ExportResult> build(
    String uid,
    ExportData data,
    ExportOptions o, {
    DateTime? now,
  }) async {
    final at = now ?? DateTime.now();
    final s = o.sections;
    final archive = Archive();
    void add(String name, List<int> bytes) =>
        archive.addFile(ArchiveFile(name, bytes.length, bytes));

    // Files first, so the report can link to the ones that were included.
    final filePaths = <String, String>{};
    var missing = 0;
    Future<void> attach(Attachment a, String folder, String id) async {
      try {
        final bytes = await _storage.ref(a.storagePath).getData(30 << 20);
        if (bytes == null) throw StateError('empty');
        final safe = a.fileName.replaceAll(RegExp(r'[^\w.\- ]'), '_');
        final path = '$folder/$id-$safe';
        add(path, bytes);
        filePaths[a.storagePath] = path;
      } catch (_) {
        missing++;
      }
    }

    if (o.includeFiles) {
      if (s.contains(ExportSection.documents)) {
        for (final d in data.documents) {
          if (d.attachment != null) await attach(d.attachment!, 'files', d.id);
        }
      }
      if (s.contains(ExportSection.medications)) {
        for (final p in data.purchases) {
          if (p.receipt != null) await attach(p.receipt!, 'receipts', p.id);
        }
      }
    }

    add('report.html', utf8.encode(_html(data, s, filePaths, at)));
    add(
      'data.json',
      utf8.encode(
        const JsonEncoder.withIndent('  ').convert(_json(data, s, at)),
      ),
    );
    if (s.contains(ExportSection.measurements)) {
      add('measurements.csv', utf8.encode(_csv(data.measurements)));
    }
    add('README.txt', utf8.encode(_readme(s, o.includeFiles, at)));

    final zip = ZipEncoder().encode(archive);
    await _user(uid).collection('audit').add({
      'action': 'export.created',
      'sections': [for (final x in s) x.name],
      'includeFiles': o.includeFiles,
      'at': FieldValue.serverTimestamp(),
    });
    final day = DateFormat('yyyy-MM-dd').format(at);
    return ExportResult(
      'health-records-$day.zip',
      Uint8List.fromList(zip),
      missing,
    );
  }

  // ---- JSON ----

  Map<String, Object?> _json(ExportData d, Set<ExportSection> s, DateTime at) {
    return {
      'exportedAt': at.toUtc().toIso8601String(),
      'format': 'personal-health-records-export/1',
      'note': 'Dates are ISO 8601 in UTC unless noted.',
      if (s.contains(ExportSection.profile) && d.profile != null)
        'profile': _plain(d.profile!.toMap()),
      if (s.contains(ExportSection.documents))
        'documents': [
          for (final x in d.documents) {'id': x.id, ..._plain(x.toMap())},
        ],
      if (s.contains(ExportSection.vision))
        'visionPrescriptions': [
          for (final x in d.vision) {'id': x.id, ..._plain(x.toMap())},
        ],
      if (s.contains(ExportSection.medications)) ...{
        'medications': [
          for (final x in d.medications) {'id': x.id, ..._plain(x.toMap())},
        ],
        'purchases': [
          for (final x in d.purchases) {'id': x.id, ..._plain(x.toMap())},
        ],
        'reminderSchedules': [
          for (final x in d.reminders) {'id': x.id, ..._plain(x.toMap())},
        ],
        'doseLogs': [
          for (final x in d.doseLogs) {'id': x.id, ..._plain(x.toMap())},
        ],
      },
      if (s.contains(ExportSection.measurements))
        'measurements': [
          for (final x in d.measurements) {'id': x.id, ..._plain(x.toMap())},
        ],
      if (s.contains(ExportSection.appointments))
        'appointments': [
          for (final x in d.appointments) {'id': x.id, ..._plain(x.toMap())},
        ],
      if (s.contains(ExportSection.activity)) 'activity': d.activity,
    };
  }

  // ---- CSV ----

  String _csv(List<Measurement> ms) {
    String q(String v) => '"${v.replaceAll('"', '""')}"';
    final rows = [
      'type,value,value2,unit,taken_at_utc,source,source_detail,note',
      for (final m in [...ms]..sort((a, b) => a.takenAt.compareTo(b.takenAt)))
        [
          m.type.label,
          m.unitInfo.format(m.value),
          m.value2 == null ? '' : m.unitInfo.format(m.value2!),
          m.unit,
          m.takenAt.toUtc().toIso8601String(),
          m.source.label,
          m.sourceDetail,
          m.note,
        ].map(q).join(','),
    ];
    return '${rows.join('\r\n')}\r\n';
  }

  String _readme(Set<ExportSection> s, bool files, DateTime at) =>
      '''
Personal health records export
Created ${DateFormat.yMMMMd().add_jm().format(at)}

report.html       Open in any web browser to read or print (print to PDF to keep a copy).
data.json         The same information in a structured form other apps can read.
${s.contains(ExportSection.measurements) ? 'measurements.csv  Measurements for spreadsheets.\n' : ''}${files ? 'files/, receipts/ Your uploaded documents and receipts.\n' : ''}
Included: ${s.map((x) => x.label).join(', ')}

This file contains personal health information. Store it somewhere safe,
and share it only with people you trust.
''';

  // ---- HTML ----

  String _html(
    ExportData d,
    Set<ExportSection> s,
    Map<String, String> files,
    DateTime at,
  ) {
    final day = DateFormat.yMMMd();
    final dt = DateFormat.yMMMd().add_jm();
    const esc = HtmlEscape(
      HtmlEscapeMode(
        name: 'text-and-attr',
        escapeLtGt: true,
        escapeQuot: true,
        escapeApos: true,
      ),
    );
    String e(Object? v) => esc.convert('${v ?? ''}');
    final b = StringBuffer();

    String table(List<String> head, List<List<String>> rows) {
      if (rows.isEmpty) return '<p class="none">Nothing recorded.</p>';
      return '<table><thead><tr>${head.map((h) => '<th scope="col">${e(h)}</th>').join()}'
          '</tr></thead><tbody>'
          '${rows.map((r) => '<tr>${r.map((c) => '<td>$c</td>').join()}</tr>').join()}'
          '</tbody></table>';
    }

    String fileLink(Attachment? a) {
      if (a == null) return '';
      final p = files[a.storagePath];
      return p == null
          ? e(a.fileName)
          : '<a href="${e(Uri.encodeFull(p))}">${e(a.fileName)}</a>';
    }

    b.write('''<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Personal health records</title>
<style>
body{font:16px/1.5 system-ui,-apple-system,Segoe UI,Roboto,sans-serif;color:#1b1b1f;max-width:960px;margin:0 auto;padding:24px}
h1{font-size:1.6rem;margin:0 0 4px}h2{font-size:1.25rem;margin:32px 0 8px;border-bottom:2px solid #ccc;padding-bottom:4px}
table{border-collapse:collapse;width:100%;margin:8px 0}th,td{border:1px solid #bbb;padding:6px 8px;text-align:left;vertical-align:top}
th{background:#eef}p.note{background:#fff7d6;border:1px solid #e0c96a;padding:8px 12px}.none{color:#555}
@media print{a{color:inherit}}
</style></head><body>
<h1>Personal health records</h1>
<p>Exported ${e(dt.format(at))}. Included: ${e(s.map((x) => x.label).join(', '))}.</p>
<p class="note">These are records the account holder entered or uploaded. They are not a medical assessment. This app is not an emergency service.</p>
''');

    if (s.contains(ExportSection.profile) && d.profile != null) {
      final p = d.profile!;
      b.write('<h2>Profile</h2>');
      b.write(
        table(
          ['Field', 'Value'],
          [
            ['Name', e(p.displayName)],
            if (p.dateOfBirth != null)
              ['Date of birth', e(day.format(p.dateOfBirth!))],
            ['Units', e(p.unitSystem.name)],
            ['Time zone', e(p.timeZone)],
            if ((p.emergencyContactName ?? '').isNotEmpty)
              [
                'Emergency contact',
                e('${p.emergencyContactName} ${p.emergencyContactPhone ?? ''}'),
              ],
          ],
        ),
      );
    }

    if (s.contains(ExportSection.documents)) {
      final docs = [...d.documents]
        ..sort((a, b) => b.recordDate.compareTo(a.recordDate));
      b.write('<h2>Records (${docs.length})</h2>');
      b.write(
        table(
          ['Date', 'Type', 'Title', 'Provider', 'Notes', 'Tags', 'File'],
          [
            for (final x in docs)
              [
                e(day.format(x.recordDate)),
                e(x.category.label),
                e(x.title),
                e(x.provider),
                e(x.notes),
                e(x.tags.join(', ')),
                fileLink(x.attachment),
              ],
          ],
        ),
      );
    }

    if (s.contains(ExportSection.vision)) {
      final rx = [...d.vision]..sort((a, b) => b.date.compareTo(a.date));
      b.write('<h2>Eye prescriptions (${rx.length})</h2>');
      String eye(EyeValues v) => e(
        'SPH ${Rx.diopters(v.sphere)}  CYL ${Rx.diopters(v.cylinder)}  '
        'AXIS ${Rx.axis(v.axis)}  ADD ${Rx.diopters(v.add)}'
        '${v.prism == null ? '' : '  PRISM ${Rx.prism(v.prism, v.prismBase)}'}',
      );
      b.write(
        table(
          [
            'Date',
            'Type',
            'Provider',
            'Right eye (OD)',
            'Left eye (OS)',
            'PD',
            'Expires',
            'Notes',
          ],
          [
            for (final x in rx)
              [
                e(day.format(x.date)),
                e(x.type.label),
                e(x.provider),
                eye(x.right),
                eye(x.left),
                e(
                  x.pd != null
                      ? Rx.mm(x.pd)
                      : 'R ${Rx.mm(x.pdRight)} / L ${Rx.mm(x.pdLeft)}',
                ),
                e(
                  x.expirationDate == null ? '' : day.format(x.expirationDate!),
                ),
                e(x.notes),
              ],
          ],
        ),
      );
    }

    if (s.contains(ExportSection.medications)) {
      final byId = {for (final m in d.medications) m.id: m};
      String name(String id) => byId[id]?.displayName ?? '(removed)';
      b.write('<h2>Medications (${d.medications.length})</h2>');
      b.write(
        table(
          [
            'Medication',
            'Form',
            'Instructions',
            'Status',
            'Started',
            'Ended',
            'Prescriber',
            'Notes',
          ],
          [
            for (final m in d.medications)
              [
                e(m.displayName),
                e(m.form.label),
                e(m.instructions),
                e(m.status.label),
                e(day.format(m.startDate)),
                e(m.endDate == null ? '' : day.format(m.endDate!)),
                e(m.prescriber),
                e(m.notes),
              ],
          ],
        ),
      );
      final purchases = [...d.purchases]
        ..sort((a, b) => b.date.compareTo(a.date));
      b.write('<h2>Purchases (${purchases.length})</h2>');
      b.write(
        table(
          ['Date', 'Medication', 'Pharmacy', 'Quantity', 'Receipt'],
          [
            for (final p in purchases)
              [
                e(day.format(p.date)),
                e(name(p.medicationId)),
                e(p.pharmacy),
                e(p.quantity),
                fileLink(p.receipt),
              ],
          ],
        ),
      );
      b.write('<h2>Reminder schedules (${d.reminders.length})</h2>');
      b.write(
        table(
          ['Medication', 'Schedule', 'Paused'],
          [
            for (final r in d.reminders)
              [
                e(name(r.medicationId)),
                e(r.summary((t) => t.key, day.format)),
                r.paused ? 'Yes' : 'No',
              ],
          ],
        ),
      );
      final logs = [...d.doseLogs]..sort((a, b) => b.day.compareTo(a.day));
      b.write('<h2>Dose history (${logs.length})</h2>');
      b.write(
        table(
          ['Date', 'Time', 'Medication', 'Recorded as'],
          [
            for (final l in logs)
              [
                e(day.format(l.day)),
                e(l.time.key),
                e(name(l.medicationId)),
                e(l.status.label),
              ],
          ],
        ),
      );
    }

    if (s.contains(ExportSection.measurements)) {
      final ms = [...d.measurements]
        ..sort((a, b) => b.takenAt.compareTo(a.takenAt));
      b.write('<h2>Measurements (${ms.length})</h2>');
      b.write(
        table(
          ['Date and time', 'Type', 'Reading', 'Source', 'Note'],
          [
            for (final m in ms)
              [
                e(dt.format(m.takenAt.toLocal())),
                e(m.type.label),
                e(m.display),
                e(
                  [
                    m.source.label,
                    if (m.sourceDetail.isNotEmpty) m.sourceDetail,
                  ].join(', '),
                ),
                e(m.note),
              ],
          ],
        ),
      );
    }

    if (s.contains(ExportSection.appointments)) {
      final ap = [...d.appointments]
        ..sort((a, b) => b.startsAt.compareTo(a.startsAt));
      b.write('<h2>Appointments (${ap.length})</h2>');
      b.write(
        table(
          ['Date and time', 'For', 'Provider', 'Location', 'Status', 'Notes'],
          [
            for (final a in ap)
              [
                e(dt.format(a.startsAt.toLocal())),
                e(a.title),
                e(a.provider),
                e(a.location),
                e(a.status.label),
                e(a.notes),
              ],
          ],
        ),
      );
    }

    if (s.contains(ExportSection.activity)) {
      b.write('<h2>Activity log (${d.activity.length})</h2>');
      b.write(
        table(
          ['When', 'What'],
          [
            for (final a in d.activity)
              [e(a['at'] ?? ''), e(describeAuditAction('${a['action']}'))],
          ],
        ),
      );
    }

    b.write('</body></html>');
    return b.toString();
  }
}

/// Turns Firestore values into plain JSON values (timestamps become ISO
/// strings; *At/*Date/day millis are converted too).
Map<String, Object?> _plain(Map<String, Object?> m) => {
  for (final MapEntry(:key, :value) in m.entries) key: _plainValue(key, value),
};

Object? _plainValue(String key, Object? v) {
  if (v is Timestamp) return v.toDate().toUtc().toIso8601String();
  if (v is DateTime) return v.toUtc().toIso8601String();
  if (v is int &&
      (key.endsWith('At') ||
          key.endsWith('Date') ||
          key == 'date' ||
          key == 'day')) {
    return DateTime.fromMillisecondsSinceEpoch(
      v,
      isUtc: true,
    ).toIso8601String();
  }
  if (v is Map) return _plain(Map<String, Object?>.from(v));
  if (v is List) return [for (final x in v) _plainValue('', x)];
  return v;
}

/// Plain-language description of an audit action.
String describeAuditAction(String action) {
  const things = {
    'document': 'a record',
    'vision': 'an eye prescription',
    'medication': 'a medication',
    'purchase': 'a purchase',
    'reminder': 'a reminder schedule',
    'dose': 'a dose',
    'measurement': 'a measurement',
    'appointment': 'an appointment',
    'profile': 'your profile',
  };
  switch (action) {
    case 'consent.accepted':
      return 'Accepted the data-use notice';
    case 'export.created':
      return 'Created an export of your information';
    case 'account.signed_in':
      return 'Signed in';
    case 'account.session_expired':
      return 'Signed out after 15 minutes without activity';
    case 'account.password_changed':
      return 'Changed the password';
    case 'wellness.reported':
      return 'Reported a problem with a wellness article';
    case 'account.deletion_requested':
      return 'Asked to delete the account';
  }
  final parts = action.split('.');
  if (parts.length == 2) {
    final thing = things[parts[0]] ?? parts[0];
    final verb = switch (parts[1]) {
      'created' => 'Added',
      'updated' => 'Changed',
      'deleted' => 'Deleted',
      'recorded' => 'Recorded',
      'viewed' => 'Viewed',
      'file_opened' => 'Opened the file of',
      'attachment_replaced' => 'Replaced the file of',
      _ => parts[1],
    };
    return '$verb $thing';
  }
  return action;
}
