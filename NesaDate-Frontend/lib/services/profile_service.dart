import '../core/network/api_client.dart';
import '../models/profile_data.dart';

/// Profile, interests, campuses, and onboarding endpoints.
///
/// All payloads follow the backend contracts exactly:
/// - `PATCH /profile`: only supported fields may be sent (see
///   `UpdateProfileRequest`); `avatar_path` is not sent by the app because
///   no avatar upload endpoint exists.
/// - `PUT /profile/interests`: `{interests: [<ids>]}`.
/// - Reference lists are standard paginated resource collections.
class ProfileService {
  ProfileService(this._client);

  final ApiClient _client;

  Future<ProfileData> fetchProfile() async {
    final data = await _client.get('/profile') as Map<String, dynamic>;
    return ProfileData.fromJson(_dataMap(data));
  }

  Future<ProfileData> updateProfile(Map<String, dynamic> payload) async {
    final data =
        await _client.patch('/profile', data: payload) as Map<String, dynamic>;
    return ProfileData.fromJson(_dataMap(data));
  }

  Future<ProfileData> updateInterests(List<int> interestIds) async {
    final data = await _client.put(
      '/profile/interests',
      data: {'interests': interestIds},
    ) as Map<String, dynamic>;
    return ProfileData.fromJson(_dataMap(data));
  }

  Future<ProfileData> completeOnboarding() async {
    final data =
        await _client.post('/onboarding/complete') as Map<String, dynamic>;
    return ProfileData.fromJson(_dataMap(data));
  }

  Future<List<CampusRef>> getCampuses() async {
    final data = await _client.get(
      '/campuses',
      queryParameters: {'per_page': 50},
    ) as Map<String, dynamic>;
    return _listFromEnvelope(data).map(CampusRef.fromJson).toList();
  }

  Future<List<InterestRef>> getInterests() async {
    final data = await _client.get(
      '/interests',
      queryParameters: {'per_page': 50},
    ) as Map<String, dynamic>;
    return _listFromEnvelope(data).map(InterestRef.fromJson).toList();
  }

  Map<String, dynamic> _dataMap(Map<String, dynamic> payload) {
    final data = payload['data'];
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    return payload;
  }

  List<Map<String, dynamic>> _listFromEnvelope(Map<String, dynamic> payload) {
    final data = payload['data'];
    if (data is List) {
      return data
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }
    return const [];
  }
}
