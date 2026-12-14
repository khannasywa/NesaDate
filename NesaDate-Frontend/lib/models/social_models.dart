import 'public_profile.dart';

/// One paginated list response (`data` + `meta` from Laravel resources).
class PagedResult<T> {
  const PagedResult({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.total,
  });

  final List<T> items;
  final int currentPage;
  final int lastPage;
  final int total;

  bool get hasMore => currentPage < lastPage;
}

/// `LikeResource`: [user] is the other party's public profile.
class LikeEntry {
  const LikeEntry({
    required this.id,
    required this.userId,
    this.createdAt,
    this.likedBack = false,
    this.user,
  });

  final int id;
  final int userId;
  final DateTime? createdAt;
  final bool likedBack;
  final PublicProfileData? user;

  factory LikeEntry.fromJson(Map<String, dynamic> json) {
    final rawUser = json['user'];
    return LikeEntry(
      id: (json['id'] as num?)?.toInt() ?? 0,
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      createdAt: json['created_at'] is String
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      likedBack: json['liked_back'] == true,
      user: rawUser is Map
          ? PublicProfileData.fromJson(Map<String, dynamic>.from(rawUser))
          : null,
    );
  }
}

/// `MatchResource`.
class MatchEntry {
  const MatchEntry({
    required this.id,
    this.status,
    this.matchedAt,
    this.otherUser,
  });

  final int id;
  final String? status;
  final DateTime? matchedAt;
  final PublicProfileData? otherUser;

  factory MatchEntry.fromJson(Map<String, dynamic> json) {
    final rawOther = json['other_user'];
    return MatchEntry(
      id: (json['id'] as num?)?.toInt() ?? 0,
      status: json['status']?.toString(),
      matchedAt: json['matched_at'] is String
          ? DateTime.tryParse(json['matched_at'] as String)
          : null,
      otherUser: rawOther is Map
          ? PublicProfileData.fromJson(Map<String, dynamic>.from(rawOther))
          : null,
    );
  }
}

/// `FavoriteResource`.
class FavoriteEntry {
  const FavoriteEntry({required this.id, required this.userId, this.user});

  final int id;
  final int userId;
  final PublicProfileData? user;

  factory FavoriteEntry.fromJson(Map<String, dynamic> json) {
    final rawUser = json['user'];
    return FavoriteEntry(
      id: (json['id'] as num?)?.toInt() ?? 0,
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      user: rawUser is Map
          ? PublicProfileData.fromJson(Map<String, dynamic>.from(rawUser))
          : null,
    );
  }
}

/// `BlockedUserResource` — deliberately minimal (id/nickname/avatar only).
class BlockedUserEntry {
  const BlockedUserEntry({
    required this.id,
    required this.userId,
    this.reason,
    this.createdAt,
    this.nickname,
    this.avatarPath,
  });

  final int id;
  final int userId;
  final String? reason;
  final DateTime? createdAt;
  final String? nickname;
  final String? avatarPath;

  factory BlockedUserEntry.fromJson(Map<String, dynamic> json) {
    final rawUser = json['user'];
    final userMap = rawUser is Map ? Map<String, dynamic>.from(rawUser) : null;

    return BlockedUserEntry(
      id: (json['id'] as num?)?.toInt() ?? 0,
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      reason: json['reason']?.toString(),
      createdAt: json['created_at'] is String
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      nickname: userMap?['nickname']?.toString(),
      avatarPath: userMap?['avatar_path']?.toString(),
    );
  }
}

/// Result of `POST /likes`.
class LikeResult {
  const LikeResult({required this.matched, this.like, this.match});

  final bool matched;
  final LikeEntry? like;
  final MatchEntry? match;
}
