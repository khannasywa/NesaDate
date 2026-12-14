import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nesadate/core/network/api_client.dart';
import 'package:nesadate/core/storage/token_storage.dart';
import 'package:nesadate/services/story_service.dart';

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

Map<String, dynamic> storyJson({int id = 5}) => {
  'id': id,
  'user_id': 42,
  'user': {
    'user_id': 42,
    'nickname': 'Naila',
    'age': 20,
    'gender_label': 'Girl',
    'campus_id': null,
    'campus': null,
    'interests': [],
  },
  'media_path': 'stories/42/a.jpg',
  'media_url': 'http://test.invalid/api/stories/$id/media',
  'media_type': 'image',
  'caption': 'Halo',
  'duration_seconds': 5,
  'visibility': 'public',
  'views_count': 3,
  'likes_count': 2,
  'is_viewed': false,
  'is_liked': true,
  'expires_at': '2026-01-02T00:00:00.000000Z',
};

({StoryService service, FakeAdapter adapter}) makeSut(FakeHandler handler) {
  final adapter = FakeAdapter(handler);
  final dio = Dio()..httpClientAdapter = adapter;
  final client = ApiClient(
    tokenStorage: MemoryTokenStorage(),
    dio: dio,
    baseUrl: 'http://test.invalid/api',
  );
  return (service: StoryService(client), adapter: adapter);
}

void main() {
  group('StoryService', () {
    test('feed parses stories with authenticated media urls', () async {
      final sut = makeSut(
        (_) => (
          200,
          {
            'data': [storyJson()],
            'links': {'first': 'x', 'last': 'x', 'prev': null, 'next': null},
            'meta': {'current_page': 1, 'last_page': 1, 'total': 1},
          },
        ),
      );

      final result = await sut.service.feed();

      expect(result.items.single.ownerNickname, 'Naila');
      expect(result.items.single.isLiked, isTrue);
      expect(result.items.single.mediaUrl, contains('/stories/5/media'));
      expect(sut.adapter.requests.single.path, endsWith('/stories/feed'));
    });

    test('createStory sends multipart media and visibility', () async {
      final sut = makeSut((_) => (201, {'data': storyJson(id: 9)}));

      final temp = await Directory.systemTemp.createTemp('story_test_');
      final file = File('${temp.path}/story.jpg');
      await file.writeAsString('fake-jpeg-bytes');
      addTearDown(() async {
        for (var attempt = 0; attempt < 20; attempt++) {
          try {
            if (await temp.exists()) await temp.delete(recursive: true);
            return;
          } on FileSystemException {
            await Future<void>.delayed(const Duration(milliseconds: 100));
          }
        }
      });

      final created = await sut.service.createStory(file.path, caption: 'Hai');

      expect(created.id, 9);
      final form = sut.adapter.requests.single.data as FormData;
      expect(form.files.map((f) => f.key), contains('media'));
      expect(form.fields.map((f) => f.key), contains('visibility'));
      expect(form.fields.firstWhere((f) => f.key == 'caption').value, 'Hai');
    });

    test('recordView, like, unlike, delete hit the right paths', () async {
      final sut = makeSut(
        (options) => options.method == 'DELETE'
            ? (200, {'message': 'ok'})
            : (
                200,
                {
                  'message': 'ok',
                  'liked': true,
                  'likes_count': 7,
                  'views_count': 4,
                  'viewed': true,
                },
              ),
      );

      await sut.service.recordView(5);
      final likes = await sut.service.likeStory(5);
      await sut.service.unlikeStory(5);
      await sut.service.deleteStory(5);

      expect(likes, 7);
      final requests = sut.adapter.requests;
      expect(requests[0].method, 'POST');
      expect(requests[0].path, endsWith('/stories/5/views'));
      expect(requests[1].method, 'POST');
      expect(requests[1].path, endsWith('/stories/5/likes'));
      expect(requests[2].method, 'DELETE');
      expect(requests[2].path, endsWith('/stories/5/likes'));
      expect(requests[3].method, 'DELETE');
      expect(requests[3].path, endsWith('/stories/5'));
    });

    test('viewers parses privacy-safe public profiles for the owner', () async {
      final sut = makeSut(
        (_) => (
          200,
          {
            'data': [
              {
                'user_id': 42,
                'nickname': 'Naila',
                'age': 20,
                'gender_label': 'Girl',
                'campus_id': null,
                'campus': null,
                'interests': [],
              },
            ],
            'links': {'first': 'x', 'last': 'x', 'prev': null, 'next': null},
            'meta': {'current_page': 1, 'last_page': 1, 'total': 1},
          },
        ),
      );

      final viewers = await sut.service.viewers(5);

      expect(viewers.items.single.nickname, 'Naila');
      expect(sut.adapter.requests.single.path, endsWith('/stories/5/views'));
      expect(sut.adapter.requests.single.method, 'GET');
    });
  });
}
