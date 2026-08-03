import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../models/trainer_relationship.dart';

class TrainerRelationshipService {
  TrainerRelationshipService({
    ApiClient? apiClient,
  }) : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<TrainerRelationshipsResponse>
      getMyRelationships() async {
    final idToken = await _requireIdToken();

    final response = await _apiClient.get(
      ApiEndpoints.trainerRelationships,
      accessToken: idToken,
    );

    return TrainerRelationshipsResponse.fromJson(
      response,
    );
  }

  Future<TrainerRelationship>
      requestTrainer({
    required String trainerUserId,
  }) async {
    final idToken = await _requireIdToken();

    final response = await _apiClient.post(
      ApiEndpoints.trainerRelationships,
      accessToken: idToken,
      body: <String, dynamic>{
        'trainerUserId': trainerUserId.trim(),
      },
    );

    final relationship = _extractRelationship(
      response,
    );

    return TrainerRelationship.fromJson(
      relationship,
    );
  }

  Future<TrainerRelationship>
      respondToRequest({
    required String relationshipId,
    required bool accept,
  }) async {
    final idToken = await _requireIdToken();

    final response = await _apiClient.put(
      ApiEndpoints.respondToTrainerRelationship,
      accessToken: idToken,
      body: <String, dynamic>{
        'relationshipId': relationshipId.trim(),
        'action': accept ? 'ACCEPTED' : 'DECLINED',
      },
    );

    final relationship = _extractRelationship(
      response,
    );

    return TrainerRelationship.fromJson(
      relationship,
    );
  }

  Future<String> _requireIdToken() async {
    final idToken = await SessionService.getIdToken();

    if (idToken == null || idToken.trim().isEmpty) {
      throw const ApiException(
        message:
            'Your session has expired. Please sign in again.',
        statusCode: 401,
      );
    }

    return idToken.trim();
  }

  Map<String, dynamic> _extractRelationship(
    Map<String, dynamic> response,
  ) {
    final relationship = response['relationship'];

    if (relationship is Map<String, dynamic>) {
      return relationship;
    }

    if (relationship is Map) {
      return Map<String, dynamic>.from(
        relationship,
      );
    }

    final data = response['data'];

    if (data is Map) {
      final nestedRelationship =
          data['relationship'];

      if (nestedRelationship is Map) {
        return Map<String, dynamic>.from(
          nestedRelationship,
        );
      }
    }

    throw const ApiException(
      message:
          'Brio returned an invalid trainer relationship.',
    );
  }

  void dispose() {
    _apiClient.close();
  }
}