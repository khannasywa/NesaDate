import 'package:dio/dio.dart';

import '../core/network/api_client.dart';
import '../models/chat_models.dart';
import '../models/social_models.dart';

/// Conversations and messages (`ConversationResource`/`MessageResource`).
///
/// Message list pagination is cursor-based (`before_id`/`next_before_id`),
/// not the standard page envelope used by the other list endpoints.
class ConversationService {
  ConversationService(this._client);

  final ApiClient _client;

  Future<PagedResult<AppConversation>> listConversations({
    int page = 1,
    int perPage = 15,
  }) async {
    final data = await _client.get(
      '/conversations',
      queryParameters: {'page': page, 'per_page': perPage},
    ) as Map<String, dynamic>;

    return _paged(data, AppConversation.fromJson);
  }

  Future<AppConversation> openDirect(int userId) async {
    final data = await _client.post(
      '/conversations/direct',
      data: {'user_id': userId},
    ) as Map<String, dynamic>;
    return AppConversation.fromJson(_dataMap(data));
  }

  Future<AppConversation> createGroup({
    required String name,
    required List<int> memberIds,
  }) async {
    final data = await _client.post(
      '/conversations/group',
      data: {'name': name, 'member_ids': memberIds},
    ) as Map<String, dynamic>;
    return AppConversation.fromJson(_dataMap(data));
  }

  Future<AppConversation> getConversation(int conversationId) async {
    final data = await _client.get(
      '/conversations/$conversationId',
    ) as Map<String, dynamic>;
    return AppConversation.fromJson(_dataMap(data));
  }

  Future<MessagePage> getMessages(
    int conversationId, {
    int? beforeId,
    int perPage = 30,
  }) async {
    final data = await _client.get(
      '/conversations/$conversationId/messages',
      queryParameters: {
        'per_page': perPage,
        if (beforeId != null) 'before_id': beforeId,
      },
    ) as Map<String, dynamic>;

    final rawItems = data['data'];
    final items = rawItems is List
        ? rawItems
              .whereType<Map>()
              .map(
                (item) => AppMessage.fromJson(Map<String, dynamic>.from(item)),
              )
              .toList()
        : <AppMessage>[];
    final meta = data['meta'] is Map
        ? Map<String, dynamic>.from(data['meta'] as Map)
        : const <String, dynamic>{};

    return MessagePage(
      items: items,
      hasMore: meta['has_more'] == true,
      nextBeforeId: (meta['next_before_id'] as num?)?.toInt(),
    );
  }

  Future<AppMessage> sendText(
    int conversationId,
    String body, {
    int? replyToId,
  }) async {
    final data = await _client.post(
      '/conversations/$conversationId/messages',
      data: {
        'type': 'text',
        'body': body,
        if (replyToId != null) 'reply_to_id': replyToId,
      },
    ) as Map<String, dynamic>;
    return AppMessage.fromJson(_dataMap(data));
  }

  Future<AppMessage> sendImage(
    int conversationId,
    String filePath, {
    int? replyToId,
  }) async {
    final formData = FormData.fromMap({
      'type': 'image',
      'image': await MultipartFile.fromFile(filePath),
      if (replyToId != null) 'reply_to_id': replyToId,
    });
    final data = await _client.postMultipart(
      '/conversations/$conversationId/messages',
      formData,
    ) as Map<String, dynamic>;
    return AppMessage.fromJson(_dataMap(data));
  }

  Future<AppMessage> sendStoryReply(
    int conversationId,
    int storyId,
    String body,
  ) async {
    final data = await _client.post(
      '/conversations/$conversationId/messages',
      data: {'type': 'story_reply', 'body': body, 'story_id': storyId},
    ) as Map<String, dynamic>;
    return AppMessage.fromJson(_dataMap(data));
  }

  Future<void> markRead(int conversationId, {int? lastReadMessageId}) async {
    await _client.post(
      '/conversations/$conversationId/read',
      data: {
        if (lastReadMessageId != null)
          'last_read_message_id': lastReadMessageId,
      },
    );
  }

  Future<void> deleteMessage(int messageId) async {
    await _client.delete('/messages/$messageId');
  }

  Future<void> addMembers(int conversationId, List<int> userIds) async {
    await _client.post(
      '/conversations/$conversationId/members',
      data: {'user_ids': userIds},
    );
  }

  Future<void> changeMemberRole(
    int conversationId,
    int userId,
    String role,
  ) async {
    await _client.patch(
      '/conversations/$conversationId/members/$userId',
      data: {'role': role},
    );
  }

  Future<void> removeMember(int conversationId, int userId) async {
    await _client.delete('/conversations/$conversationId/members/$userId');
  }

  Map<String, dynamic> _dataMap(Map<String, dynamic> payload) {
    final data = payload['data'];
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    return payload;
  }

  PagedResult<T> _paged<T>(
    Map<String, dynamic> payload,
    T Function(Map<String, dynamic>) parse,
  ) {
    final rawItems = payload['data'];
    final items = rawItems is List
        ? rawItems
              .whereType<Map>()
              .map((item) => parse(Map<String, dynamic>.from(item)))
              .toList()
        : <T>[];
    final meta = payload['meta'] is Map
        ? Map<String, dynamic>.from(payload['meta'] as Map)
        : const <String, dynamic>{};

    return PagedResult<T>(
      items: items,
      currentPage: (meta['current_page'] as num?)?.toInt() ?? 1,
      lastPage: (meta['last_page'] as num?)?.toInt() ?? 1,
      total: (meta['total'] as num?)?.toInt() ?? items.length,
    );
  }
}
