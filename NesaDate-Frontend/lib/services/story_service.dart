import 'package:dio/dio.dart';

import '../core/network/api_client.dart';
import '../models/app_story.dart';
import '../models/public_profile.dart';
import '../models/social_models.dart';

/// Stories: feed, upload (multipart), detail, views, likes, delete, and
/// the owner-only viewers list. Media bytes are fetched from the
/// authenticated media endpoints with the Bearer header (see
/// [mediaHeaders]); `media_url` values are never public storage URLs.
class StoryService {
  StoryService(this._client);

  final ApiClient _client;

  Future<Map<String, String>?> mediaHeaders() async {
    final token = await _client.tokenStorage.readToken();
    if (token == null || token.isEmpty) return null;
    return {'Authorization': 'Bearer $token'};
  }

  Future<PagedResult<AppStory>> feed({int page = 1, int perPage = 15}) async {
    final data = await _client.get(
          '/stories/feed',
          queryParameters: {'page': page, 'per_page': perPage},
        )
        as Map<String, dynamic>;

    return _paged(data, AppStory.fromJson);
  }

  Future<AppStory> createStory(
    String filePath, {
    String? caption,
    int? durationSeconds,
    String visibility = 'public',
  }) async {
    final formData = FormData.fromMap({
      'media': await MultipartFile.fromFile(filePath),
      'visibility': visibility,
      if (caption != null && caption.isNotEmpty) 'caption': caption,
      if (durationSeconds != null) 'duration_seconds': durationSeconds,
    });

    final data = await _client.postMultipart('/stories', formData)
        as Map<String, dynamic>;
    return AppStory.fromJson(_dataMap(data));
  }

  Future<AppStory> getStory(int storyId) async {
    final data = await _client.get('/stories/$storyId') as Map<String, dynamic>;
    return AppStory.fromJson(_dataMap(data));
  }

  Future<void> recordView(int storyId) async {
    await _client.post('/stories/$storyId/views');
  }

  /// Returns the resulting like count (creation is idempotent server-side).
  Future<int> likeStory(int storyId) async {
    final data = await _client.post('/stories/$storyId/likes')
        as Map<String, dynamic>;
    return (data['likes_count'] as num?)?.toInt() ?? 0;
  }

  Future<int> unlikeStory(int storyId) async {
    final data = await _client.delete('/stories/$storyId/likes')
        as Map<String, dynamic>;
    return (data['likes_count'] as num?)?.toInt() ?? 0;
  }

  Future<void> deleteStory(int storyId) async {
    await _client.delete('/stories/$storyId');
  }

  /// Owner-only list of viewers (public profiles, no account fields).
  Future<PagedResult<PublicProfileData>> viewers(
    int storyId, {
    int page = 1,
    int perPage = 15,
  }) async {
    final data = await _client.get(
          '/stories/$storyId/views',
          queryParameters: {'page': page, 'per_page': perPage},
        )
        as Map<String, dynamic>;

    return _paged(data, PublicProfileData.fromJson);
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
