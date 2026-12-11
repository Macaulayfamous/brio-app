import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../constants/api_endpoints.dart';

/// Signed-in session, kept in secure storage.
///
/// UAT V3-005 (simpler login): ID tokens last one hour, so the app now swaps
/// the saved refresh token for fresh tokens shortly before they expire.
/// People stay signed in for the refresh-token lifetime (30 days) instead of
/// being sent back to the email code every hour.
class SessionService {
  SessionService._();

  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  static const String _accessTokenKey = 'brio_access_token';

  static const String _idTokenKey = 'brio_id_token';

  static const String _refreshTokenKey = 'brio_refresh_token';

  static const String _emailKey = 'brio_email';

  static const String _roleKey = 'brio_role';

  // Biometric quick sign-in (opt-in): a copy of the refresh token that is
  // only released after a fingerprint / face check on this device.
  static const String _bioEnabledKey = 'brio_bio_enabled';
  static const String _bioRefreshKey = 'brio_bio_refresh';
  static const String _bioEmailKey = 'brio_bio_email';
  static const String _bioRoleKey = 'brio_bio_role';
  static const String _bioAskedKey = 'brio_bio_asked';

  /// Refresh when less than this much life is left on the ID token.
  static const Duration _refreshMargin = Duration(minutes: 3);

  static Future<String?>? _refreshing;

  static Future<void> saveSession({
    required String accessToken,
    required String idToken,
    required String refreshToken,
    required String email,
    required String role,
  }) async {
    await Future.wait([
      _storage.write(key: _accessTokenKey, value: accessToken),
      _storage.write(key: _idTokenKey, value: idToken),
      _storage.write(key: _refreshTokenKey, value: refreshToken),
      _storage.write(key: _emailKey, value: email),
      _storage.write(key: _roleKey, value: role),
    ]);
    if (await isBiometricEnabled()) {
      await _storeBiometricCopy(refreshToken, email, role);
    }
  }

  static Future<String?> getAccessToken() {
    return _storage.read(key: _accessTokenKey);
  }

  /// The ID token for API calls, refreshed first when it is about to expire.
  static Future<String?> getIdToken() async {
    final token = await _storage.read(key: _idTokenKey);
    if (token == null || token.isEmpty) return token;
    final expiry = _expiryOf(token);
    if (expiry == null ||
        expiry.isAfter(DateTime.now().add(_refreshMargin))) {
      return token;
    }
    final fresh = await refresh();
    return fresh ?? token;
  }

  static Future<String?> getRefreshToken() {
    return _storage.read(key: _refreshTokenKey);
  }

  static Future<String?> getEmail() {
    return _storage.read(key: _emailKey);
  }

  static Future<String?> getRole() {
    return _storage.read(key: _roleKey);
  }

  static Future<bool> hasSession() async {
    final accessToken = await getAccessToken();
    final idToken = await getIdToken();

    return accessToken != null &&
        accessToken.isNotEmpty &&
        idToken != null &&
        idToken.isNotEmpty;
  }

  /// Swaps the refresh token for new tokens. One request at a time: callers
  /// that arrive while a refresh is running share its result.
  static Future<String?> refresh() {
    return _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);
  }

  static Future<String?> _doRefresh() async {
    final refreshToken = await getRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) return null;
    final tokens = await _exchange(refreshToken);
    if (tokens == null) return null;
    await Future.wait([
      _storage.write(key: _accessTokenKey, value: tokens.accessToken),
      _storage.write(key: _idTokenKey, value: tokens.idToken),
      _storage.write(key: _refreshTokenKey, value: tokens.refreshToken),
    ]);
    if (await isBiometricEnabled()) {
      await _storage.write(key: _bioRefreshKey, value: tokens.refreshToken);
    }
    return tokens.idToken;
  }

  /// Signs out of this session. With biometric sign-in turned on, the
  /// fingerprint-protected copy stays so the next sign-in skips the email
  /// code; [forgetDevice] removes it too.
  static Future<void> clearSession({bool forgetDevice = false}) async {
    await Future.wait([
      _storage.delete(key: _accessTokenKey),
      _storage.delete(key: _idTokenKey),
      _storage.delete(key: _refreshTokenKey),
      _storage.delete(key: _emailKey),
      _storage.delete(key: _roleKey),
    ]);
    if (forgetDevice) await disableBiometric();
  }

  // ---------------------------------------------------------------------
  // Biometric quick sign-in storage
  // ---------------------------------------------------------------------

  static Future<bool> isBiometricEnabled() async =>
      (await _storage.read(key: _bioEnabledKey)) == '1';

  /// True once the person has been offered biometrics (asked only once).
  static Future<bool> wasBiometricOffered() async =>
      (await _storage.read(key: _bioAskedKey)) == '1';

  static Future<void> markBiometricOffered() =>
      _storage.write(key: _bioAskedKey, value: '1');

  /// Turns biometric sign-in on for the current session.
  static Future<bool> enableBiometric() async {
    final refreshToken = await getRefreshToken();
    final email = await getEmail();
    final role = await getRole();
    if (refreshToken == null || refreshToken.isEmpty) return false;
    await _storage.write(key: _bioEnabledKey, value: '1');
    await _storeBiometricCopy(refreshToken, email ?? '', role ?? '');
    await markBiometricOffered();
    return true;
  }

  static Future<void> disableBiometric() async {
    await Future.wait([
      _storage.delete(key: _bioEnabledKey),
      _storage.delete(key: _bioRefreshKey),
      _storage.delete(key: _bioEmailKey),
      _storage.delete(key: _bioRoleKey),
    ]);
  }

  /// The email that biometric sign-in will open, if it is set up.
  static Future<String?> biometricEmail() async {
    if (!await isBiometricEnabled()) return null;
    final token = await _storage.read(key: _bioRefreshKey);
    if (token == null || token.isEmpty) return null;
    return _storage.read(key: _bioEmailKey);
  }

  /// Restores a session from the biometric copy. Call only after the
  /// fingerprint / face check passed. Returns the role, or null when the
  /// saved sign-in has expired (then the email code is needed again).
  static Future<String?> restoreFromBiometric() async {
    final refreshToken = await _storage.read(key: _bioRefreshKey);
    if (refreshToken == null || refreshToken.isEmpty) return null;
    final tokens = await _exchange(refreshToken);
    if (tokens == null) {
      await disableBiometric();
      return null;
    }
    final email = await _storage.read(key: _bioEmailKey) ?? '';
    final role = await _storage.read(key: _bioRoleKey) ?? '';
    await saveSession(
      accessToken: tokens.accessToken,
      idToken: tokens.idToken,
      refreshToken: tokens.refreshToken,
      email: email,
      role: role,
    );
    return role;
  }

  static Future<void> _storeBiometricCopy(
    String refreshToken,
    String email,
    String role,
  ) async {
    await Future.wait([
      _storage.write(key: _bioRefreshKey, value: refreshToken),
      _storage.write(key: _bioEmailKey, value: email),
      _storage.write(key: _bioRoleKey, value: role),
    ]);
  }

  // ---------------------------------------------------------------------

  static Future<_Tokens?> _exchange(String refreshToken) async {
    try {
      final response = await http
          .post(
            Uri.parse(ApiEndpoints.authRefresh),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({'refreshToken': refreshToken}),
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode < 200 || response.statusCode >= 300) return null;
      final body = jsonDecode(response.body);
      final tokens = body is Map ? body['tokens'] : null;
      if (tokens is! Map) return null;
      final access = '${tokens['AccessToken'] ?? ''}';
      final id = '${tokens['IdToken'] ?? ''}';
      final refresh = '${tokens['RefreshToken'] ?? refreshToken}';
      if (access.isEmpty || id.isEmpty) return null;
      return _Tokens(access, id, refresh);
    } catch (_) {
      // Offline or the server is unreachable: keep the current token; the
      // next call tries again.
      return null;
    }
  }

  static DateTime? _expiryOf(String jwt) {
    try {
      final parts = jwt.split('.');
      if (parts.length != 3) return null;
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      final exp = payload is Map ? payload['exp'] : null;
      if (exp is! num) return null;
      return DateTime.fromMillisecondsSinceEpoch(exp.toInt() * 1000);
    } catch (_) {
      return null;
    }
  }
}

class _Tokens {
  const _Tokens(this.accessToken, this.idToken, this.refreshToken);
  final String accessToken;
  final String idToken;
  final String refreshToken;
}
