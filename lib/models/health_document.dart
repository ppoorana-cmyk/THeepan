/// A medical document record (SRS 3.2).
class HealthDocument {
  const HealthDocument({
    required this.id,
    required this.category,
    required this.title,
    required this.recordDate,
    this.provider = '',
    this.notes = '',
    this.tags = const [],
    this.attachment,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final DocumentCategory category;
  final String title;
  final DateTime recordDate;
  final String provider;
  final String notes;
  final List<String> tags;
  final Attachment? attachment;
  final DateTime createdAt;
  final DateTime updatedAt;

  HealthDocument copyWith({
    DocumentCategory? category,
    String? title,
    DateTime? recordDate,
    String? provider,
    String? notes,
    List<String>? tags,
    Attachment? attachment,
    DateTime? updatedAt,
  }) {
    return HealthDocument(
      id: id,
      category: category ?? this.category,
      title: title ?? this.title,
      recordDate: recordDate ?? this.recordDate,
      provider: provider ?? this.provider,
      notes: notes ?? this.notes,
      tags: tags ?? this.tags,
      attachment: attachment ?? this.attachment,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() => {
    'category': category.name,
    'title': title,
    'recordDate': recordDate.toUtc().millisecondsSinceEpoch,
    'provider': provider,
    'providerLower': provider.trim().toLowerCase(),
    'notes': notes,
    'tags': tags,
    'attachment': attachment?.toMap(),
    'createdAt': createdAt.toUtc().millisecondsSinceEpoch,
    'updatedAt': updatedAt.toUtc().millisecondsSinceEpoch,
  };

  factory HealthDocument.fromMap(String id, Map<String, Object?> map) {
    DateTime date(Object? v) => v is int
        ? DateTime.fromMillisecondsSinceEpoch(v, isUtc: true)
        : DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    final att = map['attachment'];
    return HealthDocument(
      id: id,
      category: DocumentCategory.fromName(map['category'] as String?),
      title: (map['title'] as String?) ?? '',
      recordDate: date(map['recordDate']),
      provider: (map['provider'] as String?) ?? '',
      notes: (map['notes'] as String?) ?? '',
      tags: ((map['tags'] as List?) ?? const []).whereType<String>().toList(),
      attachment: att is Map
          ? Attachment.fromMap(Map<String, Object?>.from(att))
          : null,
      createdAt: date(map['createdAt']),
      updatedAt: date(map['updatedAt']),
    );
  }
}

/// Reference to the original uploaded file in Cloud Storage. The file is
/// stored as uploaded, without compression or conversion.
class Attachment {
  const Attachment({
    required this.storagePath,
    required this.fileName,
    required this.contentType,
    required this.sizeBytes,
  });

  final String storagePath;
  final String fileName;
  final String contentType;
  final int sizeBytes;

  bool get isImage => contentType.startsWith('image/');
  bool get isPdf => contentType == 'application/pdf';

  Map<String, Object?> toMap() => {
    'storagePath': storagePath,
    'fileName': fileName,
    'contentType': contentType,
    'sizeBytes': sizeBytes,
  };

  factory Attachment.fromMap(Map<String, Object?> map) => Attachment(
    storagePath: (map['storagePath'] as String?) ?? '',
    fileName: (map['fileName'] as String?) ?? '',
    contentType: (map['contentType'] as String?) ?? 'application/octet-stream',
    sizeBytes: (map['sizeBytes'] as int?) ?? 0,
  );
}

enum DocumentCategory {
  labResult('Lab result'),
  imaging('Imaging'),
  visitSummary('Visit summary'),
  prescription('Prescription'),
  vaccination('Vaccination'),
  referral('Referral'),
  insurance('Insurance'),
  other('Other');

  const DocumentCategory(this.label);
  final String label;

  static DocumentCategory fromName(String? name) => values.firstWhere(
    (c) => c.name == name,
    orElse: () => DocumentCategory.other,
  );
}

/// Supported upload types and size limit (SRS 3.2, configurable here and in
/// storage.rules).
class UploadPolicy {
  static const maxBytes = 20 * 1024 * 1024;
  static const contentTypes = {
    'pdf': 'application/pdf',
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'heic': 'image/heic',
    'webp': 'image/webp',
  };
  static List<String> get extensions => contentTypes.keys.toList();

  /// Returns the content type, or null if the extension is not supported.
  static String? contentTypeFor(String fileName) {
    final dot = fileName.lastIndexOf('.');
    if (dot < 0) return null;
    return contentTypes[fileName.substring(dot + 1).toLowerCase()];
  }

  /// Returns a plain-language problem, or null if the file is acceptable.
  static String? validate(String fileName, int sizeBytes) {
    if (contentTypeFor(fileName) == null) {
      return 'That file type is not supported. Use PDF, JPG, PNG, HEIC or WebP.';
    }
    if (sizeBytes <= 0) return 'That file is empty.';
    if (sizeBytes > maxBytes) return 'Files must be 20 MB or smaller.';
    return null;
  }
}

/// Search and filter criteria for the records list.
class DocumentFilter {
  const DocumentFilter({
    this.query = '',
    this.category,
    this.provider,
    this.from,
    this.to,
  });

  final String query;
  final DocumentCategory? category;
  final String? provider;
  final DateTime? from;
  final DateTime? to;

  bool get isEmpty =>
      query.trim().isEmpty &&
      category == null &&
      (provider == null || provider!.isEmpty) &&
      from == null &&
      to == null;

  bool matches(HealthDocument d) {
    if (category != null && d.category != category) return false;
    if (provider != null &&
        provider!.isNotEmpty &&
        d.provider.trim().toLowerCase() != provider!.trim().toLowerCase()) {
      return false;
    }
    final day = DateTime.utc(
      d.recordDate.year,
      d.recordDate.month,
      d.recordDate.day,
    );
    if (from != null &&
        day.isBefore(DateTime.utc(from!.year, from!.month, from!.day))) {
      return false;
    }
    if (to != null && day.isAfter(DateTime.utc(to!.year, to!.month, to!.day))) {
      return false;
    }
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final haystack = [
      d.title,
      d.provider,
      d.notes,
      d.category.label,
      ...d.tags,
      d.attachment?.fileName ?? '',
    ].join(' ').toLowerCase();
    return q.split(RegExp(r'\s+')).every(haystack.contains);
  }

  List<HealthDocument> apply(List<HealthDocument> docs) {
    final out = docs.where(matches).toList()
      ..sort((a, b) => b.recordDate.compareTo(a.recordDate));
    return out;
  }
}

/// Distinct provider names, for the provider filter.
List<String> providersOf(List<HealthDocument> docs) {
  final seen = <String, String>{};
  for (final d in docs) {
    final p = d.provider.trim();
    if (p.isNotEmpty) seen.putIfAbsent(p.toLowerCase(), () => p);
  }
  final list = seen.values.toList()
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return list;
}

/// Parses comma-separated tags, trimming and de-duplicating.
List<String> parseTags(String input) {
  final seen = <String>{};
  return [
    for (final t in input.split(','))
      if (t.trim().isNotEmpty && seen.add(t.trim().toLowerCase())) t.trim(),
  ];
}
