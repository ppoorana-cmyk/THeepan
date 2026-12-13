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
    this.wellness = const WellnessPrefs(),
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

  /// Optional, off by default (SRS 7: record-keeping works without
  /// wellness personalization).
  final WellnessPrefs wellness;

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
    WellnessPrefs? wellness,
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
      wellness: wellness ?? this.wellness,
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
    'wellness': wellness.toMap(),
  };

  factory UserProfile.fromMap(String uid, Map<String, Object?> map) {
    DateTime? date(Object? v) =>
        v is int ? DateTime.fromMillisecondsSinceEpoch(v, isUtc: true) : null;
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
      wellness: map['wellness'] is Map
          ? WellnessPrefs.fromMap(
              Map<String, Object?>.from(map['wellness'] as Map),
            )
          : const WellnessPrefs(),
    );
  }
}

enum UnitSystem {
  metric('Metric (kg, cm, mmol/L)'),
  imperial('Imperial (lb, in, mg/dL)');

  const UnitSystem(this.label);
  final String label;
}

/// Eating patterns a user can choose so food articles show relevant notes.
enum DietPattern {
  none('No preference'),
  vegetarian('Vegetarian'),
  vegan('Vegan'),
  halal('Halal'),
  kosher('Kosher');

  const DietPattern(this.label);
  final String label;
}

/// Situations where general wellness content may not fit and a
/// professional should be consulted first (SRS 3.7).
enum HealthConsideration {
  allergies('Food allergies or intolerances'),
  pregnancy('Pregnant or breastfeeding'),
  chronicCondition('A long-term health condition'),
  prescribedDiet('A diet or activity limits from a professional');

  const HealthConsideration(this.label);
  final String label;
}

class WellnessPrefs {
  const WellnessPrefs({
    this.personalize = false,
    this.diet = DietPattern.none,
    this.considerations = const {},
  });

  /// When false, articles show without any personal notes.
  final bool personalize;
  final DietPattern diet;
  final Set<HealthConsideration> considerations;

  Map<String, Object?> toMap() => {
    'personalize': personalize,
    'diet': diet.name,
    'considerations': [for (final c in considerations) c.name]..sort(),
  };

  factory WellnessPrefs.fromMap(Map<String, Object?> m) => WellnessPrefs(
    personalize: m['personalize'] == true,
    diet: DietPattern.values.firstWhere(
      (d) => d.name == m['diet'],
      orElse: () => DietPattern.none,
    ),
    considerations: {
      for (final n in (m['considerations'] as List?) ?? const [])
        ...HealthConsideration.values.where((c) => c.name == n),
    },
  );
}
