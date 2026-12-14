import 'public_profile.dart';

/// One community (`CommunityResource`).
class AppCommunity {
  const AppCommunity({
    required this.id,
    this.name,
    this.slug,
    this.username,
    this.category,
    this.description,
    this.privacy,
    this.ownerId,
    this.isVerified = false,
    this.conversationId,
  });

  final int id;
  final String? name;
  final String? slug;
  final String? username;
  final String? category;
  final String? description;
  final String? privacy;
  final int? ownerId;
  final bool isVerified;
  final int? conversationId;

  bool get isPrivate => privacy == 'private';

  factory AppCommunity.fromJson(Map<String, dynamic> json) {
    int? conversationId;
    final conversation = json['conversation'];
    if (conversation is Map) {
      conversationId = (conversation['id'] as num?)?.toInt();
    }

    return AppCommunity(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString(),
      slug: json['slug']?.toString(),
      username: json['username']?.toString(),
      category: json['category']?.toString(),
      description: json['description']?.toString(),
      privacy: json['privacy']?.toString(),
      ownerId: (json['owner_id'] as num?)?.toInt(),
      isVerified: json['is_verified'] == true,
      conversationId: conversationId,
    );
  }
}

/// One community member (`CommunityMemberController@index` entries).
class AppCommunityMember {
  const AppCommunityMember({
    required this.userId,
    this.role,
    this.status,
    this.user,
  });

  final int userId;
  final String? role;
  final String? status;
  final PublicProfileData? user;

  String get nickname => user?.nickname ?? 'Pengguna';

  factory AppCommunityMember.fromJson(Map<String, dynamic> json) {
    final rawUser = json['user'];
    return AppCommunityMember(
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      role: json['role']?.toString(),
      status: json['status']?.toString(),
      user: rawUser is Map
          ? PublicProfileData.fromJson(Map<String, dynamic>.from(rawUser))
          : null,
    );
  }
}

/// One community post (`CommunityPostResource`). The resource exposes no
/// media URL and no reaction counts, so posts render as text here.
class AppCommunityPost {
  const AppCommunityPost({
    required this.id,
    required this.communityId,
    this.authorId,
    this.category,
    this.title,
    this.body,
    this.isPinned = false,
    this.authorNickname,
    this.createdAt,
  });

  final int id;
  final int communityId;
  final int? authorId;
  final String? category;
  final String? title;
  final String? body;
  final bool isPinned;
  final String? authorNickname;
  final DateTime? createdAt;

  factory AppCommunityPost.fromJson(Map<String, dynamic> json) {
    String? authorNickname;
    final author = json['author'];
    if (author is Map) {
      final profile = author['profile'];
      if (profile is Map) {
        authorNickname = profile['nickname']?.toString();
      }
      authorNickname ??= author['name']?.toString();
    }

    return AppCommunityPost(
      id: (json['id'] as num?)?.toInt() ?? 0,
      communityId: (json['community_id'] as num?)?.toInt() ?? 0,
      authorId: (json['author_id'] as num?)?.toInt(),
      category: json['category']?.toString(),
      title: json['title']?.toString(),
      body: json['body']?.toString(),
      isPinned: json['is_pinned'] == true,
      authorNickname: authorNickname,
      createdAt: json['created_at'] is String
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }
}
