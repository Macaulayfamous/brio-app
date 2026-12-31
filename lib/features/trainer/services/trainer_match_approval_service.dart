import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../models/trainer_match_approval.dart';

class TrainerMatchApprovalService {
  TrainerMatchApprovalService({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<List<TrainerMatchApproval>> getPendingApprovals() async {
    final idToken = await _requireIdToken();

    final response = await _apiClient.get(
      ApiEndpoints.pendingMatchApprovals,

      accessToken: idToken,
    );

    final data = _extractData(response);

    final value = data['pendingApprovals'];

    if (value is! List) {
      return const <TrainerMatchApproval>[];
    }

    return value
        .whereType<Map>()
        .map(
          (item) =>
              TrainerMatchApproval.fromJson(Map<String, dynamic>.from(item)),
        )
        .where((approval) => approval.matchRequestId.isNotEmpty)
        .toList();
  }

  /// BR-UAT-V6-005: pending requests first, then decided ones (history).
  Future<List<TrainerMatchApproval>> getAllApprovals() async {
    final idToken = await _requireIdToken();

    final response = await _apiClient.get(
      ApiEndpoints.pendingMatchApprovals,
      accessToken: idToken,
    );

    final data = _extractData(response);
    final value = data['approvals'] ?? data['pendingApprovals'];
    if (value is! List) {
      return const <TrainerMatchApproval>[];
    }

    return value
        .whereType<Map>()
        .map(
          (item) =>
              TrainerMatchApproval.fromJson(Map<String, dynamic>.from(item)),
        )
        .where((approval) => approval.matchRequestId.isNotEmpty)
        .toList();
  }

  Future<TrainerMatchApproval> approve({
    required String matchRequestId,
    String message = '',
  }) {
    return _respond(
      matchRequestId: matchRequestId,

      action: 'APPROVED',

      message: message,
    );
  }

  Future<TrainerMatchApproval> decline({
    required String matchRequestId,
    String message = '',
  }) {
    return _respond(
      matchRequestId: matchRequestId,

      action: 'DECLINED',

      message: message,
    );
  }

  Future<TrainerMatchApproval> requestChanges({
    required String matchRequestId,
    required String message,
    String proposedDate = '',
    String proposedTime = '',
    String proposedVenue = '',
    int? proposedRounds,
    int? proposedRoundDurationMinutes,
  }) {
    return _respond(
      matchRequestId: matchRequestId,

      action: 'CHANGES_REQUESTED',

      message: message,

      proposedDate: proposedDate,

      proposedTime: proposedTime,

      proposedVenue: proposedVenue,

      proposedRounds: proposedRounds,

      proposedRoundDurationMinutes: proposedRoundDurationMinutes,
    );
  }

  Future<TrainerMatchApproval> _respond({
    required String matchRequestId,
    required String action,
    required String message,
    String proposedDate = '',
    String proposedTime = '',
    String proposedVenue = '',
    int? proposedRounds,
    int? proposedRoundDurationMinutes,
  }) async {
    final idToken = await _requireIdToken();

    final normalizedMatchRequestId = matchRequestId.trim();

    final normalizedAction = action.trim().toUpperCase();

    final normalizedMessage = message.trim();

    if (normalizedMatchRequestId.isEmpty) {
      throw const ApiException(message: 'Match request ID is required.');
    }

    const allowedActions = <String>{
      'APPROVED',
      'DECLINED',
      'CHANGES_REQUESTED',
    };

    if (!allowedActions.contains(normalizedAction)) {
      throw const ApiException(message: 'Invalid trainer action.');
    }

    if (normalizedMessage.length > 500) {
      throw const ApiException(
        message: 'Message cannot exceed 500 characters.',
      );
    }

    if (normalizedAction == 'DECLINED' && normalizedMessage.isEmpty) {
      throw const ApiException(message: 'A rejection reason is required.');
    }

    if (normalizedAction == 'CHANGES_REQUESTED' && normalizedMessage.isEmpty) {
      throw const ApiException(
        message: 'Explain the changes you are requesting.',
      );
    }

    if (proposedRounds != null && (proposedRounds < 1 || proposedRounds > 12)) {
      throw const ApiException(
        message: 'Proposed rounds must be between 1 and 12.',
      );
    }

    if (proposedRoundDurationMinutes != null &&
        (proposedRoundDurationMinutes < 1 ||
            proposedRoundDurationMinutes > 5)) {
      throw const ApiException(
        message: 'Round duration must be between 1 and 5 minutes.',
      );
    }

    final response = await _apiClient.put(
      ApiEndpoints.respondToMatchApproval,

      accessToken: idToken,

      body: <String, dynamic>{
        'matchRequestId': normalizedMatchRequestId,

        'action': normalizedAction,

        if (normalizedMessage.isNotEmpty) 'message': normalizedMessage,

        if (proposedDate.trim().isNotEmpty) 'proposedDate': proposedDate.trim(),

        if (proposedTime.trim().isNotEmpty) 'proposedTime': proposedTime.trim(),

        if (proposedVenue.trim().isNotEmpty)
          'proposedVenue': proposedVenue.trim(),

        if (proposedRounds != null) 'proposedRounds': proposedRounds,

        if (proposedRoundDurationMinutes != null)
          'proposedRoundDurationMinutes': proposedRoundDurationMinutes,
      },
    );

    final matchRequest = _extractMatchRequest(response);

    return TrainerMatchApproval.fromJson(matchRequest);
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

  Map<String, dynamic> _extractMatchRequest(Map<String, dynamic> response) {
    final directMatchRequest = response['matchRequest'];

    if (directMatchRequest is Map<String, dynamic>) {
      return directMatchRequest;
    }

    if (directMatchRequest is Map) {
      return Map<String, dynamic>.from(directMatchRequest);
    }

    final data = response['data'];

    if (data is Map) {
      final nestedMatchRequest = data['matchRequest'];

      if (nestedMatchRequest is Map<String, dynamic>) {
        return nestedMatchRequest;
      }

      if (nestedMatchRequest is Map) {
        return Map<String, dynamic>.from(nestedMatchRequest);
      }
    }

    throw const ApiException(
      message: 'BRIMX returned an invalid match approval.',
    );
  }

  void dispose() {
    _apiClient.close();
  }
}
