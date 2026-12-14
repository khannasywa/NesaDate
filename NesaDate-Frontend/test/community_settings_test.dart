import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nesadate/core/network/api_client.dart';
import 'package:nesadate/core/network/api_exception.dart';
import 'package:nesadate/core/storage/token_storage.dart';
import 'package:nesadate/services/community_service.dart';
import 'package:nesadate/services/settings_service.dart';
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

ApiClient makeClient(FakeAdapter adapter) => ApiClient(
  tokenStorage: MemoryTokenStorage(),
  dio: Dio()..httpClientAdapter = adapter,
  baseUrl: 'http://test.invalid/api',
);

Map<String, dynamic> communityJson() => {
  'id': 3,
  'name': 'Stopia',
  'slug': 'stopia',
  'username': 'stopia.unesa',
  'category': 'Regional',
  'description': 'Jabodetabek',
  'logo_path': null,
  'cover_path': null,
  'privacy': 'public',
  'owner_id': 9,
  'is_verified': false,
  'conversation': {'id': 77},
  'created_at': '2026-01-01T00:00:00.000000Z',
  'updated_at': '2026-01-01T00:00:00.000000Z',
  'deleted_at': null,
};

void main() {
  group('CommunityService', () {
    test('list parses communities with conversation id', () async {
      final adapter = FakeAdapter(
        (_) => (
          200,
          {
            'data': [communityJson()],
            'links': {'first': 'x', 'last': 'x', 'prev': null, 'next': null},
            'meta': {'current_page': 1, 'last_page': 1, 'total': 1},
          },
        ),
      );
      final service = CommunityService(makeClient(adapter));

      final result = await service.list();

      expect(result.items.single.id, 3);
      expect(result.items.single.username, 'stopia.unesa');
      expect(result.items.single.conversationId, 77);
      expect(adapter.requests.single.path, endsWith('/communities'));
    });

    test('join returns pending for private communities', () async {
      final adapter = FakeAdapter(
        (_) => (
          200,
          {'message': 'Permintaan bergabung dikirim.', 'status': 'pending'},
        ),
      );
      final service = CommunityService(makeClient(adapter));

      final status = await service.join(3);

      expect(status, 'pending');
      expect(adapter.requests.single.method, 'POST');
      expect(adapter.requests.single.path, endsWith('/communities/3/join'));
    });

    test('member management and reactions use contract paths', () async {
      final adapter = FakeAdapter((_) => (200, {'data': []}));
      final service = CommunityService(makeClient(adapter));

      await service.approveMember(3, 42);
      await service.rejectMember(3, 42);
      await service.banMember(3, 42);
      await service.unbanMember(3, 42);
      await service.changeMemberRole(3, 42, 'moderator');
      await service.transferOwner(3, 42);
      await service.react(11, '❤️');
      await service.unreact(11);
      await service.leave(3);

      final requests = adapter.requests;
      expect(requests[0].path, endsWith('/communities/3/members/42/approve'));
      expect(requests[1].path, endsWith('/communities/3/members/42/reject'));
      expect(requests[2].path, endsWith('/communities/3/members/42/ban'));
      expect(requests[3].path, endsWith('/communities/3/members/42/unban'));
      expect(requests[4].method, 'PATCH');
      expect(requests[4].data, {'role': 'moderator'});
      expect(requests[5].path, endsWith('/communities/3/transfer-owner'));
      expect(requests[5].data, {'user_id': 42});
      expect(requests[6].path, endsWith('/community-posts/11/reactions'));
      expect(requests[6].data, {'reaction': '❤️'});
      expect(requests[7].method, 'DELETE');
      expect(requests[7].path, endsWith('/community-posts/11/reactions'));
      expect(requests[8].method, 'DELETE');
      expect(requests[8].path, endsWith('/communities/3/leave'));
    });

    test(
      'posts parse author nickname and createPost posts title/body',
      () async {
        final adapter = FakeAdapter(
          (options) => options.method == 'POST'
              ? (
                  201,
                  {
                    'message': 'Post dibuat.',
                    'data': {
                      'id': 11,
                      'community_id': 3,
                      'author_id': 9,
                      'category': null,
                      'title': 'Halo',
                      'body': 'Isi',
                      'media_path': null,
                      'is_pinned': false,
                      'published_at': '2026-01-01T00:00:00.000000Z',
                      'author': {
                        'id': 9,
                        'name': 'Admin',
                        'profile': {'nickname': 'AdminStopia'},
                      },
                      'created_at': '2026-01-01T00:00:00.000000Z',
                      'updated_at': '2026-01-01T00:00:00.000000Z',
                      'deleted_at': null,
                    },
                  },
                )
              : (
                  200,
                  {
                    'data': [],
                    'links': {
                      'first': 'x',
                      'last': 'x',
                      'prev': null,
                      'next': null,
                    },
                    'meta': {'current_page': 1, 'last_page': 1, 'total': 0},
                  },
                ),
        );
        final service = CommunityService(makeClient(adapter));

        final created = await service.createPost(3, title: 'Halo', body: 'Isi');

        expect(created.authorNickname, 'AdminStopia');
        expect(adapter.requests.single.data, {'title': 'Halo', 'body': 'Isi'});
      },
    );
  });

  group('SettingsService', () {
    test('fetch and update map the settings row', () async {
      final adapter = FakeAdapter(
        (options) => options.method == 'PATCH'
            ? (
                200,
                {
                  'message': 'Pengaturan diperbarui.',
                  'data': {
                    'profile_visibility': 'campus',
                    'show_age': false,
                    'allow_messages': 'matches',
                    'notify_likes': true,
                  },
                },
              )
            : (
                200,
                {
                  'data': {
                    'profile_visibility': 'public',
                    'show_age': true,
                    'allow_messages': 'everyone',
                    'notify_likes': true,
                  },
                },
              ),
      );
      final service = SettingsService(makeClient(adapter));

      final fetched = await service.fetch();
      final updated = await service.update({'profile_visibility': 'campus'});

      expect(fetched.profileVisibility, 'public');
      expect(updated.profileVisibility, 'campus');
      expect(updated.showAge, isFalse);
      expect(adapter.requests.first.path, endsWith('/settings'));
      expect(adapter.requests.last.method, 'PATCH');
      expect(adapter.requests.last.data, {'profile_visibility': 'campus'});
    });
  });

  group('SocialService pass', () {
    test('passUser POSTs to /passes with user_id', () async {
      final adapter = FakeAdapter((_) => (201, {'message': 'Pass berhasil.'}));
      final service = SocialService(makeClient(adapter));

      await service.passUser(42);

      expect(adapter.requests.single.method, 'POST');
      expect(adapter.requests.single.path, endsWith('/passes'));
      expect(adapter.requests.single.data, {'user_id': 42});
    });

    test('403 from pass surfaces as ApiException', () async {
      final adapter = FakeAdapter(
        (_) => (403, {'message': 'Interaksi tidak diizinkan.'}),
      );
      final service = SocialService(makeClient(adapter));

      await expectLater(
        service.passUser(42),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 403),
        ),
      );
    });
  });
}
