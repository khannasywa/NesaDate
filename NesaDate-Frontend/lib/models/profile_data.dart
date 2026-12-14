/// Server profile as returned by `ProfileResource`
/// (`GET /profile`, `PATCH /profile`, `PUT /profile/interests`,
/// `POST /onboarding/complete`).
class ProfileData {
  const ProfileData({
    this.userId,
    this.nickname,
    this.age,
    this.gender,
    this.connectionPreference,
    this.campusId,
    this.campusName,
    this.faculty,
    this.studyProgram,
    this.enrollmentYear,
    this.avatarPath,
    this.bio,
    this.city,
    this.province,
    this.isDiscoverable,
    this.profileCompletedAt,
    this.interests = const [],
  });

  final int? userId;
  final String? nickname;
  final int? age;
  final String? gender;
  final String? connectionPreference;
  final int? campusId;
  final String? campusName;
  final String? faculty;
  final String? studyProgram;
  final int? enrollmentYear;
  final String? avatarPath;
  final String? bio;
  final String? city;
  final String? province;
  final bool? isDiscoverable;
  final DateTime? profileCompletedAt;
  final List<InterestRef> interests;

  factory ProfileData.fromJson(Map<String, dynamic> json) {
    int? asInt(dynamic value) => value is num ? value.toInt() : null;
    String? asString(dynamic value) => value?.toString();

    final campus = json['campus'];
    final rawInterests = json['interests'];

    return ProfileData(
      userId: asInt(json['user_id']),
      nickname: asString(json['nickname']),
      age: asInt(json['age']),
      gender: asString(json['gender']),
      connectionPreference: asString(json['connection_preference']),
      campusId: asInt(json['campus_id']),
      campusName: campus is Map ? asString(campus['name']) : null,
      faculty: asString(json['faculty']),
      studyProgram: asString(json['study_program']),
      enrollmentYear: asInt(json['enrollment_year']),
      avatarPath: asString(json['avatar_path']),
      bio: asString(json['bio']),
      city: asString(json['city']),
      province: asString(json['province']),
      isDiscoverable: json['is_discoverable'] is bool
          ? json['is_discoverable'] as bool
          : null,
      profileCompletedAt: json['profile_completed_at'] is String
          ? DateTime.tryParse(json['profile_completed_at'] as String)
          : null,
      interests: rawInterests is List
          ? rawInterests
                .whereType<Map>()
                .map(
                  (item) =>
                      InterestRef.fromJson(Map<String, dynamic>.from(item)),
                )
                .toList()
          : const [],
    );
  }
}

/// Reference-data interest (`InterestResource` fields id/name/slug/...).
class InterestRef {
  const InterestRef({required this.id, required this.name, this.slug});

  final int id;
  final String name;
  final String? slug;

  factory InterestRef.fromJson(Map<String, dynamic> json) {
    return InterestRef(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      slug: json['slug']?.toString(),
    );
  }
}

/// Reference-data campus (`CampusResource` fields id/name/slug/city/province).
class CampusRef {
  const CampusRef({
    required this.id,
    required this.name,
    this.slug,
    this.city,
    this.province,
  });

  final int id;
  final String name;
  final String? slug;
  final String? city;
  final String? province;

  factory CampusRef.fromJson(Map<String, dynamic> json) {
    return CampusRef(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      slug: json['slug']?.toString(),
      city: json['city']?.toString(),
      province: json['province']?.toString(),
    );
  }
}
