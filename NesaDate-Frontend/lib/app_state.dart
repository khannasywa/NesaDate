part of 'main.dart';

final ValueNotifier<int> profileRevision = ValueNotifier<int>(0);

class AppState {
  static String nickname = '';
  static String age = '';
  static String gender = '';
  static String connectionPreference = '';

  static String campus = '';
  static int? campusId;
  static String faculty = '';
  static String program = '';
  static String year = '';

  static List<String> interests = [];

  static String? photoAsset;
  static Uint8List? photoBytes;

  /// Wipe locally cached profile data (incl. the Base64 photo) so a
  /// previous account's data can never surface after logout/account switch.
  /// Non-sensitive preferences outside `profile_*` are left untouched.
  static Future<void> clearLocalProfile() async {
    final prefs = await SharedPreferences.getInstance();
    const keys = [
      'profile_nickname',
      'profile_age',
      'profile_gender',
      'profile_connection_preference',
      'profile_campus',
      'profile_campus_id',
      'profile_faculty',
      'profile_program',
      'profile_year',
      'profile_interests',
      'profile_photo_asset',
      'profile_photo_bytes',
    ];
    for (final key in keys) {
      await prefs.remove(key);
    }

    nickname = '';
    age = '';
    gender = '';
    connectionPreference = '';
    campus = '';
    campusId = null;
    faculty = '';
    program = '';
    year = '';
    interests = [];
    photoAsset = null;
    photoBytes = null;

    profilePhotoNotifier.value = null;
    currentProfilePhotoPath.value = null;
    profileRevision.value++;
  }

  /// Apply the server profile (from `GET /user` / login response) into the
  /// local UI state using the app's existing display conventions
  /// (`Boy`/`Girl`/`Both`), then persist it locally.
  static Future<void> applyServerProfile(AppUser user) async {
    final profile = user.profile;

    if (profile == null) {
      nickname = user.name;
      await saveProfile();
      return;
    }

    await applyProfileData(ProfileData.fromJson(profile));
  }

  /// Apply a server `ProfileData` (from `/profile` endpoints) into the
  /// local UI state using the app's existing display conventions
  /// (`Boy`/`Girl`/`Both`), then persist it locally. When the server has
  /// an avatar and no local photo is cached (e.g. fresh login on a new
  /// device), the avatar bytes are downloaded from the authenticated
  /// media endpoint; a locally picked photo always takes precedence.
  static Future<void> applyProfileData(ProfileData data) async {
    String localGender(String? value) => switch (value) {
      'male' => 'Boy',
      'female' => 'Girl',
      final other => other ?? '',
    };

    String localPreference(String? value) => switch (value) {
      'male' => 'Boy',
      'female' => 'Girl',
      'everyone' => 'Both',
      final other => other ?? '',
    };

    nickname = data.nickname ?? nickname;
    age = data.age?.toString() ?? '';
    gender = localGender(data.gender);
    connectionPreference = localPreference(data.connectionPreference);
    campusId = data.campusId;
    campus = data.campusName ?? '';
    faculty = data.faculty ?? '';
    program = data.studyProgram ?? '';
    year = data.enrollmentYear?.toString() ?? '';
    interests = data.interests
        .map((interest) => interest.name)
        .where((name) => name.isNotEmpty)
        .toList();

    await saveProfile();

    if (photoBytes == null &&
        data.avatarPath != null &&
        data.avatarPath!.isNotEmpty) {
      try {
        final bytes = await profileService.downloadOwnAvatar();
        if (bytes != null && bytes.isNotEmpty) {
          photoBytes = bytes;
          photoAsset = null;
          await saveProfile();
        }
      } catch (_) {
        // Avatar download is best-effort; text profile is already applied.
      }
    }
  }

  static Future<void> loadProfile() async {
    final prefs = await SharedPreferences.getInstance();

    nickname = prefs.getString('profile_nickname') ?? '';
    age = prefs.getString('profile_age') ?? '';
    gender = prefs.getString('profile_gender') ?? '';
    connectionPreference =
        prefs.getString('profile_connection_preference') ?? '';

    campus = prefs.getString('profile_campus') ?? '';
    campusId = prefs.getInt('profile_campus_id');
    faculty = prefs.getString('profile_faculty') ?? '';
    program = prefs.getString('profile_program') ?? '';
    year = prefs.getString('profile_year') ?? '';

    interests = prefs.getStringList('profile_interests') ?? [];

    photoAsset = prefs.getString('profile_photo_asset');

    final savedPhoto = prefs.getString('profile_photo_bytes');

    if (savedPhoto != null && savedPhoto.isNotEmpty) {
      try {
        photoBytes = base64Decode(savedPhoto);
      } catch (_) {
        photoBytes = null;
        await prefs.remove('profile_photo_bytes');
      }
    } else {
      photoBytes = null;
    }

    profilePhotoNotifier.value = photoBytes;
    currentProfilePhotoPath.value = null;

    profileRevision.value++;
  }

  static Future<void> saveProfile() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString('profile_nickname', nickname);
    await prefs.setString('profile_age', age);
    await prefs.setString('profile_gender', gender);
    await prefs.setString(
      'profile_connection_preference',
      connectionPreference,
    );

    await prefs.setString('profile_campus', campus);
    if (campusId != null) {
      await prefs.setInt('profile_campus_id', campusId!);
    } else {
      await prefs.remove('profile_campus_id');
    }
    await prefs.setString('profile_faculty', faculty);
    await prefs.setString('profile_program', program);
    await prefs.setString('profile_year', year);

    await prefs.setStringList('profile_interests', interests);

    if (photoAsset != null && photoAsset!.isNotEmpty) {
      await prefs.setString('profile_photo_asset', photoAsset!);
    } else {
      await prefs.remove('profile_photo_asset');
    }

    if (photoBytes != null) {
      await prefs.setString('profile_photo_bytes', base64Encode(photoBytes!));
    } else {
      await prefs.remove('profile_photo_bytes');
    }

    profilePhotoNotifier.value = photoBytes;
    currentProfilePhotoPath.value = null;

    profileRevision.value++;
  }
}
