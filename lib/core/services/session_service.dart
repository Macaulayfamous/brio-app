import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SessionService {
  SessionService._();

  static const FlutterSecureStorage _storage =
      FlutterSecureStorage();

  static const String _accessTokenKey =
      'brio_access_token';

  static const String _idTokenKey =
      'brio_id_token';

  static const String _refreshTokenKey =
      'brio_refresh_token';

  static const String _emailKey =
      'brio_email';

  static const String _roleKey =
      'brio_role';

  static Future<void> saveSession({
    required String accessToken,
    required String idToken,
    required String refreshToken,
    required String email,
    required String role,
  }) async {
    await Future.wait([
      _storage.write(
        key: _accessTokenKey,
        value: accessToken,
      ),
      _storage.write(
        key: _idTokenKey,
        value: idToken,
      ),
      _storage.write(
        key: _refreshTokenKey,
        value: refreshToken,
      ),
      _storage.write(
        key: _emailKey,
        value: email,
      ),
      _storage.write(
        key: _roleKey,
        value: role,
      ),
    ]);
  }

  static Future<String?> getAccessToken() {
    return _storage.read(
      key: _accessTokenKey,
    );
  }

  static Future<String?> getIdToken() {
    return _storage.read(
      key: _idTokenKey,
    );
  }

  static Future<String?> getRefreshToken() {
    return _storage.read(
      key: _refreshTokenKey,
    );
  }

  static Future<String?> getEmail() {
    return _storage.read(
      key: _emailKey,
    );
  }

  static Future<String?> getRole() {
    return _storage.read(
      key: _roleKey,
    );
  }

  static Future<bool> hasSession() async {
    final accessToken = await getAccessToken();
    final idToken = await getIdToken();

    return accessToken != null &&
        accessToken.isNotEmpty &&
        idToken != null &&
        idToken.isNotEmpty;
  }

  static Future<void> clearSession() async {
    await Future.wait([
      _storage.delete(
        key: _accessTokenKey,
      ),
      _storage.delete(
        key: _idTokenKey,
      ),
      _storage.delete(
        key: _refreshTokenKey,
      ),
      _storage.delete(
        key: _emailKey,
      ),
      _storage.delete(
        key: _roleKey,
      ),
    ]);
  }
}