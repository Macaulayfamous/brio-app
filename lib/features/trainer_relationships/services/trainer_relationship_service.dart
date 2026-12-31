import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../models/trainer_relationship.dart';

class TrainerRelationshipService {
  TrainerRelationshipService({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<TrainerRelationshipsResponse> getMyRelationships() async {
    final idToken = await _requireIdToken();

    final response = await _apiClient.get(
      ApiEndpoints.trainerRelationships,

      accessToken: idToken,
    );

    final data = _extractData(response);

    return TrainerRelationshipsResponse.fromJson(data);
  }

  Future<TrainerRelationship> requestTrainer({
    required String trainerUserId,
  }) async {
    final idToken = await _requireIdToken();

    final normalizedTrainerUserId = trainerUserId.trim();

    if (normalizedTrainerUserId.isEmpty) {
      throw const ApiException(message: 'Trainer user ID is required.');
    }

    final response = await _apiClient.post(
      ApiEndpoints.trainerRelationships,

      accessToken: idToken,

      body: <String, dynamic>{'trainerUserId': normalizedTrainerUserId},
    );

    return _relationshipFromResponse(response);
  }

  Future<TrainerRelationship> respondToRequest({
    required String relationshipId,
    required bool accept,
  }) async {
    final idToken = await _requireIdToken();

    final normalizedRelationshipId = relationshipId.trim();

    if (normalizedRelationshipId.isEmpty) {
      throw const ApiException(message: 'Relationship ID is required.');
    }

    final response = await _apiClient.put(
      ApiEndpoints.respondToTrainerRelationship,

      accessToken: idToken,

      body: <String, dynamic>{
        'relationshipId': normalizedRelationshipId,

        'action': accept ? 'ACCEPTED' : 'DECLINED',
      },
    );

    return _relationshipFromResponse(response);
  }

  /*
   * The boxer can cancel a pending
   * trainer request.
   */
  Future<TrainerRelationship> cancelRequest({
    required String relationshipId,
    String reason = '',
  }) async {
    final idToken = await _requireIdToken();

    final normalizedRelationshipId = relationshipId.trim();

    final normalizedReason = reason.trim();

    if (normalizedRelationshipId.isEmpty) {
      throw const ApiException(message: 'Relationship ID is required.');
    }

    if (normalizedReason.length > 300) {
      throw const ApiException(
        message: 'Cancellation reason cannot exceed 300 characters.',
      );
    }

    final response = await _apiClient.put(
      ApiEndpoints.cancelTrainerRelationship,

      accessToken: idToken,

      body: <String, dynamic>{
        'relationshipId': normalizedRelationshipId,

        if (normalizedReason.isNotEmpty) 'reason': normalizedReason,
      },
    );

    return _relationshipFromResponse(response);
  }

  /*
   * Either the boxer or trainer can end
   * an accepted relationship.
   */
  Future<TrainerRelationship> disconnectRelationship({
    required String relationshipId,
    String reason = '',
  }) async {
    final idToken = await _requireIdToken();

    final normalizedRelationshipId = relationshipId.trim();

    final normalizedReason = reason.trim();

    if (normalizedRelationshipId.isEmpty) {
      throw const ApiException(message: 'Relationship ID is required.');
    }

    if (normalizedReason.length > 300) {
      throw const ApiException(
        message: 'Disconnection reason cannot exceed 300 characters.',
      );
    }

    final response = await _apiClient.put(
      ApiEndpoints.disconnectTrainerRelationship,

      accessToken: idToken,

      body: <String, dynamic>{
        'relationshipId': normalizedRelationshipId,

        if (normalizedReason.isNotEmpty) 'reason': normalizedReason,
      },
    );

    return _relationshipFromResponse(response);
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

  TrainerRelationship _relationshipFromResponse(Map<String, dynamic> response) {
    final relationship = _extractRelationship(response);

    return TrainerRelationship.fromJson(relationship);
  }

  Map<String, dynamic> _extractRelationship(Map<String, dynamic> response) {
    final directRelationship = response['relationship'];

    if (directRelationship is Map<String, dynamic>) {
      return directRelationship;
    }

    if (directRelationship is Map) {
      return Map<String, dynamic>.from(directRelationship);
    }

    final data = response['data'];

    if (data is Map) {
      final nestedRelationship = data['relationship'];

      if (nestedRelationship is Map<String, dynamic>) {
        return nestedRelationship;
      }

      if (nestedRelationship is Map) {
        return Map<String, dynamic>.from(nestedRelationship);
      }
    }

    throw const ApiException(
      message: 'BRIMX returned an invalid trainer relationship.',
    );
  }

  Map<String, dynamic> _extractData(Map<String, dynamic> response) {
    final data = response['data'];

    if (data is Map<String, dynamic>) {
      return data;
    }

    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }

    return response;
  }

  void dispose() {
    _apiClient.close();
  }
}
