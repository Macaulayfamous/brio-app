import '../../../core/localization/app_locale.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../models/trainer_profile.dart';

class TrainerProfileNotFoundException implements Exception {
  const TrainerProfileNotFoundException();

  @override
  String toString() {
    return translateUi('Trainer profile not found');
  }
}

class TrainerService {
  TrainerService({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<TrainerProfile> getMyProfile() async {
    final idToken = await _getIdToken();

    try {
      final response = await _apiClient.get(
        ApiEndpoints.getTrainerProfile,

        accessToken: idToken,
      );

      final profileJson = _extractTrainerProfile(response);

      return TrainerProfile.fromJson(profileJson);
    } on ApiException catch (error) {
      if (error.statusCode == 404) {
        throw const TrainerProfileNotFoundException();
      }

      rethrow;
    }
  }

  Future<TrainerProfile> getTrainerProfile({
    required String trainerUserId,
  }) async {
    final idToken = await _getIdToken();

    final normalizedUserId = trainerUserId.trim();

    if (normalizedUserId.isEmpty) {
      throw const ApiException(message: 'Trainer user ID is required.');
    }

    final uri = Uri.parse(
      ApiEndpoints.getTrainerProfile,
    ).replace(queryParameters: <String, String>{'userId': normalizedUserId});

    final response = await _apiClient.get(uri.toString(), accessToken: idToken);

    final profileJson = _extractTrainerProfile(response);

    return TrainerProfile.fromJson(profileJson);
  }

  Future<TrainerProfile> createProfile({
    required String fullName,
    required String gym,
    required String city,
    required String state,
    required String country,
    required int yearsExperience,
    required String bio,
    required String phoneNumber,
    String profilePhotoUrl = '',
  }) async {
    final idToken = await _getIdToken();

    final normalizedFullName = fullName.trim();

    final normalizedGym = gym.trim();

    final normalizedCity = city.trim();

    final normalizedState = state.trim();

    final normalizedCountry = country.trim();

    final normalizedBio = bio.trim();

    final normalizedPhoneNumber = phoneNumber.trim();

    final normalizedProfilePhotoUrl = profilePhotoUrl.trim();

    if (normalizedFullName.isEmpty) {
      throw const ApiException(message: 'Trainer full name is required.');
    }

    if (normalizedGym.isEmpty) {
      throw const ApiException(message: 'Gym name is required.');
    }

    if (normalizedCity.isEmpty) {
      throw const ApiException(message: 'City is required.');
    }

    if (normalizedState.isEmpty) {
      throw const ApiException(message: 'State is required.');
    }

    if (yearsExperience < 0) {
      throw const ApiException(
        message: 'Years of experience cannot be negative.',
      );
    }

    final response = await _apiClient.post(
      ApiEndpoints.createTrainerProfile,

      accessToken: idToken,

      body: <String, dynamic>{
        'fullName': normalizedFullName,

        'gym': normalizedGym,

        'city': normalizedCity,

        'state': normalizedState,

        'country': normalizedCountry.isEmpty ? 'Mexico' : normalizedCountry,

        'yearsExperience': yearsExperience,

        'bio': normalizedBio,

        'phoneNumber': normalizedPhoneNumber,

        'profilePhotoUrl': normalizedProfilePhotoUrl,
      },
    );

    final profileJson = _extractTrainerProfile(response);

    return TrainerProfile.fromJson(profileJson);
  }

  Future<String> _getIdToken() async {
    final idToken = await SessionService.getIdToken();

    if (idToken == null || idToken.trim().isEmpty) {
      throw const ApiException(
        message: 'Your session has expired. Please sign in again.',
        statusCode: 401,
      );
    }

    return idToken.trim();
  }

  Map<String, dynamic> _extractTrainerProfile(Map<String, dynamic> response) {
    final directProfile = response['trainerProfile'];

    if (directProfile is Map<String, dynamic>) {
      return directProfile;
    }

    if (directProfile is Map) {
      return Map<String, dynamic>.from(directProfile);
    }

    final genericProfile = response['profile'];

    if (genericProfile is Map<String, dynamic>) {
      return genericProfile;
    }

    if (genericProfile is Map) {
      return Map<String, dynamic>.from(genericProfile);
    }

    final data = response['data'];

    if (data is Map<String, dynamic>) {
      final nestedTrainerProfile = data['trainerProfile'];

      if (nestedTrainerProfile is Map<String, dynamic>) {
        return nestedTrainerProfile;
      }

      if (nestedTrainerProfile is Map) {
        return Map<String, dynamic>.from(nestedTrainerProfile);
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
      message: 'BRIMX returned an invalid trainer profile.',
    );
  }

  void dispose() {
    _apiClient.close();
  }
}
