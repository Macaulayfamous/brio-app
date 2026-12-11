import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../models/safety_report.dart';

class SafetyService {
  SafetyService({ApiClient? apiClient}) : _api = apiClient ?? ApiClient();

  final ApiClient _api;

  Future<String> _token() async =>
      (await SessionService.getIdToken())?.trim() ?? '';

  Future<void> report({
    required SafetyTargetType targetType,
    required String targetId,
    required SafetyReason reason,
    String? details,
    Map<String, dynamic>? targetContext,
  }) async {
    await _api.post(
      ApiEndpoints.safetyReports,
      accessToken: await _token(),
      body: {
        'targetType': targetType.wireName,
        'targetId': targetId.trim(),
        'reasonCode': reason.wireName,
        if (details?.trim().isNotEmpty == true) 'details': details!.trim(),
        if (targetContext != null) 'targetContext': targetContext,
      },
    );
  }

  Future<void> block(String userId) async {
    await _api.put(ApiEndpoints.userBlock(userId), accessToken: await _token());
  }

  Future<void> unblock(String userId) async {
    await _api.delete(
      ApiEndpoints.userBlock(userId),
      accessToken: await _token(),
    );
  }

  Future<bool> isBlocked(String userId) async {
    final result = await _api.get(
      ApiEndpoints.userBlockStatus(userId),
      accessToken: await _token(),
    );
    return result['blocked'] == true;
  }

  Future<List<SafetyReport>> reports({String status = 'OPEN'}) async {
    final uri = Uri.parse(
      ApiEndpoints.moderationReports,
    ).replace(queryParameters: {'status': status});
    final result = await _api.get(uri.toString(), accessToken: await _token());
    return (result['reports'] as List? ?? const [])
        .whereType<Map>()
        .map((item) => SafetyReport.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<void> review({
    required String reportId,
    required String action,
    String? note,
  }) async {
    await _api.put(
      ApiEndpoints.moderationReport(reportId),
      accessToken: await _token(),
      body: {
        'action': action,
        if (note?.trim().isNotEmpty == true) 'note': note!.trim(),
      },
    );
  }

  void dispose() => _api.close();
}
