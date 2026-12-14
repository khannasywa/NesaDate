import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nesadate/core/network/api_client.dart';
import 'package:nesadate/core/network/api_exception.dart';
import 'package:nesadate/core/storage/token_storage.dart';
import 'package:nesadate/services/conversation_service.dart';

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

Map<String, dynamic> messageJson({int id = 31, String? body = 'Halo'}) => {
  'id': id,
  'conversation_id': 7,
  'sender_id': 42,
  'is_mine': false,
  'sender': {'user_id': 42, 'nickname': 'Victim'},
  'type': body == null ? 'image' : 'text',
  'body': body,
  'media_path': body == null ? 'chat/messages/a.jpg' : null,
  'media_url': body == null
      ? 'http://test.invalid/api/messages/$id/media'
      : null,
  'story_id': null,
  'story': null,
  'reply_to_id': null,
  'reply_to': null,
  'edited_at': null,
  'created_at': '2026-01-01T00:00:00.000000Z',
  'updated_at': '2026-01-01T00:00:00.000000Z',
};

Map<String, dynamic> conversationJson() => {
  'id': 7,
  'type': 'direct',
  'name': null,
  'display_name': 'Victim',
  'avatar_path': null,
  'community_id': null,
  'other_user': {
    'user_id': 42,
    'nickname': 'Victim',
    'age': 21,
    'gender_label': 'Boy',
    'campus_id': null,
    'campus': null,
    'interests': [],
  },
  'members': [],
  'role': 'member',
  'is_favorite': true,
  'is_muted': false,
  'last_read_message_id': 30,
  'unread_count': 3,
  'last_message': messageJson(),
  'last_message_at': '2026-01-01T00:00:00.000000Z',
  'created_at': '2026-01-01T00:00:00.000000Z',
  'updated_at': '2026-01-01T00:00:00.000000Z',
};

({ConversationService service, FakeAdapter adapter}) makeSut(
  FakeHandler handler,
) {
  final adapter = FakeAdapter(handler);
  final dio = Dio()..httpClientAdapter = adapter;
  final client = ApiClient(
    tokenStorage: MemoryTokenStorage(),
    dio: dio,
    baseUrl: 'http://test.invalid/api',
  );

  return (service: ConversationService(client), adapter: adapter);
}

void main() {
  group('ConversationService', () {
    test(
      'listConversations parses paginated conversations with last message',
      () async {
        final sut = makeSut(
          (_) => (
            200,
            {
              'data': [conversationJson()],
              'links': {'first': 'x', 'last': 'x', 'prev': null, 'next': null},
              'meta': {
                'current_page': 1,
                'last_page': 2,
                'total': 16,
                'per_page': 15,
              },
            },
          ),
        );

        final result = await sut.service.listConversations(page: 1);

        expect(result.items.single.id, 7);
        expect(result.items.single.title, 'Victim');
        expect(result.items.single.otherUserId, 42);
        expect(result.items.single.unreadCount, 3);
        expect(result.items.single.lastMessage?.body, 'Halo');
        expect(result.hasMore, isTrue);
        expect(sut.adapter.requests.single.path, endsWith('/conversations'));
      },
    );

    test('openDirect POSTs user_id and parses the conversation', () async {
      final sut = makeSut((_) => (201, {'data': conversationJson()}));

      final conversation = await sut.service.openDirect(42);

      expect(conversation.id, 7);
      final request = sut.adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, endsWith('/conversations/direct'));
      expect(request.data, {'user_id': 42});
    });

    test('createGroup POSTs name and member_ids', () async {
      final sut = makeSut((_) => (201, {'data': conversationJson()}));

      await sut.service.createGroup(name: 'Grup', memberIds: [42, 43]);

      final request = sut.adapter.requests.single;
      expect(request.path, endsWith('/conversations/group'));
      expect(request.data, {
        'name': 'Grup',
        'member_ids': [42, 43],
      });
    });

    test('getMessages parses custom cursor meta and sender nickname', () async {
      final sut = makeSut(
        (_) => (
          200,
          {
            'data': [messageJson(id: 30), messageJson()],
            'meta': {'per_page': 30, 'has_more': true, 'next_before_id': 29},
          },
        ),
      );

      final page = await sut.service.getMessages(7, beforeId: 31);

      expect(page.items, hasLength(2));
      expect(page.items.last.senderNickname, 'Victim');
      expect(page.hasMore, isTrue);
      expect(page.nextBeforeId, 29);

      final request = sut.adapter.requests.single;
      expect(request.path, endsWith('/conversations/7/messages'));
      expect(request.queryParameters['before_id'], 31);
    });

    test('sendText POSTs type text with body', () async {
      final sut = makeSut((_) => (201, {'data': messageJson(id: 99)}));

      final sent = await sut.service.sendText(7, 'Halo balik');

      expect(sent.id, 99);
      final request = sut.adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.data, {'type': 'text', 'body': 'Halo balik'});
    });

    test('sendImage builds multipart form data with type and file', () async {
      final sut = makeSut((_) => (201, {'data': messageJson(body: null)}));

      final temp = await Directory.systemTemp.createTemp('chat_test_');
      final file = File('${temp.path}/photo.jpg');
      await file.writeAsString('fake-jpeg-bytes');
      addTearDown(() async {
        // The fake adapter never drains the multipart stream, so on
        // Windows the file handle can briefly outlive the test; retry.
        for (var attempt = 0; attempt < 20; attempt++) {
          try {
            if (await temp.exists()) {
              await temp.delete(recursive: true);
            }
            return;
          } on FileSystemException {
            await Future<void>.delayed(const Duration(milliseconds: 100));
          }
        }
      });

      final sent = await sut.service.sendImage(7, file.path);

      expect(sent.mediaUrl, isNotNull);
      final form = sut.adapter.requests.single.data as FormData;
      expect(form.fields.map((f) => f.key), contains('type'));
      expect(form.fields.firstWhere((f) => f.key == 'type').value, 'image');
      expect(form.files.map((f) => f.key), contains('image'));
    });

    test('sendStoryReply POSTs story_id and body', () async {
      final sut = makeSut((_) => (201, {'data': messageJson()}));

      await sut.service.sendStoryReply(7, 55, 'Keren!');

      expect(sut.adapter.requests.single.data, {
        'type': 'story_reply',
        'body': 'Keren!',
        'story_id': 55,
      });
    });

    test('markRead, member management, and deleteMessage use the right methods and paths', () async {
      final sut = makeSut((_) => (200, {'message': 'ok'}));

      await sut.service.markRead(7, lastReadMessageId: 31);
      await sut.service.addMembers(7, [42]);
      await sut.service.changeMemberRole(7, 42, 'admin');
      await sut.service.removeMember(7, 42);
      await sut.service.deleteMessage(31);

      final requests = sut.adapter.requests;
      expect(requests[0].method, 'POST');
      expect(requests[0].path, endsWith('/conversations/7/read'));
      expect(requests[0].data, {'last_read_message_id': 31});
      expect(requests[1].method, 'POST');
      expect(requests[1].path, endsWith('/conversations/7/members'));
      expect(requests[1].data, {
        'user_ids': [42],
      });
      expect(requests[2].method, 'PATCH');
      expect(requests[2].path, endsWith('/conversations/7/members/42'));
      expect(requests[2].data, {'role': 'admin'});
      expect(requests[3].method, 'DELETE');
      expect(requests[3].path, endsWith('/conversations/7/members/42'));
      expect(requests[4].method, 'DELETE');
      expect(requests[4].path, endsWith('/messages/31'));
    });

    test('network failure on list surfaces as ApiException status 0', () async {
      final sut = makeSut((options) {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      });

      await expectLater(
        sut.service.listConversations(),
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
