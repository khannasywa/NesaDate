import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nesadate/core/network/api_client.dart';
import 'package:nesadate/core/network/api_exception.dart';
import 'package:nesadate/core/storage/token_storage.dart';
import 'package:nesadate/main.dart';
import 'package:nesadate/services/profile_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef FakeHandler = (int, Map<String, dynamic>) Function(
  RequestOptions options,
);

class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.handler);

  final FakeHandler handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final (statusCode, body) = handler(options);

    return ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> profileJson() => {
  'user_id': 9,
  'nickname': 'Nesa Server',
  'age': 21,
  'gender': 'male',
  'gender_label': 'Boy',
  'connection_preference': 'everyone',
  'connection_preference_label': 'Both',
  'campus_id': 3,
  'campus': {'id': 3, 'name': 'UNESA Ketintang', 'slug': 'unesa-1'},
  'interests': [
    {'id': 1, 'name': 'Musik', 'slug': 'musik'},
    {'id': 2, 'name': 'Olahraga', 'slug': 'olahraga'},
  ],
  'faculty': 'Teknik',
  'study_program': 'Informatika',
  'enrollment_year': 2024,
  'avatar_path': null,
  'bio': null,
  'city': null,
  'province': null,
  'is_discoverable': true,
  'profile_completed_at': '2026-01-02T00:00:00.000000Z',
};

({ProfileService service, MemoryTokenStorage storage, FakeAdapter adapter})
makeSut(FakeHandler handler) {
  final storage = MemoryTokenStorage();
  final adapter = FakeAdapter(handler);
  final dio = Dio()..httpClientAdapter = adapter;
  final client = ApiClient(
    tokenStorage: storage,
    dio: dio,
    baseUrl: 'http://test.invalid/api',
  );

  return (service: ProfileService(client), storage: storage, adapter: adapter);
}

void main() {
  group('ProfileService', () {
    test(
      'updateProfile sends the exact payload and parses ProfileData',
      () async {
        final sut = makeSut((_) => (200, {'data': profileJson()}));

        final profile = await sut.service.updateProfile({
          'nickname': 'Nesa Server',
          'age': 21,
          'gender': 'male',
          'connection_preference': 'everyone',
        });

        final sent = sut.adapter.requests.single.data as Map<String, dynamic>;
        expect(sent, {
          'nickname': 'Nesa Server',
          'age': 21,
          'gender': 'male',
          'connection_preference': 'everyone',
        });

        expect(profile.nickname, 'Nesa Server');
        expect(profile.age, 21);
        expect(profile.gender, 'male');
        expect(profile.connectionPreference, 'everyone');
        expect(profile.campusId, 3);
        expect(profile.campusName, 'UNESA Ketintang');
        expect(profile.interests.map((i) => i.name), ['Musik', 'Olahraga']);
        expect(profile.profileCompletedAt, isNotNull);
      },
    );

    test('fetchProfile parses the profile envelope', () async {
      final sut = makeSut((_) => (200, {'data': profileJson()}));

      final profile = await sut.service.fetchProfile();

      expect(profile.userId, 9);
      expect(profile.faculty, 'Teknik');
      expect(profile.enrollmentYear, 2024);
    });

    test('updateInterests PUTs ids and parses the returned profile', () async {
      final sut = makeSut((_) => (200, {'data': profileJson()}));

      final profile = await sut.service.updateInterests([1, 2]);

      final request = sut.adapter.requests.single;
      expect(request.method, 'PUT');
      expect(request.path, endsWith('/profile/interests'));
      expect(request.data, {
        'interests': [1, 2],
      });
      expect(profile.interests.map((i) => i.id), [1, 2]);
    });

    test(
      'completeOnboarding POSTs with no body and parses the profile',
      () async {
        final sut = makeSut((_) => (200, {'data': profileJson()}));

        final profile = await sut.service.completeOnboarding();

        final request = sut.adapter.requests.single;
        expect(request.method, 'POST');
        expect(request.path, endsWith('/onboarding/complete'));
        expect(profile.profileCompletedAt, isNotNull);
      },
    );

    test(
      'getCampuses and getInterests parse paginated reference lists',
      () async {
        final sut = makeSut((options) {
          if (options.path.endsWith('/campuses')) {
            return (
              200,
              {
                'data': [
                  {
                    'id': 3,
                    'name': 'UNESA Ketintang',
                    'slug': 'unesa-1',
                    'city': 'Surabaya',
                  },
                ],
              },
            );
          }
          return (
            200,
            {
              'data': [
                {'id': 1, 'name': 'Musik', 'slug': 'musik', 'sort_order': 1},
              ],
            },
          );
        });

        final campuses = await sut.service.getCampuses();
        final interests = await sut.service.getInterests();

        expect(campuses.single.id, 3);
        expect(campuses.single.name, 'UNESA Ketintang');
        expect(interests.single.id, 1);
        expect(interests.single.name, 'Musik');
      },
    );

    test(
      'validation failure surfaces field errors as ApiException 422',
      () async {
        final sut = makeSut(
          (_) => (
            422,
            {
              'message': 'Validasi gagal.',
              'errors': {
                'age': ['The age field must be between 1 and 120.'],
              },
            },
          ),
        );

        await expectLater(
          sut.service.updateProfile({'age': 0}),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 422)
                .having(
                  (e) => e.fieldErrors['age'],
                  'fieldErrors[age]',
                  isNotEmpty,
                ),
          ),
        );
      },
    );

    test(
      'completeOnboarding surfaces incomplete-profile field errors (422)',
      () async {
        final sut = makeSut(
          (_) => (
            422,
            {
              'message': 'Validasi gagal.',
              'errors': {
                'campus_id': [
                  'Lengkapi campus id sebelum menyelesaikan onboarding.',
                ],
                'interests': [
                  'Pilih minimal 2 interests sebelum menyelesaikan onboarding.',
                ],
              },
            },
          ),
        );

        await expectLater(
          sut.service.completeOnboarding(),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 422)
                .having((e) => e.fieldErrors.keys, 'fieldErrors.keys', [
                  'campus_id',
                  'interests',
                ]),
          ),
        );
      },
    );

    test('network failure raises ApiException with status 0 (local data is caller-kept)', () async {
      final sut = makeSut((options) {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      });

      await expectLater(
        sut.service.fetchProfile(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.isNetworkError,
            'isNetworkError',
            isTrue,
          ),
        ),
      );
    });
  });

  group('AppState server profile sync', () {
    test('applyProfileData maps server values to local display conventions and persists them', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      await AppState.clearLocalProfile();

      await AppState.applyProfileData(
        // ignore: avoid_dynamic_calls
        (await makeSut((_) => (200, {'data': profileJson()})).service
            .fetchProfile()),
      );

      expect(AppState.nickname, 'Nesa Server');
      expect(AppState.age, '21');
      expect(AppState.gender, 'Boy');
      expect(AppState.connectionPreference, 'Both');
      expect(AppState.campus, 'UNESA Ketintang');
      expect(AppState.campusId, 3);
      expect(AppState.faculty, 'Teknik');
      expect(AppState.program, 'Informatika');
      expect(AppState.year, '2024');
      expect(AppState.interests, ['Musik', 'Olahraga']);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('profile_nickname'), 'Nesa Server');
      expect(prefs.getInt('profile_campus_id'), 3);
    });
  });
}
