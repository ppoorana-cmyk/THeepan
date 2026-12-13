/// A user's profile and preferences (SRS 3.1).
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.displayName,
    this.dateOfBirth,
    this.unitSystem = UnitSystem.metric,
    this.timeZone = 'America/Toronto',
    this.emergencyContactName,
    this.emergencyContactPhone,
    this.consentVersion,
    this.consentAcceptedAt,
  });

  final String uid;
  final String displayName;
  final DateTime? dateOfBirth;
  final UnitSystem unitSystem;
  final String timeZone;
  final String? emergencyContactName;
  final String? emergencyContactPhone;

  /// Version of the data-use notice the user accepted, if any.
  final int? consentVersion;
  final DateTime? consentAcceptedAt;

  bool hasAcceptedConsent(int currentVersion) =>
      consentVersion != null && consentVersion! >= currentVersion;

  UserProfile copyWith({
    String? displayName,
    DateTime? dateOfBirth,
    UnitSystem? unitSystem,
    String? timeZone,
    String? emergencyContactName,
    String? emergencyContactPhone,
    int? consentVersion,
    DateTime? consentAcceptedAt,
  }) {
    return UserProfile(
      uid: uid,
      displayName: displayName ?? this.displayName,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      unitSystem: unitSystem ?? this.unitSystem,
      timeZone: timeZone ?? this.timeZone,
      emergencyContactName: emergencyContactName ?? this.emergencyContactName,
      emergencyContactPhone:
          emergencyContactPhone ?? this.emergencyContactPhone,
      consentVersion: consentVersion ?? this.consentVersion,
      consentAcceptedAt: consentAcceptedAt ?? this.consentAcceptedAt,
    );
  }

  /// Plain map; dates are stored as milliseconds since epoch (UTC) so the
  /// model stays independent of the Firestore SDK and is easy to test/export.
  Map<String, Object?> toMap() => {
        'displayName': displayName,
        'dateOfBirth': dateOfBirth?.toUtc().millisecondsSinceEpoch,
        'unitSystem': unitSystem.name,
        'timeZone': timeZone,
        'emergencyContactName': emergencyContactName,
        'emergencyContactPhone': emergencyContactPhone,
        'consentVersion': consentVersion,
        'consentAcceptedAt': consentAcceptedAt?.toUtc().millisecondsSinceEpoch,
      };

  factory UserProfile.fromMap(String uid, Map<String, Object?> map) {
    DateTime? date(Object? v) => v is int
        ? DateTime.fromMillisecondsSinceEpoch(v, isUtc: true)
        : null;
    return UserProfile(
      uid: uid,
      displayName: (map['displayName'] as String?) ?? '',
      dateOfBirth: date(map['dateOfBirth']),
      unitSystem: UnitSystem.values.firstWhere(
        (u) => u.name == map['unitSystem'],
        orElse: () => UnitSystem.metric,
      ),
      timeZone: (map['timeZone'] as String?) ?? 'America/Toronto',
      emergencyContactName: map['emergencyContactName'] as String?,
      emergencyContactPhone: map['emergencyContactPhone'] as String?,
      consentVersion: map['consentVersion'] as int?,
      consentAcceptedAt: date(map['consentAcceptedAt']),
    );
  }
}

enum UnitSystem {
  metric('Metric (kg, cm, mmol/L)'),
  imperial('Imperial (lb, in, mg/dL)');

  const UnitSystem(this.label);
  final String label;
}
