import '../core/network/api_client.dart';
import '../models/app_settings.dart';

/// `GET|PATCH /settings` for the signed-in user only (the backend always
/// resolves the row from the token; no user id is ever sent).
class SettingsService {
  SettingsService(this._client);

  final ApiClient _client;

  Future<AppSettings> fetch() async {
    final data = await _client.get('/settings') as Map<String, dynamic>;
    return AppSettings.fromJson(_dataMap(data));
  }

  Future<AppSettings> update(Map<String, dynamic> payload) async {
    final data =
        await _client.patch('/settings', data: payload) as Map<String, dynamic>;
    return AppSettings.fromJson(_dataMap(data));
  }

  Map<String, dynamic> _dataMap(Map<String, dynamic> payload) {
    final data = payload['data'];
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    return payload;
  }
}
