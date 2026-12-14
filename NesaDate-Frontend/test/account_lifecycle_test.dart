import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nesadate/core/network/api_client.dart';
import 'package:nesadate/core/storage/token_storage.dart';
import 'package:nesadate/services/auth_service.dart';
import 'package:nesadate/services/profile_service.dart';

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

void main() {
  group('AuthService lifecycle', () {
    test('forgotPassword POSTs email to the uniform endpoint', () async {
      final adapter = FakeAdapter(
        (_) => (202, {'message': 'Jika email terdaftar…'}),
      );
      final client = ApiClient(
        tokenStorage: MemoryTokenStorage(),
        dio: Dio()..httpClientAdapter = adapter,
        baseUrl: 'http://test.invalid/api',
      );
      final service = AuthService(client);

      await service.forgotPassword('a@mhs.unesa.ac.id');

      expect(adapter.requests.single.method, 'POST');
      expect(adapter.requests.single.path, endsWith('/forgot-password'));
      expect(adapter.requests.single.data, {'email': 'a@mhs.unesa.ac.id'});
    });

    test(
      'resetPassword POSTs token credentials and clears stored token',
      () async {
        final adapter = FakeAdapter((_) => (200, {'message': 'ok'}));
        final storage = MemoryTokenStorage();
        await storage.writeToken('old-token');
        final client = ApiClient(
          tokenStorage: storage,
          dio: Dio()..httpClientAdapter = adapter,
          baseUrl: 'http://test.invalid/api',
        );
        final service = AuthService(client);

        await service.resetPassword(
          token: 'tok123',
          email: 'a@mhs.unesa.ac.id',
          password: 'new-password',
          passwordConfirmation: 'new-password',
        );

        expect(adapter.requests.single.path, endsWith('/reset-password'));
        expect(adapter.requests.single.data, {
          'token': 'tok123',
          'email': 'a@mhs.unesa.ac.id',
          'password': 'new-password',
          'password_confirmation': 'new-password',
        });
        expect(await storage.readToken(), isNull);
      },
    );

    test(
      'deleteAccount DELETEs /user with password and clears token',
      () async {
        final adapter = FakeAdapter((_) => (200, {'message': 'ok'}));
        final storage = MemoryTokenStorage();
        await storage.writeToken('tok');
        final client = ApiClient(
          tokenStorage: storage,
          dio: Dio()..httpClientAdapter = adapter,
          baseUrl: 'http://test.invalid/api',
        );
        final service = AuthService(client);

        await service.deleteAccount('secret-password');

        expect(adapter.requests.single.method, 'DELETE');
        expect(adapter.requests.single.path, endsWith('/user'));
        expect(adapter.requests.single.data, {'password': 'secret-password'});
        expect(await storage.readToken(), isNull);
      },
    );
  });

  group('ProfileService avatar', () {
    test('uploadAvatar sends multipart avatar file', () async {
      final adapter = FakeAdapter(
        (_) => (
          200,
          {
            'data': {'user_id': 1, 'avatar_path': 'avatars/1/new.jpg'},
          },
        ),
      );
      final client = ApiClient(
        tokenStorage: MemoryTokenStorage(),
        dio: Dio()..httpClientAdapter = adapter,
        baseUrl: 'http://test.invalid/api',
      );
      final service = ProfileService(client);

      final temp = await Directory.systemTemp.createTemp('avatar_test_');
      final file = File('${temp.path}/me.jpg');
      await file.writeAsString('fake-jpeg');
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

      final updated = await service.uploadAvatar(file.path);

      expect(updated.avatarPath, 'avatars/1/new.jpg');
      expect(adapter.requests.single.path, endsWith('/profile/avatar'));
      final form = adapter.requests.single.data as FormData;
      expect(form.files.map((f) => f.key), contains('avatar'));
    });

    test('downloadOwnAvatar returns null on 404', () async {
      final adapter = FakeAdapter((_) => (404, {'message': 'Not Found'}));
      final client = ApiClient(
        tokenStorage: MemoryTokenStorage(),
        dio: Dio()..httpClientAdapter = adapter,
        baseUrl: 'http://test.invalid/api',
      );
      final service = ProfileService(client);

      final bytes = await service.downloadOwnAvatar();

      expect(bytes, isNull);
      expect(adapter.requests.single.path, endsWith('/profile/avatar/media'));
    });
  });
}
