import '../../../core/localization/app_locale.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../models/organizer_profile.dart';

class OrganizerProfileNotFoundException implements Exception {
  const OrganizerProfileNotFoundException();

  @override
  String toString() {
    return translateUi('Organizer profile not found');
  }
}

class OrganizerService {
  OrganizerService({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<OrganizerProfile> getMyProfile() async {
    final idToken = await _requireIdToken();

    try {
      final response = await _apiClient.get(
        ApiEndpoints.getOrganizerProfile,
        accessToken: idToken,
      );

      return OrganizerProfile.fromJson(_extractOrganizerProfile(response));
    } on ApiException catch (error) {
      if (error.statusCode == 404) {
        throw const OrganizerProfileNotFoundException();
      }

      rethrow;
    }
  }

  Future<OrganizerProfile> createProfile({
    required String organizationName,
    required String representativeName,
    required String organizationType,
    required String phoneNumber,
    required String city,
    required String state,
    required String country,
    int yearsExperience = 0,
    String website = '',
    String bio = '',
    String profilePhotoUrl = '',
  }) async {
    final idToken = await _requireIdToken();

    final response = await _apiClient.post(
      ApiEndpoints.createOrganizerProfile,
      accessToken: idToken,
      body: <String, dynamic>{
        'organizationName': organizationName.trim(),
        'representativeName': representativeName.trim(),
        'organizationType': organizationType.trim().toUpperCase(),
        'phoneNumber': phoneNumber.trim(),
        'website': website.trim(),
        'bio': bio.trim(),
        'city': city.trim(),
        'state': state.trim(),
        'country': country.trim(),
        'yearsExperience': yearsExperience,
        'profilePhotoUrl': profilePhotoUrl.trim(),
      },
    );

    return OrganizerProfile.fromJson(_extractOrganizerProfile(response));
  }

  Future<String> _requireIdToken() async {
    final idToken = await SessionService.getIdToken();

    if (idToken == null || idToken.trim().isEmpty) {
      throw const ApiException(
        message: 'Your session has expired. Please sign in again.',
        statusCode: 401,
      );
    }

    return idToken.trim();
  }

  Map<String, dynamic> _extractOrganizerProfile(Map<String, dynamic> response) {
    final directProfile = response['organizerProfile'];

    if (directProfile is Map<String, dynamic>) {
      return directProfile;
    }

    if (directProfile is Map) {
      return Map<String, dynamic>.from(directProfile);
    }

    final profile = response['profile'];

    if (profile is Map<String, dynamic>) {
      return profile;
    }

    if (profile is Map) {
      return Map<String, dynamic>.from(profile);
    }

    final data = response['data'];

    if (data is Map<String, dynamic>) {
      final nestedOrganizerProfile = data['organizerProfile'];

      if (nestedOrganizerProfile is Map<String, dynamic>) {
        return nestedOrganizerProfile;
      }

      if (nestedOrganizerProfile is Map) {
        return Map<String, dynamic>.from(nestedOrganizerProfile);
      }

      final nestedProfile = data['profile'];

      if (nestedProfile is Map<String, dynamic>) {
        return nestedProfile;
      }

      if (nestedProfile is Map) {
        return Map<String, dynamic>.from(nestedProfile);
      }

      return data;
    }

    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }

    throw const ApiException(
      message: 'BRIMX returned an invalid organizer profile.',
    );
  }

  void dispose() {
    _apiClient.close();
  }
}
