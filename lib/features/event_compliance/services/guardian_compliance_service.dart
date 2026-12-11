import 'dart:io';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../models/guardian_compliance.dart';

class GuardianComplianceService {
  GuardianComplianceService({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<String> _token() async {
    final token = await SessionService.getIdToken();
    if (token == null || token.trim().isEmpty) {
      throw const ApiException(
        message: 'Your session has expired.',
        statusCode: 401,
      );
    }
    return token.trim();
  }

  Future<GuardianCompliance> getStatus({
    required String eventId,
    required String registrationId,
  }) async {
    final response = await _apiClient.get(
      ApiEndpoints.guardianCompliance(eventId, registrationId),
      accessToken: await _token(),
    );
    return GuardianCompliance.fromJson(response);
  }

  Future<void> upload({
    required String eventId,
    required String registrationId,
    required File file,
    required String contentType,
  }) async {
    final sizeBytes = await file.length();
    final prepared = await _apiClient.post(
      ApiEndpoints.guardianUploadUrl(eventId, registrationId),
      accessToken: await _token(),
      body: <String, dynamic>{
        'contentType': contentType,
        'sizeBytes': sizeBytes,
      },
    );
    final upload = Map<String, dynamic>.from(prepared['upload'] as Map);
    final request = await HttpClient().putUrl(
      Uri.parse(upload['uploadUrl'].toString()),
    );
    final headers = Map<String, dynamic>.from(upload['requiredHeaders'] as Map);
    for (final entry in headers.entries) {
      request.headers.set(entry.key, entry.value.toString());
    }
    await request.addStream(file.openRead());
    final response = await request.close();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw const ApiException(message: 'Guardian ID upload failed.');
    }
    await _apiClient.put(
      ApiEndpoints.attachGuardianId(eventId, registrationId),
      accessToken: await _token(),
      body: <String, dynamic>{
        'objectKey': upload['objectKey'],
        'contentType': contentType,
        'sizeBytes': sizeBytes,
      },
    );
  }

  Future<void> review({
    required String eventId,
    required String registrationId,
    required String decision,
    String reason = '',
  }) async {
    await _apiClient.put(
      ApiEndpoints.reviewGuardianId(eventId, registrationId),
      accessToken: await _token(),
      body: <String, dynamic>{'decision': decision, 'reason': reason.trim()},
    );
  }

  void dispose() => _apiClient.close();
}
