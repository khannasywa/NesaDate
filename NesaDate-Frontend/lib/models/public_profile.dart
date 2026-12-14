import 'profile_data.dart';

/// Another user's public profile (`PublicProfileResource`).
///
/// When [profileHidden] is true the backend returns a minimized stub with
/// null fields; the UI must treat it as a restricted profile.
class PublicProfileData {
  const PublicProfileData({
    required this.userId,
    this.nickname,
    this.age,
    this.genderLabel,
    this.campusName,
    this.faculty,
    this.studyProgram,
    this.enrollmentYear,
    this.avatarPath,
    this.bio,
    this.city,
    this.province,
    this.interests = const [],
    this.profileHidden = false,
  });

  final int userId;
  final String? nickname;
  final int? age;
  final String? genderLabel;
  final String? campusName;
  final String? faculty;
  final String? studyProgram;
  final int? enrollmentYear;
  final String? avatarPath;
  final String? bio;
  final String? city;
  final String? province;
  final List<InterestRef> interests;
  final bool profileHidden;

  String get displayName {
    if (profileHidden) return 'Profil disembunyikan';
    final name = nickname ?? 'Pengguna';
    return age != null ? '$name, $age' : name;
  }

  String get locationLabel {
    final parts = [
      city,
      province,
    ].where((part) => part != null && part.isNotEmpty).toList();
    return parts.isNotEmpty ? parts.join(', ') : (campusName ?? '');
  }

  factory PublicProfileData.fromJson(Map<String, dynamic> json) {
    int? asInt(dynamic value) => value is num ? value.toInt() : null;

    final campus = json['campus'];
    final rawInterests = json['interests'];

    return PublicProfileData(
      userId: asInt(json['user_id']) ?? 0,
      nickname: json['nickname']?.toString(),
      age: asInt(json['age']),
      genderLabel: json['gender_label']?.toString(),
      campusName: campus is Map ? campus['name']?.toString() : null,
      faculty: json['faculty']?.toString(),
      studyProgram: json['study_program']?.toString(),
      enrollmentYear: asInt(json['enrollment_year']),
      avatarPath: json['avatar_path']?.toString(),
      bio: json['bio']?.toString(),
      city: json['city']?.toString(),
      province: json['province']?.toString(),
      interests: rawInterests is List
          ? rawInterests
                .whereType<Map>()
                .map(
                  (item) =>
                      InterestRef.fromJson(Map<String, dynamic>.from(item)),
                )
                .toList()
          : const [],
      profileHidden: json['profile_hidden'] == true,
    );
  }
}
