import 'public_profile.dart';

/// One story (`StoryResource`). [mediaUrl] is an authenticated API
/// endpoint (Bearer required) — never a public storage URL.
class AppStory {
  const AppStory({
    required this.id,
    required this.userId,
    this.user,
    this.mediaPath,
    this.mediaUrl,
    this.mediaType,
    this.caption,
    this.durationSeconds,
    this.visibility,
    this.viewsCount = 0,
    this.likesCount = 0,
    this.isViewed = false,
    this.isLiked = false,
    this.expiresAt,
  });

  final int id;
  final int userId;
  final PublicProfileData? user;
  final String? mediaPath;
  final String? mediaUrl;
  final String? mediaType;
  final String? caption;
  final int? durationSeconds;
  final String? visibility;
  final int viewsCount;
  final int likesCount;
  final bool isViewed;
  final bool isLiked;
  final DateTime? expiresAt;

  String get ownerNickname => user?.nickname ?? 'Pengguna';

  factory AppStory.fromJson(Map<String, dynamic> json) {
    final rawUser = json['user'];

    return AppStory(
      id: (json['id'] as num?)?.toInt() ?? 0,
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      user: rawUser is Map
          ? PublicProfileData.fromJson(Map<String, dynamic>.from(rawUser))
          : null,
      mediaPath: json['media_path']?.toString(),
      mediaUrl: json['media_url']?.toString(),
      mediaType: json['media_type']?.toString(),
      caption: json['caption']?.toString(),
      durationSeconds: (json['duration_seconds'] as num?)?.toInt(),
      visibility: json['visibility']?.toString(),
      viewsCount: (json['views_count'] as num?)?.toInt() ?? 0,
      likesCount: (json['likes_count'] as num?)?.toInt() ?? 0,
      isViewed: json['is_viewed'] == true,
      isLiked: json['is_liked'] == true,
      expiresAt: json['expires_at'] is String
          ? DateTime.tryParse(json['expires_at'] as String)
          : null,
    );
  }
}
