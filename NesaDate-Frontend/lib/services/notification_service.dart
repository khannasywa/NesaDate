import '../core/network/api_client.dart';
import '../models/app_notification.dart';
import '../models/social_models.dart';

/// Notification endpoints (`NotificationResource` payloads; the list is a
/// standard Laravel resource paginator fixed at 20 per page).
class NotificationService {
  NotificationService(this._client);

  final ApiClient _client;

  Future<PagedResult<AppNotification>> list({
    int page = 1,
    int perPage = 20,
  }) async {
    final data = await _client.get(
      '/notifications',
      queryParameters: {'page': page, 'per_page': perPage},
    ) as Map<String, dynamic>;

    final rawItems = data['data'];
    final items = rawItems is List
        ? rawItems
              .whereType<Map>()
              .map(
                (item) =>
                    AppNotification.fromJson(Map<String, dynamic>.from(item)),
              )
              .toList()
        : <AppNotification>[];
    final meta = data['meta'] is Map
        ? Map<String, dynamic>.from(data['meta'] as Map)
        : const <String, dynamic>{};

    return PagedResult<AppNotification>(
      items: items,
      currentPage: (meta['current_page'] as num?)?.toInt() ?? page,
      lastPage: (meta['last_page'] as num?)?.toInt() ?? page,
      total: (meta['total'] as num?)?.toInt() ?? items.length,
    );
  }

  Future<int> unreadCount() async {
    final data = await _client.get(
      '/notifications/unread-count',
    ) as Map<String, dynamic>;
    return (data['unread_count'] as num?)?.toInt() ?? 0;
  }

  Future<AppNotification> markRead(int notificationId) async {
    final data = await _client.post(
      '/notifications/$notificationId/read',
    ) as Map<String, dynamic>;
    final raw = data['data'];
    if (raw is Map) {
      return AppNotification.fromJson(Map<String, dynamic>.from(raw));
    }
    return AppNotification(id: notificationId, userId: 0);
  }

  Future<void> readAll() async {
    await _client.post('/notifications/read-all');
  }

  Future<void> deleteNotification(int notificationId) async {
    await _client.delete('/notifications/$notificationId');
  }
}
