import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../models/event_document.dart';

class EventDocumentService {
  EventDocumentService({ApiClient? apiClient})
    : _api = apiClient ?? ApiClient();
  final ApiClient _api;
  static const _base = ApiEndpoints.baseUrl;
  Future<String> _token() async =>
      (await SessionService.getIdToken())?.trim() ?? '';

  Future<List<EventDocument>> eventDocuments(String eventId) async {
    final result = await _api.get(
      '$_base/events/${Uri.encodeComponent(eventId)}/documents',
      accessToken: await _token(),
    );
    return (result['documents'] is List
            ? result['documents'] as List
            : const [])
        .whereType<Map>()
        .map((item) => EventDocument.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<void> uploadEventDocument({
    required String eventId,
    required String title,
    required String instructions,
    required bool required,
    required String category,
    required Uint8List bytes,
    required String contentType,
  }) async {
    final prepared = await _api.post(
      '$_base/events/${Uri.encodeComponent(eventId)}/documents/upload-url',
      accessToken: await _token(),
      body: {
        'title': title,
        'instructions': instructions,
        'required': required,
        'category': category,
        'contentType': contentType,
        'sizeBytes': bytes.length,
      },
    );
    final upload = Map<String, dynamic>.from(prepared['upload'] as Map);
    await _put(upload['uploadUrl'].toString(), bytes, contentType);
    await _api.put(
      '$_base/events/${Uri.encodeComponent(eventId)}/documents/${Uri.encodeComponent(upload['documentId'].toString())}',
      accessToken: await _token(),
      body: upload,
    );
  }

  Future<void> deleteEventDocument(
    String eventId,
    String documentId,
  ) => _delete(
    '$_base/events/${Uri.encodeComponent(eventId)}/documents/${Uri.encodeComponent(documentId)}',
  );

  Future<List<RegistrationDocument>> submissions(
    String eventId,
    String registrationId,
  ) async {
    final result = await _api.get(
      '$_base/events/${Uri.encodeComponent(eventId)}/registrations/${Uri.encodeComponent(registrationId)}/documents',
      accessToken: await _token(),
    );
    return (result['submissions'] is List
            ? result['submissions'] as List
            : const [])
        .whereType<Map>()
        .map(
          (item) =>
              RegistrationDocument.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }

  Future<void> uploadSubmission({
    required String eventId,
    required String registrationId,
    required String eventDocumentId,
    required Uint8List bytes,
    required String contentType,
  }) async {
    final root =
        '$_base/events/${Uri.encodeComponent(eventId)}/registrations/${Uri.encodeComponent(registrationId)}/documents';
    final prepared = await _api.post(
      '$root/upload-url',
      accessToken: await _token(),
      body: {
        'eventDocumentId': eventDocumentId,
        'contentType': contentType,
        'sizeBytes': bytes.length,
      },
    );
    final upload = Map<String, dynamic>.from(prepared['upload'] as Map);
    await _put(upload['uploadUrl'].toString(), bytes, contentType);
    await _api.put(
      '$root/${Uri.encodeComponent(upload['submissionId'].toString())}',
      accessToken: await _token(),
      body: upload,
    );
  }

  Future<void> review({
    required String eventId,
    required String registrationId,
    required String submissionId,
    required String status,
    String reason = '',
  }) async {
    await _api.put(
      '$_base/events/${Uri.encodeComponent(eventId)}/registrations/${Uri.encodeComponent(registrationId)}/documents/${Uri.encodeComponent(submissionId)}/review',
      accessToken: await _token(),
      body: {'status': status, 'reason': reason},
    );
  }

  Future<void> _put(String url, Uint8List bytes, String contentType) async {
    final client = HttpClient();
    try {
      final request = await client.putUrl(Uri.parse(url));
      request.headers.contentType = ContentType.parse(contentType);
      request.headers.contentLength = bytes.length;
      request.add(bytes);
      final result = await request.close();
      if (result.statusCode < 200 || result.statusCode >= 300)
        throw const ApiException(message: 'Document upload failed.');
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _delete(String url) async {
    final client = HttpClient();
    try {
      final request = await client.deleteUrl(Uri.parse(url));
      request.headers.set(
        HttpHeaders.authorizationHeader,
        'Bearer ${await _token()}',
      );
      final result = await request.close();
      if (result.statusCode < 200 || result.statusCode >= 300) {
        final raw = await result.transform(utf8.decoder).join();
        throw ApiException(
          message: raw.isEmpty ? 'Document could not be removed.' : raw,
          statusCode: result.statusCode,
        );
      }
    } finally {
      client.close(force: true);
    }
  }

  void dispose() => _api.close();
}
