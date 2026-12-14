import '../core/network/api_client.dart';
import '../models/app_community.dart';
import '../models/social_models.dart';

/// Communities: CRUD, membership (join/leave/approve/reject/ban/unban/
/// role/transfer), posts, and reactions. Permission failures surface as
/// [ApiException] from `ApiClient` (403/404/422) — the UI shows them
/// instead of pretending success.
class CommunityService {
  CommunityService(this._client);

  final ApiClient _client;

  Future<PagedResult<AppCommunity>> list({
    int page = 1,
    int perPage = 20,
  }) async {
    final data = await _client.get(
      '/communities',
      queryParameters: {'page': page, 'per_page': perPage},
    ) as Map<String, dynamic>;
    return _paged(data, AppCommunity.fromJson);
  }

  Future<AppCommunity> create({
    required String name,
    required String username,
    required String category,
    String? description,
    String privacy = 'public',
  }) async {
    final data = await _client.post(
      '/communities',
      data: {
        'name': name,
        'username': username,
        'category': category,
        'privacy': privacy,
        if (description != null && description.isNotEmpty)
          'description': description,
      },
    ) as Map<String, dynamic>;
    return AppCommunity.fromJson(_dataMap(data));
  }

  Future<AppCommunity> get(int communityId) async {
    final data =
        await _client.get('/communities/$communityId') as Map<String, dynamic>;
    return AppCommunity.fromJson(_dataMap(data));
  }

  Future<void> delete(int communityId) async {
    await _client.delete('/communities/$communityId');
  }

  /// Join a community. Returns `active` for public communities and
  /// `pending` for private ones (awaiting owner/admin approval).
  Future<String> join(int communityId) async {
    final data = await _client.post(
      '/communities/$communityId/join',
    ) as Map<String, dynamic>;
    return data['status']?.toString() ?? 'active';
  }

  Future<void> leave(int communityId) async {
    await _client.delete('/communities/$communityId/leave');
  }

  Future<List<AppCommunityMember>> members(int communityId) async {
    final data = await _client.get(
      '/communities/$communityId/members',
    ) as Map<String, dynamic>;
    final raw = data['data'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map(
          (item) =>
              AppCommunityMember.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }

  Future<void> approveMember(int communityId, int userId) =>
      _client.post('/communities/$communityId/members/$userId/approve');

  Future<void> rejectMember(int communityId, int userId) =>
      _client.post('/communities/$communityId/members/$userId/reject');

  Future<void> banMember(int communityId, int userId) =>
      _client.post('/communities/$communityId/members/$userId/ban');

  Future<void> unbanMember(int communityId, int userId) =>
      _client.post('/communities/$communityId/members/$userId/unban');

  Future<void> changeMemberRole(int communityId, int userId, String role) =>
      _client.patch(
        '/communities/$communityId/members/$userId',
        data: {'role': role},
      );

  Future<void> transferOwner(int communityId, int userId) => _client.post(
    '/communities/$communityId/transfer-owner',
    data: {'user_id': userId},
  );

  Future<PagedResult<AppCommunityPost>> posts(
    int communityId, {
    int page = 1,
  }) async {
    final data = await _client.get(
      '/communities/$communityId/posts',
      queryParameters: {'page': page},
    ) as Map<String, dynamic>;
    return _paged(data, AppCommunityPost.fromJson);
  }

  Future<AppCommunityPost> createPost(
    int communityId, {
    required String title,
    required String body,
    String? category,
  }) async {
    final data = await _client.post(
      '/communities/$communityId/posts',
      data: {
        'title': title,
        'body': body,
        if (category != null && category.isNotEmpty) 'category': category,
      },
    ) as Map<String, dynamic>;
    return AppCommunityPost.fromJson(_dataMap(data));
  }

  Future<void> deletePost(int postId) async {
    await _client.delete('/community-posts/$postId');
  }

  /// One reaction per user server-side (reacting again replaces it).
  Future<void> react(int postId, String reaction) => _client.post(
    '/community-posts/$postId/reactions',
    data: {'reaction': reaction},
  );

  Future<void> unreact(int postId) async {
    await _client.delete('/community-posts/$postId/reactions');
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
