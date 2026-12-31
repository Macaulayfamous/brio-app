import 'dart:typed_data';
import 'dart:io';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../models/event_registration.dart';

class EventRegistrationService {
  EventRegistrationService({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<EventRegistration> registerForEvent({
    required String eventId,
    String message = '',
    String weightClass = '',
    String ageGroup = '',
    String recordUploadUrl = '',
    Map<String, dynamic>? guardian,
  }) async {
    final idToken = await _requireIdToken();

    final response = await _apiClient.post(
      ApiEndpoints.registerForEvent(eventId),
      accessToken: idToken,
      body: <String, dynamic>{
        'message': message.trim(),
        'weightClass': weightClass.trim(),
        'ageGroup': ageGroup.trim().toUpperCase(),
        'recordUploadUrl': recordUploadUrl.trim(),
        if (guardian != null) 'guardian': guardian,
      },
    );

    return EventRegistration.fromJson(_extractRegistration(response));
  }

  /// EVT-UAT-002: uploads one file for a registration (PDF or image, up to
  /// 10 MB). Stored privately; only the boxer and the event organizer can
  /// open it.
  Future<void> uploadRegistrationDocument({
    required String eventId,
    required String registrationId,
    required Uint8List bytes,
    required String contentType,
    required String fileName,
  }) async {
    final idToken = await _requireIdToken();
    final prepared = await _apiClient.post(
      ApiEndpoints.registrationDocumentUploadUrl(eventId, registrationId),
      accessToken: idToken,
      body: <String, dynamic>{
        'contentType': contentType,
        'sizeBytes': bytes.length,
        'fileName': fileName,
      },
    );
    final upload = Map<String, dynamic>.from(prepared['upload'] as Map);
    final client = HttpClient();
    try {
      final request = await client.putUrl(Uri.parse(upload['uploadUrl'].toString()));
      request.headers.set(HttpHeaders.contentTypeHeader, contentType);
      request.headers.contentLength = bytes.length;
      request.add(bytes);
      final result = await request.close();
      await result.drain<void>();
      if (result.statusCode < 200 || result.statusCode >= 300) {
        throw ApiException(
          message: 'The document could not be uploaded (HTTP ${result.statusCode}).',
          statusCode: result.statusCode,
        );
      }
    } finally {
      client.close(force: true);
    }
    await _apiClient.put(
      ApiEndpoints.registrationDocument(
        eventId,
        registrationId,
        upload['submissionId'].toString(),
      ),
      accessToken: await _requireIdToken(),
      body: <String, dynamic>{
        'objectKey': upload['objectKey'],
        'contentType': contentType,
        'sizeBytes': bytes.length,
        'fileName': fileName,
        // V7-004: the server links a file chosen while registering to the
        // event's open form, so the promoter can review it right away.
        if ((upload['eventDocumentId'] ?? '').toString().isNotEmpty)
          'eventDocumentId': upload['eventDocumentId'].toString()
        else
          'documentType': 'RECORD',
      },
    );
  }

  Future<List<EventRegistration>> getMyRegistrations() async {
    final idToken = await _requireIdToken();

    final response = await _apiClient.get(
      ApiEndpoints.myEventRegistrations,
      accessToken: idToken,
    );

    return _extractRegistrationList(response);
  }

  Future<List<EventRegistration>> getEventRegistrations({
    required String eventId,
    String? status,
  }) async {
    final idToken = await _requireIdToken();

    final queryParameters = <String, String>{
      if (status != null && status.trim().isNotEmpty)
        'status': status.trim().toUpperCase(),
    };

    final uri = Uri.parse(ApiEndpoints.eventRegistrations(eventId)).replace(
      queryParameters: queryParameters.isEmpty ? null : queryParameters,
    );

    final response = await _apiClient.get(uri.toString(), accessToken: idToken);

    return _extractRegistrationList(response);
  }

  Future<EventRegistration> respondToRegistration({
    required String eventId,
    required String boxerUserId,
    required bool approve,
    String message = '',
  }) async {
    final idToken = await _requireIdToken();

    final response = await _apiClient.put(
      ApiEndpoints.respondToEventRegistration(eventId, boxerUserId),
      accessToken: idToken,
      body: <String, dynamic>{
        'action': approve ? 'APPROVED' : 'REJECTED',
        'message': message.trim(),
      },
    );

    return EventRegistration.fromJson(_extractRegistration(response));
  }

  Future<EventRegistration> withdrawRegistration({
    required String eventId,
    String reason = '',
  }) async {
    final idToken = await _requireIdToken();

    final response = await _apiClient.put(
      ApiEndpoints.withdrawEventRegistration(eventId),
      accessToken: idToken,
      body: <String, dynamic>{'reason': reason.trim()},
    );

    return EventRegistration.fromJson(_extractRegistration(response));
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

  Map<String, dynamic> _extractRegistration(Map<String, dynamic> response) {
    final directRegistration = response['registration'];

    if (directRegistration is Map<String, dynamic>) {
      return directRegistration;
    }

    if (directRegistration is Map) {
      return Map<String, dynamic>.from(directRegistration);
    }

    final data = response['data'];

    if (data is Map) {
      final nestedRegistration = data['registration'];

      if (nestedRegistration is Map) {
        return Map<String, dynamic>.from(nestedRegistration);
      }

      return Map<String, dynamic>.from(data);
    }

    throw const ApiException(
      message: 'BRIMX returned an invalid event registration.',
    );
  }

  List<EventRegistration> _extractRegistrationList(
    Map<String, dynamic> response,
  ) {
    dynamic value = response['registrations'];

    final data = response['data'];

    if (value is! List && data is Map) {
      value = data['registrations'] ?? data['items'];
    }

    value ??= response['items'];

    if (value is! List) {
      return const <EventRegistration>[];
    }

    return value
        .whereType<Map>()
        .map(
          (item) => EventRegistration.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }

  void dispose() {
    _apiClient.close();
  }
}
