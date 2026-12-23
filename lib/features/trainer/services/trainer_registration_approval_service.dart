import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../models/trainer_registration_approval.dart';

/// BR-UAT-V6-004: the trainer's event registration approvals.
class TrainerRegistrationApprovalService {
  TrainerRegistrationApprovalService({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  /// Pending decisions first, then decided ones (history).
  Future<List<TrainerRegistrationApproval>> getApprovals() async {
    final response = await _apiClient.get(
      ApiEndpoints.registrationApprovals,
      accessToken: await _token(),
    );
    final data = response['data'] is Map
        ? Map<String, dynamic>.from(response['data'] as Map)
        : response;
    final list = data['approvals'];
    if (list is! List) return const <TrainerRegistrationApproval>[];
    return list
        .whereType<Map>()
        .map(
          (item) => TrainerRegistrationApproval.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .where((a) => a.registrationId.isNotEmpty)
        .toList();
  }

  Future<int> getPendingCount() async {
    final approvals = await getApprovals();
    return approvals.where((a) => a.canDecide).length;
  }

  Future<void> approve(String registrationId) {
    return _respond(registrationId, 'APPROVED', '');
  }

  /// A rejection always needs a reason (shown to the boxer and promoter).
  Future<void> reject(String registrationId, String reason) {
    if (reason.trim().isEmpty) {
      throw const ApiException(message: 'A rejection reason is required.');
    }
    return _respond(registrationId, 'REJECTED', reason.trim());
  }

  Future<void> _respond(
    String registrationId,
    String action,
    String reason,
  ) async {
    await _apiClient.put(
      ApiEndpoints.respondToRegistrationApproval,
      accessToken: await _token(),
      body: <String, dynamic>{
        'registrationId': registrationId,
        'action': action,
        if (reason.isNotEmpty) 'reason': reason,
      },
    );
  }

  Future<String> _token() async {
    final token = await SessionService.getIdToken();
    if (token == null || token.trim().isEmpty) {
      throw const ApiException(
        message: 'Your session has expired. Please sign in again.',
        statusCode: 401,
      );
    }
    return token.trim();
  }

  void dispose() {
    _apiClient.close();
  }
}
