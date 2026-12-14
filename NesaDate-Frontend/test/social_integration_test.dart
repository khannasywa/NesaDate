import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nesadate/core/network/api_client.dart';
import 'package:nesadate/core/network/api_exception.dart';
import 'package:nesadate/core/storage/token_storage.dart';
import 'package:nesadate/services/social_service.dart';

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

Map<String, dynamic> publicProfileJson({
  int userId = 42,
  String nickname = 'Victim',
}) => {
  'user_id': userId,
  'nickname': nickname,
  'age': 21,
  'gender': 'male',
  'gender_label': 'Boy',
  'campus_id': 3,
  'campus': {'id': 3, 'name': 'UNESA Ketintang', 'slug': 'unesa-1'},
  'faculty': 'Teknik',
  'study_program': 'Informatika',
  'enrollment_year': 2024,
  'avatar_path': null,
  'bio': 'Halo',
  'city': 'Surabaya',
  'province': 'Jawa Timur',
  'interests': [
    {'id': 1, 'name': 'Musik', 'slug': 'musik'},
  ],
  // Deliberately include account fields a leaky payload might carry:
  // the DTO must drop them by construction (no such fields exist on it).
  'email': 'victim-secret@example.com',
  'role': 'admin',
  'is_active': true,
};

Map<String, dynamic> paged(List<Map<String, dynamic>> items) => {
  'data': items,
  'links': {'first': 'x', 'last': 'x', 'prev': null, 'next': null},
  'meta': {'current_page': 2, 'last_page': 3, 'total': 31, 'per_page': 15},
};

({SocialService service, FakeAdapter adapter}) makeSut(FakeHandler handler) {
  final adapter = FakeAdapter(handler);
  final dio = Dio()..httpClientAdapter = adapter;
  final client = ApiClient(
    tokenStorage: MemoryTokenStorage(),
    dio: dio,
    baseUrl: 'http://test.invalid/api',
  );

  return (service: SocialService(client), adapter: adapter);
}

void main() {
  group('Discover', () {
    test('parses paginated profiles and sends page/per_page query', () async {
      final sut = makeSut((_) => (200, paged([publicProfileJson()])));

      final result = await sut.service.discover(page: 2, perPage: 15);

      expect(result.items.single.userId, 42);
      expect(result.items.single.displayName, 'Victim, 21');
      expect(result.items.single.campusName, 'UNESA Ketintang');
      expect(result.currentPage, 2);
      expect(result.lastPage, 3);
      expect(result.total, 31);
      expect(result.hasMore, isTrue);

      final request = sut.adapter.requests.single;
      expect(request.method, 'GET');
      expect(request.path, endsWith('/discover'));
      expect(request.queryParameters['page'], 2);
      expect(request.queryParameters['per_page'], 15);
    });

    test(
      'hidden profile stub parses as profileHidden with null fields',
      () async {
        final sut = makeSut(
          (_) => (
            200,
            paged([
              {
                'user_id': 5,
                'nickname': null,
                'age': null,
                'gender': null,
                'gender_label': null,
                'campus_id': null,
                'campus': null,
                'faculty': null,
                'study_program': null,
                'enrollment_year': null,
                'avatar_path': null,
                'bio': null,
                'city': null,
                'province': null,
                'interests': [],
                'profile_hidden': true,
              },
            ]),
          ),
        );

        final result = await sut.service.discover();

        expect(result.items.single.profileHidden, isTrue);
        expect(result.items.single.displayName, 'Profil disembunyikan');
      },
    );

    test('discover 429 surfaces as ApiException 429', () async {
      final sut = makeSut((_) => (429, {'message': 'Too Many Attempts.'}));

      await expectLater(
        sut.service.discover(),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 429),
        ),
      );
    });

    test('network failure surfaces as ApiException status 0', () async {
      final sut = makeSut((options) {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      });

      await expectLater(
        sut.service.discover(),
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

  group('Likes and matches', () {
    test('likeUser POSTs user_id and parses matched result', () async {
      final sut = makeSut(
        (_) => (
          201,
          {
            'message': 'Like terkirim dan match tercipta.',
            'matched': true,
            'data': {
              'id': 11,
              'user_id': 42,
              'created_at': '2026-01-01T00:00:00Z',
              'liked_back': true,
              'user': publicProfileJson(),
            },
            'match': {
              'id': 7,
              'status': 'active',
              'matched_at': '2026-01-01T00:00:00Z',
              'other_user': publicProfileJson(),
            },
          },
        ),
      );

      final result = await sut.service.likeUser(42);

      expect(result.matched, isTrue);
      expect(result.like?.user?.nickname, 'Victim');
      expect(result.match?.otherUser?.userId, 42);

      final request = sut.adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, endsWith('/likes'));
      expect(request.data, {'user_id': 42});
    });

    test('receivedLikes parse liked_back', () async {
      final sut = makeSut(
        (_) => (
          200,
          paged([
            {
              'id': 11,
              'user_id': 42,
              'created_at': '2026-01-01T00:00:00Z',
              'liked_back': true,
              'user': publicProfileJson(),
            },
          ]),
        ),
      );

      final result = await sut.service.receivedLikes();

      expect(result.items.single.likedBack, isTrue);
      expect(sut.adapter.requests.single.path, endsWith('/likes/received'));
    });

    test('matches parse and unmatch sends DELETE', () async {
      final sut = makeSut((options) {
        if (options.method == 'GET') {
          return (
            200,
            paged([
              {
                'id': 7,
                'status': 'active',
                'matched_at': '2026-01-01T00:00:00Z',
                'other_user': publicProfileJson(),
              },
            ]),
          );
        }
        return (200, {'message': 'Unmatched.'});
      });

      final result = await sut.service.matches();
      expect(result.items.single.otherUser?.nickname, 'Victim');

      await sut.service.unmatch(7);
      final deleteRequest = sut.adapter.requests.last;
      expect(deleteRequest.method, 'DELETE');
      expect(deleteRequest.path, endsWith('/matches/7'));
    });
  });

  group('Favorites and blocks', () {
    test('addFavorite POSTs and removeFavorite DELETEs', () async {
      final sut = makeSut((_) => (200, {'message': 'ok'}));

      await sut.service.addFavorite(42);
      await sut.service.removeFavorite(42);

      expect(sut.adapter.requests[0].method, 'POST');
      expect(sut.adapter.requests[0].path, endsWith('/favorites'));
      expect(sut.adapter.requests[0].data, {'user_id': 42});
      expect(sut.adapter.requests[1].method, 'DELETE');
      expect(sut.adapter.requests[1].path, endsWith('/favorites/42'));
    });

    test('favorites list parses nested public profile', () async {
      final sut = makeSut(
        (_) => (
          200,
          paged([
            {'id': 5, 'user_id': 42, 'user': publicProfileJson()},
          ]),
        ),
      );

      final result = await sut.service.favorites();

      expect(result.items.single.user?.displayName, 'Victim, 21');
    });

    test(
      'blockedUsers parses the minimal user shape without account fields',
      () async {
        final sut = makeSut(
          (_) => (
            200,
            paged([
              {
                'id': 3,
                'user_id': 42,
                'reason': 'spam',
                'created_at': '2026-01-01T00:00:00Z',
                'user': {
                  'id': 42,
                  'nickname': 'Victim',
                  'avatar_path': null,
                  // Leaky extras a broken payload might carry: must be dropped.
                  'email': 'victim-secret@example.com',
                  'role': 'admin',
                },
              },
            ]),
          ),
        );

        final result = await sut.service.blockedUsers();
        final entry = result.items.single;

        expect(entry.nickname, 'Victim');
        expect(entry.reason, 'spam');
        // The DTO has no email/role fields at all; nothing secret is retained.
        expect(entry.toString(), isNot(contains('victim-secret@example.com')));
      },
    );

    test('blockUser POSTs user_id and unblockUser DELETEs', () async {
      final sut = makeSut((_) => (201, {'message': 'ok'}));

      await sut.service.blockUser(42, reason: 'spam');
      await sut.service.unblockUser(42);

      expect(sut.adapter.requests[0].method, 'POST');
      expect(sut.adapter.requests[0].path, endsWith('/blocked-users'));
      expect(sut.adapter.requests[0].data, {'user_id': 42, 'reason': 'spam'});
      expect(sut.adapter.requests[1].method, 'DELETE');
      expect(sut.adapter.requests[1].path, endsWith('/blocked-users/42'));
    });

    test('403 from block endpoint surfaces as ApiException 403', () async {
      final sut = makeSut(
        (_) => (403, {'message': 'Interaksi tidak diizinkan.'}),
      );

      await expectLater(
        sut.service.addFavorite(42),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 403),
        ),
      );
    });
  });
}
