class AuthStartResponse {
  const AuthStartResponse({
    required this.success,
    required this.message,
    required this.email,
    this.session,
  });

  final bool success;
  final String message;
  final String email;
  final String? session;

  factory AuthStartResponse.fromJson(
    Map<String, dynamic> json, {
    required String fallbackEmail,
  }) {
    final data = _extractData(json);

    return AuthStartResponse(
      success: _readBool(
        json['success'] ?? data['success'],
        fallback: true,
      ),
      message: _readString(
        json['message'] ?? data['message'],
        fallback: 'A verification code has been sent.',
      ),
      email: _readString(
        json['email'] ?? data['email'],
        fallback: fallbackEmail,
      ),
      session: _readNullableString(
        json['session'] ??
            data['session'] ??
            json['Session'] ??
            data['Session'],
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