import 'package:flutter/foundation.dart';

import '../core/network/api_exception.dart';
import '../core/storage/token_storage.dart';
import '../models/app_user.dart';
import 'auth_service.dart';

enum SessionStatus {
  unknown,
  restoring,
  authenticated,
  unauthenticated,

  /// A stored token exists but validation could not complete (network or
  /// server error). The token is kept so the user can retry instead of
  /// being signed out immediately.
  restoreFailed,
}

/// Owns the signed-in session: token restoration on launch, login,
/// registration, verification resend, and logout.
///
/// There is no refresh-token endpoint: an expired/revoked token (`401`)
/// ends the local session and the user must log in again. A transport
/// failure during restore keeps the stored token for the next attempt.
class SessionController extends ChangeNotifier {
  SessionController(
    this._authService,
    this._tokenStorage, {
    this.onSessionCleared,
    this.onUserLoaded,
  });

  final AuthService _authService;
  final TokenStorage _tokenStorage;
  final Future<void> Function()? onSessionCleared;

  /// Invoked with the freshly authenticated user (restore or login) so the
  /// caller can apply server profile/settings into local UI state.
  final Future<void> Function(AppUser user)? onUserLoaded;

  SessionStatus status = SessionStatus.unknown;
  AppUser? user;

  bool get isAuthenticated =>
      status == SessionStatus.authenticated && user != null;

  Future<void> restoreSession() async {
    status = SessionStatus.restoring;
    notifyListeners();

    String? token;
    try {
      token = await _tokenStorage.readToken();
    } catch (_) {
      // Secure storage unavailable (e.g. in widget tests without the plugin):
      // treat as signed out instead of crashing app startup.
      token = null;
    }
    if (token == null || token.isEmpty) {
      status = SessionStatus.unauthenticated;
      user = null;
      notifyListeners();
      return;
    }

    try {
      user = await _authService.fetchCurrentUser();
      status = SessionStatus.authenticated;
      await _applyUser(user!);
    } on ApiException catch (error) {
      user = null;
      if (error.isUnauthorized) {
        status = SessionStatus.unauthenticated;
        await _tokenStorage.deleteToken();
        await _clearLocalProfile();
      } else {
        // Network/server failures are not proof the token is invalid:
        // keep it and let the UI offer a retry (restoreFailed).
        status = SessionStatus.restoreFailed;
      }
    }

    notifyListeners();
  }

  Future<AppUser> login(String email, String password) async {
    final result = await _authService.login(email: email, password: password);

    // Account switch hygiene: wipe any previous account's local profile
    // before applying the newly authenticated user's server profile.
    await _clearLocalProfile();

    user = result.user;
    status = SessionStatus.authenticated;
    await _applyUser(result.user);
    notifyListeners();
    return result.user;
  }

  /// Registration does not create a session on the backend (no token is
  /// returned); the caller should send the user to login afterwards.
  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
  }) {
    return _authService.register(
      name: name,
      email: email,
      password: password,
      passwordConfirmation: passwordConfirmation,
    );
  }

  Future<void> resendVerification() => _authService.resendVerification();

  Future<void> forgotPassword(String email) =>
      _authService.forgotPassword(email);

  Future<void> resetPassword({
    required String token,
    required String email,
    required String password,
    required String passwordConfirmation,
  }) => _authService.resetPassword(
    token: token,
    email: email,
    password: password,
    passwordConfirmation: passwordConfirmation,
  );

  /// Delete the signed-in account, then finish exactly like a logout.
  /// A wrong password surfaces as a validation [ApiException] and the
  /// local session is left untouched.
  Future<void> deleteAccount(String password) async {
    await _authService.deleteAccount(password);
    await _finishLogout();
  }

  Future<void> logout() async {
    try {
      await _authService.logout();
    } on ApiException {
      // Local session is cleared regardless of the server response.
    }
    await _finishLogout();
  }

  Future<void> logoutAll() async {
    try {
      await _authService.logoutAll();
    } on ApiException {
      // Local session is cleared regardless of the server response.
    }
    await _finishLogout();
  }

  /// Called by [ApiClient] when an authenticated request answers `401`.
  Future<void> handleUnauthorized() async {
    if (status != SessionStatus.authenticated) {
      return;
    }
    user = null;
    status = SessionStatus.unauthenticated;
    notifyListeners();
    await _clearLocalProfile();
  }

  Future<void> _finishLogout() async {
    user = null;
    status = SessionStatus.unauthenticated;
    notifyListeners();
    await _clearLocalProfile();
  }

  Future<void> _clearLocalProfile() async {
    final callback = onSessionCleared;
    if (callback != null) {
      await callback();
    }
  }

  Future<void> _applyUser(AppUser appUser) async {
    final callback = onUserLoaded;
    if (callback != null) {
      await callback(appUser);
    }
  }
}
