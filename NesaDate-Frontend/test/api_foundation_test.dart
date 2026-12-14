import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nesadate/core/network/api_client.dart';
import 'package:nesadate/core/network/api_exception.dart';
import 'package:nesadate/core/storage/token_storage.dart';
import 'package:nesadate/main.dart';
import 'package:nesadate/models/app_user.dart';
import 'package:nesadate/services/auth_service.dart';
import 'package:nesadate/services/session_controller.dart';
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

Map<String, dynamic> userJson({bool verified = true}) => {
  'id': 7,
  'name': 'Nesa User',
  'email': 'nesa@example.com',
  'role': 'user',
  'is_active': true,
  'email_verified_at': verified ? '2026-01-01T00:00:00.000000Z' : null,
  'last_active_at': null,
  'created_at': '2026-01-01T00:00:00.000000Z',
  'updated_at': '2026-01-01T00:00:00.000000Z',
  'profile': {'user_id': 7, 'nickname': 'Nesa User'},
  'settings': {'user_id': 7, 'allow_messages': 'matches'},
};

({
  ApiClient client,
  MemoryTokenStorage storage,
  AuthService auth,
  FakeAdapter adapter,
})
makeSut(FakeHandler handler) {
  final storage = MemoryTokenStorage();
  final adapter = FakeAdapter(handler);
  final dio = Dio()..httpClientAdapter = adapter;
  final client = ApiClient(
    tokenStorage: storage,
    dio: dio,
    baseUrl: 'http://test.invalid/api',
  );

  return (
    client: client,
    storage: storage,
    auth: AuthService(client),
    adapter: adapter,
  );
}

void main() {
  group('AuthService', () {
    test('login parses token and user, stores token, sends no Authorization header', () async {
      final sut = makeSut(
        (_) => (
          200,
          {
            'message': 'Login berhasil.',
            'data': userJson(),
            'token': 'test-token-123',
            'token_type': 'Bearer',
          },
        ),
      );

      final result = await sut.auth.login(
        email: 'nesa@example.com',
        password: 'secret-password',
      );

      expect(result.token, 'test-token-123');
      expect(result.user.id, 7);
      expect(result.user.email, 'nesa@example.com');
      expect(result.user.isEmailVerified, isTrue);
      expect(await sut.storage.readToken(), 'test-token-123');
      expect(
        sut.adapter.requests.single.headers.containsKey('Authorization'),
        isFalse,
      );
    });

    test('register returns unverified user and stores no token', () async {
      final sut = makeSut(
        (_) => (
          201,
          {
            'message': 'Registrasi berhasil.',
            'data': userJson(verified: false),
          },
        ),
      );

      final user = await sut.auth.register(
        name: 'Nesa User',
        email: 'nesa@example.com',
        password: 'password123',
        passwordConfirmation: 'password123',
      );

      expect(user.emailVerifiedAt, isNull);
      expect(user.isEmailVerified, isFalse);
      expect(await sut.storage.readToken(), isNull);
    });

    test('fetchCurrentUser attaches the Bearer header', () async {
      final sut = makeSut((_) => (200, {'data': userJson()}));
      await sut.storage.writeToken('stored-token');

      final user = await sut.auth.fetchCurrentUser();

      expect(user.email, 'nesa@example.com');
      expect(
        sut.adapter.requests.single.headers['Authorization'],
        'Bearer stored-token',
      );
    });

    test(
      'logout and logout-all clear the stored token and hit their endpoints',
      () async {
        final sut = makeSut((_) => (200, {'message': 'ok'}));
        await sut.storage.writeToken('stored-token');

        await sut.auth.logout();
        expect(await sut.storage.readToken(), isNull);
        expect(sut.adapter.requests.last.path, endsWith('/logout'));

        await sut.storage.writeToken('stored-token');
        await sut.auth.logoutAll();
        expect(await sut.storage.readToken(), isNull);
        expect(sut.adapter.requests.last.path, endsWith('/logout-all'));
      },
    );

    test('resend verification completes on 202', () async {
      final sut = makeSut(
        (_) => (
          202,
          {
            'message': 'Jika akun ini memerlukan verifikasi, tautan verifikasi telah dikirim.',
          },
        ),
      );
      await sut.storage.writeToken('stored-token');

      await sut.auth.resendVerification();

      expect(
        sut.adapter.requests.single.path,
        endsWith('/email/verification-notification'),
      );
    });
  });

  group('ApiClient error mapping', () {
    for (final status in [403, 429, 500]) {
      test('maps HTTP $status to ApiException', () async {
        final sut = makeSut(
          (_) => (status, {'message': 'Server message $status'}),
        );

        await expectLater(
          sut.client.get('/user'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', status)
                .having((e) => e.message, 'message', 'Server message $status'),
          ),
        );
      });
    }

    test('maps 422 validation errors by field', () async {
      final sut = makeSut(
        (_) => (
          422,
          {
            'message': 'Email atau password salah.',
            'errors': {
              'email': ['Email atau password salah.'],
            },
          },
        ),
      );

      await expectLater(
        sut.client.post('/login', data: {'email': 'a@b.co', 'password': 'x'}),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 422)
              .having((e) => e.fieldErrors['email'], 'fieldErrors[email]', [
                'Email atau password salah.',
              ]),
        ),
      );
    });
  });

  group('SessionController', () {
    test('restore with valid token authenticates via GET /user', () async {
      final sut = makeSut((_) => (200, {'data': userJson()}));
      await sut.storage.writeToken('stored-token');
      final controller = SessionController(sut.auth, sut.storage);
      sut.client.onUnauthorized = controller.handleUnauthorized;

      await controller.restoreSession();

      expect(controller.isAuthenticated, isTrue);
      expect(controller.user?.email, 'nesa@example.com');
    });

    test('restore with 401 clears token and becomes unauthenticated', () async {
      final sut = makeSut((_) => (401, {'message': 'Unauthenticated.'}));
      await sut.storage.writeToken('expired-token');
      final controller = SessionController(sut.auth, sut.storage);
      sut.client.onUnauthorized = controller.handleUnauthorized;

      await controller.restoreSession();

      expect(controller.isAuthenticated, isFalse);
      expect(await sut.storage.readToken(), isNull);
    });

    test('login then logout clears session state', () async {
      final sut = makeSut((options) {
        if (options.path.endsWith('/login')) {
          return (
            200,
            {
              'message': 'Login berhasil.',
              'data': userJson(),
              'token': 'test-token-123',
              'token_type': 'Bearer',
            },
          );
        }
        return (200, {'message': 'Logout berhasil.'});
      });
      final controller = SessionController(sut.auth, sut.storage);
      sut.client.onUnauthorized = controller.handleUnauthorized;

      await controller.login('nesa@example.com', 'secret-password');
      expect(controller.isAuthenticated, isTrue);

      await controller.logout();
      expect(controller.isAuthenticated, isFalse);
      expect(controller.user, isNull);
      expect(await sut.storage.readToken(), isNull);
    });
  });

  group('Phase 6B session handling', () {
    test('restore network failure keeps token and retry succeeds', () async {
      var userCalls = 0;
      final sut = makeSut((options) {
        if (options.path.endsWith('/user')) {
          userCalls++;
          if (userCalls == 1) {
            throw DioException(
              requestOptions: options,
              type: DioExceptionType.connectionError,
            );
          }
          return (200, {'data': userJson()});
        }
        return (200, {'message': 'ok'});
      });
      await sut.storage.writeToken('stored-token');
      final loaded = <int>[];
      final controller = SessionController(
        sut.auth,
        sut.storage,
        onUserLoaded: (user) async => loaded.add(user.id),
      );
      sut.client.onUnauthorized = controller.handleUnauthorized;

      await controller.restoreSession();

      expect(controller.status, SessionStatus.restoreFailed);
      expect(controller.isAuthenticated, isFalse);
      expect(await sut.storage.readToken(), 'stored-token');

      await controller.restoreSession();

      expect(controller.status, SessionStatus.authenticated);
      expect(controller.user?.email, 'nesa@example.com');
      expect(loaded, [7]);
    });

    test(
      'login clears previous local profile before applying the new user',
      () async {
        var nextUserId = 1;
        final sut = makeSut((options) {
          if (options.path.endsWith('/login')) {
            return (
              200,
              {
                'message': 'Login berhasil.',
                'data': {...userJson(), 'id': nextUserId},
                'token': 'token-$nextUserId',
                'token_type': 'Bearer',
              },
            );
          }
          return (200, {'message': 'ok'});
        });
        await sut.storage.writeToken('old-token');

        final events = <String>[];
        final controller = SessionController(
          sut.auth,
          sut.storage,
          onSessionCleared: () async => events.add('cleared'),
          onUserLoaded: (user) async => events.add('applied:${user.id}'),
        );
        sut.client.onUnauthorized = controller.handleUnauthorized;

        await controller.login('a@example.com', 'password-1');
        nextUserId = 2;
        await controller.login('b@example.com', 'password-2');

        expect(events, ['cleared', 'applied:1', 'cleared', 'applied:2']);
        expect(controller.user?.id, 2);
      },
    );

    test('401 interceptor awaits the unauthorized callback before surfacing the error', () async {
      final sut = makeSut((_) => (401, {'message': 'Unauthenticated.'}));
      await sut.storage.writeToken('stored-token');

      var callbackCompleted = false;
      sut.client.onUnauthorized = () async {
        await Future<void>.delayed(Duration.zero);
        callbackCompleted = true;
      };

      await expectLater(
        sut.client.get('/user'),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 401),
        ),
      );

      expect(callbackCompleted, isTrue);
      expect(await sut.storage.readToken(), isNull);
    });

    test(
      'applyServerProfile maps the server profile into local AppState',
      () async {
        TestWidgetsFlutterBinding.ensureInitialized();
        SharedPreferences.setMockInitialValues({});
        await AppState.clearLocalProfile();

        final user = AppUser.fromJson({
          'id': 9,
          'name': 'Server Name',
          'email': 'server@example.com',
          'email_verified_at': null,
          'profile': {
            'nickname': 'Nesa Server',
            'age': 21,
            'gender': 'male',
            'connection_preference': 'everyone',
            'campus': {'id': 3, 'name': 'UNESA Ketintang'},
            'faculty': 'Teknik',
            'study_program': 'Informatika',
            'enrollment_year': 2024,
            'interests': [
              {'id': 1, 'name': 'Musik'},
              {'id': 2, 'name': 'Olahraga'},
            ],
          },
        });

        await AppState.applyServerProfile(user);

        expect(AppState.nickname, 'Nesa Server');
        expect(AppState.age, '21');
        expect(AppState.gender, 'Boy');
        expect(AppState.connectionPreference, 'Both');
        expect(AppState.campus, 'UNESA Ketintang');
        expect(AppState.faculty, 'Teknik');
        expect(AppState.program, 'Informatika');
        expect(AppState.year, '2024');
        expect(AppState.interests, ['Musik', 'Olahraga']);

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('profile_nickname'), 'Nesa Server');
      },
    );
  });

  test('MemoryTokenStorage stores and deletes only in memory', () async {
    final storage = MemoryTokenStorage();

    await storage.writeToken('abc');
    expect(await storage.readToken(), 'abc');

    await storage.deleteToken();
    expect(await storage.readToken(), isNull);
  });
}
