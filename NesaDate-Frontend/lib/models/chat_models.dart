import 'public_profile.dart';

/// One chat message (`MessageResource`).
class AppMessage {
  const AppMessage({
    required this.id,
    required this.conversationId,
    this.senderId,
    this.type,
    this.body,
    this.mediaPath,
    this.mediaUrl,
    this.storyId,
    this.storyMediaUrl,
    this.replyToId,
    this.senderNickname,
    this.createdAt,
  });

  final int id;
  final int conversationId;
  final int? senderId;
  final String? type;
  final String? body;
  final String? mediaPath;
  final String? mediaUrl;
  final int? storyId;
  final String? storyMediaUrl;
  final int? replyToId;
  final String? senderNickname;
  final DateTime? createdAt;

  factory AppMessage.fromJson(Map<String, dynamic> json) {
    String? senderNickname;
    final sender = json['sender'];
    if (sender is Map) {
      senderNickname = sender['nickname']?.toString();
    }

    String? storyMediaUrl;
    final story = json['story'];
    if (story is Map) {
      storyMediaUrl = story['media_url']?.toString();
    }

    return AppMessage(
      id: (json['id'] as num?)?.toInt() ?? 0,
      conversationId: (json['conversation_id'] as num?)?.toInt() ?? 0,
      senderId: (json['sender_id'] as num?)?.toInt(),
      type: json['type']?.toString(),
      body: json['body']?.toString(),
      mediaPath: json['media_path']?.toString(),
      mediaUrl: json['media_url']?.toString(),
      storyId: (json['story_id'] as num?)?.toInt(),
      storyMediaUrl: storyMediaUrl,
      replyToId: (json['reply_to_id'] as num?)?.toInt(),
      senderNickname: senderNickname,
      createdAt: json['created_at'] is String
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }
}

/// One conversation (`ConversationResource`).
class AppConversation {
  const AppConversation({
    required this.id,
    this.type,
    this.name,
    this.displayName,
    this.communityId,
    this.otherUser,
    this.role,
    this.isFavorite = false,
    this.unreadCount = 0,
    this.lastMessage,
    this.lastMessageAt,
  });

  final int id;
  final String? type;
  final String? name;
  final String? displayName;
  final int? communityId;
  final PublicProfileData? otherUser;
  final String? role;
  final bool isFavorite;
  final int unreadCount;
  final AppMessage? lastMessage;
  final DateTime? lastMessageAt;

  bool get isGroup => type == 'group';

  int? get otherUserId => otherUser?.userId;

  String get title {
    if (displayName != null && displayName!.isNotEmpty) return displayName!;
    if (name != null && name!.isNotEmpty) return name!;
    return otherUser?.nickname ?? 'Percakapan';
  }

  factory AppConversation.fromJson(Map<String, dynamic> json) {
    final rawOther = json['other_user'];
    final rawLast = json['last_message'];

    return AppConversation(
      id: (json['id'] as num?)?.toInt() ?? 0,
      type: json['type']?.toString(),
      name: json['name']?.toString(),
      displayName: json['display_name']?.toString(),
      communityId: (json['community_id'] as num?)?.toInt(),
      otherUser: rawOther is Map
          ? PublicProfileData.fromJson(Map<String, dynamic>.from(rawOther))
          : null,
      role: json['role']?.toString(),
      isFavorite: json['is_favorite'] == true,
      unreadCount: (json['unread_count'] as num?)?.toInt() ?? 0,
      lastMessage: rawLast is Map
          ? AppMessage.fromJson(Map<String, dynamic>.from(rawLast))
          : null,
      lastMessageAt: json['last_message_at'] is String
          ? DateTime.tryParse(json['last_message_at'] as String)
          : null,
    );
  }
}

/// A page of messages with the backend's custom cursor meta.
class MessagePage {
  const MessagePage({
    required this.items,
    required this.hasMore,
    this.nextBeforeId,
  });

  final List<AppMessage> items;
  final bool hasMore;
  final int? nextBeforeId;
}
