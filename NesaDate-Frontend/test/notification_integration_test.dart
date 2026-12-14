import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nesadate/core/network/api_client.dart';
import 'package:nesadate/core/network/api_exception.dart';
import 'package:nesadate/core/storage/token_storage.dart';
import 'package:nesadate/services/notification_service.dart';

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

Map<String, dynamic> notificationJson({int id = 5, bool read = false}) => {
  'id': id,
  'user_id': 9,
  'actor_id': 42,
  'type': 'like',
  'title': 'Like diterima',
  'body': 'Victim menyukai kamu.',
  'data': {'from_user_id': 42},
  'read_at': read ? '2026-01-02T00:00:00.000000Z' : null,
  'actor': {
    'id': 42,
    'name': 'Victim',
    'profile': {
      'user_id': 42,
      'nickname': 'Victim',
      'age': 21,
      'gender': 'male',
      'gender_label': 'Boy',
      'campus_id': null,
      'campus': null,
      'faculty': null,
      'study_program': null,
      'enrollment_year': null,
      'avatar_path': null,
      'bio': null,
      'city': 'Surabaya',
      'province': 'Jawa Timur',
      'interests': [],
    },
  },
  'created_at': '2026-01-01T00:00:00.000000Z',
  'updated_at': '2026-01-01T00:00:00.000000Z',
};

({NotificationService service, FakeAdapter adapter}) makeSut(
  FakeHandler handler,
) {
  final adapter = FakeAdapter(handler);
  final dio = Dio()..httpClientAdapter = adapter;
  final client = ApiClient(
    tokenStorage: MemoryTokenStorage(),
    dio: dio,
    baseUrl: 'http://test.invalid/api',
  );

  return (service: NotificationService(client), adapter: adapter);
}

void main() {
  group('NotificationService', () {
    test(
      'list parses paginated notifications with actor profile and unread state',
      () async {
        final sut = makeSut(
          (_) => (
            200,
            {
              'data': [notificationJson(), notificationJson(id: 6, read: true)],
              'links': {'first': 'x', 'last': 'x', 'prev': null, 'next': 'x'},
              'meta': {
                'current_page': 1,
                'last_page': 4,
                'total': 61,
                'per_page': 20,
              },
            },
          ),
        );

        final result = await sut.service.list(page: 1);

        expect(result.items, hasLength(2));
        expect(result.items.first.title, 'Like diterima');
        expect(result.items.first.body, 'Victim menyukai kamu.');
        expect(result.items.first.isUnread, isTrue);
        expect(result.items.last.isUnread, isFalse);
        expect(result.items.first.actorName, 'Victim');
        expect(result.items.first.actorProfile?.nickname, 'Victim');
        expect(result.currentPage, 1);
        expect(result.lastPage, 4);
        expect(result.total, 61);
        expect(result.hasMore, isTrue);

        final request = sut.adapter.requests.single;
        expect(request.method, 'GET');
        expect(request.path, endsWith('/notifications'));
        expect(request.queryParameters['page'], 1);
      },
    );

    test('unreadCount parses the count payload', () async {
      final sut = makeSut((_) => (200, {'unread_count': 17}));

      expect(await sut.service.unreadCount(), 17);
      expect(
        sut.adapter.requests.single.path,
        endsWith('/notifications/unread-count'),
      );
    });

    test('markRead POSTs to the notification read endpoint and parses the updated item', () async {
      final sut = makeSut(
        (_) =>
            (200, {'message': 'Dibaca.', 'data': notificationJson(read: true)}),
      );

      final updated = await sut.service.markRead(5);

      expect(updated.isUnread, isFalse);
      expect(updated.readAt, isNotNull);
      final request = sut.adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, endsWith('/notifications/5/read'));
    });

    test('markRead on another user\'s notification surfaces 403', () async {
      final sut = makeSut((_) => (403, {'message': 'Forbidden.'}));

      await expectLater(
        sut.service.markRead(5),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 403),
        ),
      );
    });

    test('readAll POSTs to the read-all endpoint', () async {
      final sut = makeSut((_) => (200, {'message': 'Semua dibaca.'}));

      await sut.service.readAll();

      final request = sut.adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, endsWith('/notifications/read-all'));
    });

    test(
      'deleteNotification sends DELETE to the notification endpoint',
      () async {
        final sut = makeSut((_) => (200, {'message': 'Dihapus.'}));

        await sut.service.deleteNotification(5);

        final request = sut.adapter.requests.single;
        expect(request.method, 'DELETE');
        expect(request.path, endsWith('/notifications/5'));
      },
    );

    test('network failure on list surfaces as ApiException status 0', () async {
      final sut = makeSut((options) {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      });

      await expectLater(
        sut.service.list(),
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
}
