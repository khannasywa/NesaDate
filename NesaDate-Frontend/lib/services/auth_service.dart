import '../core/network/api_client.dart';
import '../models/app_user.dart';

class LoginResult {
  const LoginResult({required this.user, required this.token});

  final AppUser user;
  final String token;
}

/// Authentication endpoints against the Laravel Sanctum backend.
///
/// Contract notes (verified against backend source):
/// - Register returns `201 {message, data: user}` with **no token** and
///   sends a verification email; the account starts unverified.
/// - Login returns `200 {message, data: user, token, token_type}`.
/// - Login failures (unknown email / wrong password / inactive account)
///   all return the same `422` body — surface it as-is.
/// - Verification resend returns a uniform `202`.
class AuthService {
  AuthService(this._client);

  final ApiClient _client;

  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
  }) async {
    final data = await _client.post(
      '/register',
      data: {
        'name': name,
        'email': email,
        'password': password,
        'password_confirmation': passwordConfirmation,
      },
    ) as Map<String, dynamic>;

    return AppUser.fromJson(_dataMap(data));
  }

  Future<LoginResult> login({
    required String email,
    required String password,
  }) async {
    final data = await _client.post(
      '/login',
      data: {'email': email, 'password': password},
    ) as Map<String, dynamic>;

    final token = data['token']?.toString() ?? '';
    final user = AppUser.fromJson(_dataMap(data));

    if (token.isNotEmpty) {
      await _client.tokenStorage.writeToken(token);
    }

    return LoginResult(user: user, token: token);
  }

  Future<AppUser> fetchCurrentUser() async {
    final data = await _client.get('/user') as Map<String, dynamic>;
    return AppUser.fromJson(_dataMap(data));
  }

  Future<void> logout() async {
    try {
      await _client.post('/logout');
    } finally {
      await _client.tokenStorage.deleteToken();
    }
  }

  Future<void> logoutAll() async {
    try {
      await _client.post('/logout-all');
    } finally {
      await _client.tokenStorage.deleteToken();
    }
  }

  Future<void> resendVerification() async {
    await _client.post('/email/verification-notification');
  }

  /// Request a password-reset email. The backend answers uniformly
  /// (`202`) whether or not the email is registered.
  Future<void> forgotPassword(String email) async {
    await _client.post('/forgot-password', data: {'email': email});
  }

  /// Reset the password with the broker token from the reset email.
  /// On success the backend has revoked every existing token, so the
  /// caller must also clear any locally stored token (handled here,
  /// defensively: a stale token would 401 anyway).
  Future<void> resetPassword({
    required String token,
    required String email,
    required String password,
    required String passwordConfirmation,
  }) async {
    await _client.post(
      '/reset-password',
      data: {
        'token': token,
        'email': email,
        'password': password,
        'password_confirmation': passwordConfirmation,
      },
    );
    await _client.tokenStorage.deleteToken();
  }

  /// Permanently delete the signed-in account (password-confirmed) and
  /// revoke its tokens. Local cleanup is the caller's session layer job.
  Future<void> deleteAccount(String password) async {
    await _client.delete('/user', data: {'password': password});
    await _client.tokenStorage.deleteToken();
  }

  Map<String, dynamic> _dataMap(Map<String, dynamic> payload) {
    final data = payload['data'];
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    return payload;
  }
}
