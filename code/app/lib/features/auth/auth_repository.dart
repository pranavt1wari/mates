import 'package:flutter_secure_storage/flutter_secure_storage.dart';
<<<<<<< HEAD
=======
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
>>>>>>> f0b5a70 (Mateswrap hosted demo)

import '../../core/api/api_client.dart';
import 'auth_models.dart';

/// Owns the access token and the auth endpoints. The token lives in the
/// platform keychain, never in plain preferences.
class AuthRepository {
  AuthRepository({ApiClient? client, FlutterSecureStorage? storage})
<<<<<<< HEAD
      : _storage = storage ?? const FlutterSecureStorage() {
=======
    : _storage = storage ?? const FlutterSecureStorage() {
>>>>>>> f0b5a70 (Mateswrap hosted demo)
    _client = client ?? ApiClient(readToken: readToken);
  }

  static const _tokenKey = 'mates.access_token';

  late final ApiClient _client;
  final FlutterSecureStorage _storage;

  ApiClient get client => _client;

  String? _cachedToken;

  Future<String?> readToken() async {
    if (_cachedToken != null) return _cachedToken;
<<<<<<< HEAD
    try {
      return _cachedToken = await _storage.read(key: _tokenKey);
    } on Exception {
      // Keychain unavailable (e.g. an unsigned desktop build) - treat as
      // signed out rather than crashing on launch.
=======
    if (kIsWeb) {
      try {
        return _cachedToken = (await SharedPreferences.getInstance()).getString(
          _tokenKey,
        );
      } on Exception {
        return null;
      }
    }
    try {
      final secure = await _storage.read(key: _tokenKey);
      if (secure != null && secure.isNotEmpty) return _cachedToken = secure;
    } on Exception {
      // Web secure storage needs a secure origin. The LAN demo is HTTP, so
      // fall back to browser local storage below.
    }
    try {
      return _cachedToken = (await SharedPreferences.getInstance()).getString(
        _tokenKey,
      );
    } on Exception {
>>>>>>> f0b5a70 (Mateswrap hosted demo)
      return null;
    }
  }

  Future<void> _writeToken(String token) async {
    _cachedToken = token;
<<<<<<< HEAD
    try {
      await _storage.write(key: _tokenKey, value: token);
    } on Exception {
      // Non-fatal: the session still works for this run, just won't persist.
=======
    if (kIsWeb) {
      try {
        await (await SharedPreferences.getInstance()).setString(
          _tokenKey,
          token,
        );
      } on Exception {
        // Keep the in-memory session if browser storage is unavailable.
      }
      return;
    }
    try {
      await _storage.write(key: _tokenKey, value: token);
    } on Exception {
      // The HTTP LAN demo cannot use web secure storage; persist via the
      // browser-safe fallback below.
    }
    try {
      await (await SharedPreferences.getInstance()).setString(_tokenKey, token);
    } on Exception {
      // Keep the in-memory session even if browser storage is unavailable.
>>>>>>> f0b5a70 (Mateswrap hosted demo)
    }
  }

  Future<OtpRequestResult> requestOtp(String identifier) async {
<<<<<<< HEAD
    final json = await _client.post('/auth/request-otp', body: {'identifier': identifier});
=======
    final json = await _client.post(
      '/auth/request-otp',
      body: {'identifier': identifier},
    );
>>>>>>> f0b5a70 (Mateswrap hosted demo)
    return OtpRequestResult.fromJson(json);
  }

  /// Verifies the code and stores the returned token before returning.
  Future<CurrentUser> verifyOtp(String identifier, String code) async {
    final json = await _client.post(
      '/auth/verify-otp',
      body: {'identifier': identifier, 'code': code},
    );
    await _writeToken(json['token'] as String);
    return fetchMe();
  }

  Future<CurrentUser> fetchMe() async {
    return CurrentUser.fromJson(await _client.get('/me'));
  }

  Future<void> signOut() async {
    _cachedToken = null;
<<<<<<< HEAD
    try {
      await _storage.delete(key: _tokenKey);
    } on Exception {
=======
    if (kIsWeb) {
      try {
        await (await SharedPreferences.getInstance()).remove(_tokenKey);
      } on Exception {
        // Already gone.
      }
      return;
    }
    try {
      await _storage.delete(key: _tokenKey);
    } on Exception {
      // Already gone or unavailable on an HTTP web origin.
    }
    try {
      await (await SharedPreferences.getInstance()).remove(_tokenKey);
    } on Exception {
>>>>>>> f0b5a70 (Mateswrap hosted demo)
      // Already gone.
    }
  }
}
