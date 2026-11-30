part of 'main.dart';

final ValueNotifier<int> profileRevision = ValueNotifier<int>(0);

/// Satu sumber data utama seluruh profil pengguna NesaDate.

class AppState {
  static String nickname = '';
  static String age = '';

  // Identitas gender pengguna: Boy / Girl
  static String gender = 'Girl';

  // Preferensi koneksi: Boy / Girl / Everyone
  static String connectionPreference = 'Boy';

  static String campus = '';
  static String faculty = '';
  static String program = '';
  static String year = '';

  static List<String> interests = [];

  static String? photoAsset;
  static Uint8List? photoBytes;

  // LOAD PROFILE
  static Future<void> loadProfile() async {
    final prefs = await SharedPreferences.getInstance();

    nickname = prefs.getString('profile_nickname') ?? nickname;
    age = prefs.getString('profile_age') ?? age;
    gender = prefs.getString('profile_gender') ?? gender;

    connectionPreference =
        prefs.getString('profile_connection_preference') ??
        connectionPreference;

    campus = prefs.getString('profile_campus') ?? campus;
    faculty = prefs.getString('profile_faculty') ?? faculty;
    program = prefs.getString('profile_program') ?? program;
    year = prefs.getString('profile_year') ?? year;

    interests = prefs.getStringList('profile_interests') ?? interests;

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

  // SAVE PROFILE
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

    // Beritahu seluruh aplikasi bahwa profil telah berubah.
    profilePhotoNotifier.value = photoBytes;
    currentProfilePhotoPath.value = null;
    profileRevision.value++;
  }
}
