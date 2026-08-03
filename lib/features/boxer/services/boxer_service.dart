import 'package:brio/features/boxer/models/boxer_profile.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';

class BoxerProfileNotFoundException
    implements Exception {
  const BoxerProfileNotFoundException();

  @override
  String toString() {
    return 'Boxer profile not found';
  }
}

class BoxerService {
  BoxerService({
    ApiClient? apiClient,
  }) : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<BoxerProfile> getMyProfile() async {
    final idToken = await SessionService.getIdToken();

    if (idToken == null || idToken.trim().isEmpty) {
      throw const ApiException(
        message:
            'Your session has expired. Please sign in again.',
        statusCode: 401,
      );
    }

    try {
      final response = await _apiClient.get(
        ApiEndpoints.getBoxerProfile,
        accessToken: idToken,
      );

      final profileJson = _extractProfile(response);

      return BoxerProfile.fromJson(profileJson);
    } on ApiException catch (error) {
      if (error.statusCode == 404) {
        throw const BoxerProfileNotFoundException();
      }

      rethrow;
    }
  }

  Future<BoxerProfile> createProfile({
    required Map<String, dynamic> profile,
  }) async {
    final idToken = await SessionService.getIdToken();

    if (idToken == null || idToken.trim().isEmpty) {
      throw const ApiException(
        message:
            'Your session has expired. Please sign in again.',
        statusCode: 401,
      );
    }

    final response = await _apiClient.post(
      ApiEndpoints.createBoxerProfile,
      accessToken: idToken,
      body: profile,
    );

    final profileJson = _extractProfile(response);

    return BoxerProfile.fromJson(profileJson);
  }

  Map<String, dynamic> _extractProfile(
    Map<String, dynamic> response,
  ) {
    final profile = response['profile'];

    if (profile is Map<String, dynamic>) {
      return profile;
    }

    if (profile is Map) {
      return Map<String, dynamic>.from(profile);
    }

    final data = response['data'];

    if (data is Map<String, dynamic>) {
      final nestedProfile = data['profile'];

      if (nestedProfile is Map<String, dynamic>) {
        return nestedProfile;
      }

      if (nestedProfile is Map) {
        return Map<String, dynamic>.from(
          nestedProfile,
        );
      }

      return data;
    }

    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }

    throw const ApiException(
      message:
          'Brio returned an invalid boxer profile.',
    );
  }

  void dispose() {
    _apiClient.close();
  }
}