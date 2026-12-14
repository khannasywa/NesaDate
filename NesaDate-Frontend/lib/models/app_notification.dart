import 'public_profile.dart';

/// One notification (`NotificationResource`).
///
/// [actorProfile] is the actor's public profile when the backend loaded it;
/// account fields of the actor are never part of this payload.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.userId,
    this.actorId,
    this.type,
    this.title,
    this.body,
    this.data = const {},
    this.readAt,
    this.actorName,
    this.actorProfile,
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final int userId;
  final int? actorId;
  final String? type;
  final String? title;
  final String? body;
  final Map<String, dynamic> data;
  final DateTime? readAt;
  final String? actorName;
  final PublicProfileData? actorProfile;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isUnread => readAt == null;

  AppNotification copyWith({DateTime? readAt}) {
    return AppNotification(
      id: id,
      userId: userId,
      actorId: actorId,
      type: type,
      title: title,
      body: body,
      data: data,
      readAt: readAt ?? this.readAt,
      actorName: actorName,
      actorProfile: actorProfile,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(dynamic value) =>
        value is String ? DateTime.tryParse(value) : null;

    String? actorName;
    PublicProfileData? actorProfile;
    final actor = json['actor'];
    if (actor is Map) {
      actorName = actor['name']?.toString();
      final profile = actor['profile'];
      if (profile is Map) {
        final profileMap = Map<String, dynamic>.from(profile);
        // PublicProfileResource emits user_id; keep a usable id fallback.
        profileMap.putIfAbsent('user_id', () => actor['id']);
        actorProfile = PublicProfileData.fromJson(profileMap);
      }
    }

    return AppNotification(
      id: (json['id'] as num?)?.toInt() ?? 0,
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      actorId: (json['actor_id'] as num?)?.toInt(),
      type: json['type']?.toString(),
      title: json['title']?.toString(),
      body: json['body']?.toString(),
      data: json['data'] is Map
          ? Map<String, dynamic>.from(json['data'] as Map)
          : const {},
      readAt: parseDate(json['read_at']),
      actorName: actorName,
      actorProfile: actorProfile,
      createdAt: parseDate(json['created_at']),
      updatedAt: parseDate(json['updated_at']),
    );
  }
}
