import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../models/auth_start_response.dart';
import '../models/auth_verify_response.dart';

class AuthService {
  AuthService({
    ApiClient? apiClient,
  }) : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<AuthStartResponse> startSignup({
    required String email,
    required String role,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final normalizedRole = role.trim().toLowerCase();

    final response = await _apiClient.post(
      ApiEndpoints.signupStart,
      body: <String, dynamic>{
        'email': normalizedEmail,
        'role': normalizedRole,
      },
    );

    return AuthStartResponse.fromJson(
      response,
      fallbackEmail: normalizedEmail,
    );
  }

  Future<AuthVerifyResponse> verifySignup({
    required String email,
    required String otp,
    required String role,
    String? session,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final normalizedRole = role.trim().toLowerCase();
    final normalizedCode = otp.trim();

    final response = await _apiClient.post(
      ApiEndpoints.signupVerify,
      body: <String, dynamic>{
        'email': normalizedEmail,
        'code': normalizedCode,
        'role': normalizedRole,
        if (session != null && session.trim().isNotEmpty)
          'session': session.trim(),
      },
    );

    return AuthVerifyResponse.fromJson(
      response,
      fallbackEmail: normalizedEmail,
      fallbackRole: normalizedRole,
      fallbackIsNewUser: true,
    );
  }

  Future<AuthStartResponse> startSignin({
    required String email,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();

    final response = await _apiClient.post(
      ApiEndpoints.signinStart,
      body: <String, dynamic>{
        'email': normalizedEmail,
      },
    );

    return AuthStartResponse.fromJson(
      response,
      fallbackEmail: normalizedEmail,
    );
  }

  Future<AuthVerifyResponse> verifySignin({
    required String email,
    required String otp,
    required String session,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final normalizedCode = otp.trim();

    final response = await _apiClient.post(
      ApiEndpoints.signinVerify,
      body: <String, dynamic>{
        'email': normalizedEmail,
        'code': normalizedCode,
        'session': session.trim(),
      },
    );

    return AuthVerifyResponse.fromJson(
      response,
      fallbackEmail: normalizedEmail,
      fallbackIsNewUser: false,
    );
  }

  void dispose() {
    _apiClient.close();
  }
}