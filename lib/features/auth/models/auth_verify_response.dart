class AuthVerifyResponse {
  const AuthVerifyResponse({
    required this.success,
    required this.message,
    required this.accessToken,
    required this.idToken,
    required this.refreshToken,
    required this.email,
    this.role,
    this.isNewUser = false,
  });

  final bool success;
  final String message;
  final String accessToken;
  final String idToken;
  final String refreshToken;
  final String email;
  final String? role;
  final bool isNewUser;

  bool get hasValidSession {
    return accessToken.isNotEmpty && idToken.isNotEmpty;
  }

  factory AuthVerifyResponse.fromJson(
    Map<String, dynamic> json, {
    required String fallbackEmail,
    String? fallbackRole,
    bool fallbackIsNewUser = false,
  }) {
    final data = _extractData(json);
    final tokens = _extractTokens(json, data);

    return AuthVerifyResponse(
      success: _readBool(
        json['success'] ?? data['success'],
        fallback: true,
      ),
      message: _readString(
        json['message'] ?? data['message'],
        fallback: 'Authentication successful.',
      ),
      accessToken: _readString(
        tokens['accessToken'] ??
            tokens['AccessToken'] ??
            data['accessToken'] ??
            data['AccessToken'] ??
            json['accessToken'] ??
            json['AccessToken'],
        fallback: '',
      ),
      idToken: _readString(
        tokens['idToken'] ??
            tokens['IdToken'] ??
            data['idToken'] ??
            data['IdToken'] ??
            json['idToken'] ??
            json['IdToken'],
        fallback: '',
      ),
      refreshToken: _readString(
        tokens['refreshToken'] ??
            tokens['RefreshToken'] ??
            data['refreshToken'] ??
            data['RefreshToken'] ??
            json['refreshToken'] ??
            json['RefreshToken'],
        fallback: '',
      ),
      email: _readString(
        data['email'] ?? json['email'],
        fallback: fallbackEmail,
      ),
      role: _readNullableString(
        data['role'] ?? json['role'] ?? fallbackRole,
      ),
      isNewUser: _readBool(
        data['isNewUser'] ??
            json['isNewUser'] ??
            data['newUser'] ??
            json['newUser'],
        fallback: fallbackIsNewUser,
      ),
    );
  }

  static Map<String, dynamic> _extractData(
    Map<String, dynamic> json,
  ) {
    final value = json['data'];

    if (value is Map<String, dynamic>) {
      return value;
    }

    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }

    return <String, dynamic>{};
  }

  static Map<String, dynamic> _extractTokens(
    Map<String, dynamic> json,
    Map<String, dynamic> data,
  ) {
    final possibleTokens = <dynamic>[
      json['tokens'],
      data['tokens'],
      json['authenticationResult'],
      data['authenticationResult'],
      json['AuthenticationResult'],
      data['AuthenticationResult'],
    ];

    for (final value in possibleTokens) {
      if (value is Map<String, dynamic>) {
        return value;
      }

      if (value is Map) {
        return Map<String, dynamic>.from(value);
      }
    }

    return <String, dynamic>{};
  }

  static bool _readBool(
    dynamic value, {
    required bool fallback,
  }) {
    if (value is bool) {
      return value;
    }

    if (value is String) {
      if (value.toLowerCase() == 'true') {
        return true;
      }

      if (value.toLowerCase() == 'false') {
        return false;
      }
    }

    return fallback;
  }

  static String _readString(
    dynamic value, {
    required String fallback,
  }) {
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }

    return fallback;
  }

  static String? _readNullableString(dynamic value) {
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }

    return null;
  }
}