import '../core/network/api_client.dart';
import '../models/public_profile.dart';
import '../models/social_models.dart';

/// Discover, likes, matches, favorites, and blocks.
///
/// Contract notes (verified against backend source):
/// - There is **no unlike endpoint**: `POST /likes` is create-only and
///   idempotent (`201` new, `200` duplicate). Likes are only withdrawn
///   server-side by unmatching or blocking.
/// - List endpoints return Laravel resource pagination
///   (`{data, links, meta{current_page,last_page,total,per_page}}`).
class SocialService {
  SocialService(this._client);

  final ApiClient _client;

  Future<PagedResult<PublicProfileData>> discover({
    int page = 1,
    int perPage = 15,
  }) async {
    final data = await _client.get(
      '/discover',
      queryParameters: {'page': page, 'per_page': perPage},
    ) as Map<String, dynamic>;

    return _paged(data, PublicProfileData.fromJson);
  }

  Future<LikeResult> likeUser(int userId) async {
    final data = await _client.post(
      '/likes',
      data: {'user_id': userId},
    ) as Map<String, dynamic>;

    final rawLike = data['data'];
    final rawMatch = data['match'];

    return LikeResult(
      matched: data['matched'] == true,
      like: rawLike is Map
          ? LikeEntry.fromJson(Map<String, dynamic>.from(rawLike))
          : null,
      match: rawMatch is Map
          ? MatchEntry.fromJson(Map<String, dynamic>.from(rawMatch))
          : null,
    );
  }

  /// Pass on a discovered user so they no longer appear in discover.
  /// Idempotent server-side (`201` new, `200` duplicate).
  Future<void> passUser(int userId) async {
    await _client.post('/passes', data: {'user_id': userId});
  }

  Future<PagedResult<LikeEntry>> sentLikes({
    int page = 1,
    int perPage = 15,
  }) async {
    final data = await _client.get(
      '/likes/sent',
      queryParameters: {'page': page, 'per_page': perPage},
    ) as Map<String, dynamic>;

    return _paged(data, LikeEntry.fromJson);
  }

  Future<PagedResult<LikeEntry>> receivedLikes({
    int page = 1,
    int perPage = 15,
  }) async {
    final data = await _client.get(
      '/likes/received',
      queryParameters: {'page': page, 'per_page': perPage},
    ) as Map<String, dynamic>;

    return _paged(data, LikeEntry.fromJson);
  }

  Future<PagedResult<MatchEntry>> matches({
    int page = 1,
    int perPage = 15,
  }) async {
    final data = await _client.get(
      '/matches',
      queryParameters: {'page': page, 'per_page': perPage},
    ) as Map<String, dynamic>;

    return _paged(data, MatchEntry.fromJson);
  }

  Future<void> unmatch(int matchId) async {
    await _client.delete('/matches/$matchId');
  }

  Future<PagedResult<FavoriteEntry>> favorites({
    int page = 1,
    int perPage = 15,
  }) async {
    final data = await _client.get(
      '/favorites',
      queryParameters: {'page': page, 'per_page': perPage},
    ) as Map<String, dynamic>;

    return _paged(data, FavoriteEntry.fromJson);
  }

  Future<void> addFavorite(int userId) async {
    await _client.post('/favorites', data: {'user_id': userId});
  }

  Future<void> removeFavorite(int userId) async {
    await _client.delete('/favorites/$userId');
  }

  Future<PagedResult<BlockedUserEntry>> blockedUsers({
    int page = 1,
    int perPage = 15,
  }) async {
    final data = await _client.get(
      '/blocked-users',
      queryParameters: {'page': page, 'per_page': perPage},
    ) as Map<String, dynamic>;

    return _paged(data, BlockedUserEntry.fromJson);
  }

  Future<void> blockUser(int userId, {String? reason}) async {
    await _client.post(
      '/blocked-users',
      data: {
        'user_id': userId,
        if (reason != null && reason.isNotEmpty) 'reason': reason,
      },
    );
  }

  Future<void> unblockUser(int userId) async {
    await _client.delete('/blocked-users/$userId');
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
