import 'dart:math';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../models/brio_payment.dart';

class PaymentService {
  PaymentService({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<BrioPayment> createRegistrationCheckout({
    required String eventId,
    required String weightClass,
    required String ageGroup,
    String message = '',
    String recordUploadUrl = '',
    Map<String, dynamic>? guardian,
  }) async {
    final token = await _token();
    final idempotencyKey = _newIdempotencyKey(eventId);
    final response = await _apiClient.post(
      ApiEndpoints.registrationCheckout(eventId),
      accessToken: token,
      headers: <String, String>{'Idempotency-Key': idempotencyKey},
      body: <String, dynamic>{
        'idempotencyKey': idempotencyKey,
        'weightClass': weightClass.trim(),
        'ageGroup': ageGroup.trim().toUpperCase(),
        'message': message.trim(),
        'recordUploadUrl': recordUploadUrl.trim(),
        if (guardian != null) 'guardian': guardian,
      },
    );
    return BrioPayment.fromJson(_payment(response));
  }

  Future<BrioPayment> getPayment(String paymentId) async {
    final response = await _apiClient.get(
      ApiEndpoints.payment(paymentId),
      accessToken: await _token(),
    );
    return BrioPayment.fromJson(_payment(response));
  }

  Future<List<BrioPayment>> getMyPayments() async {
    final response = await _apiClient.get(
      ApiEndpoints.myPayments,
      accessToken: await _token(),
    );
    final data = response['data'];
    return _paymentList(
      response['payments'] ?? (data is Map ? data['payments'] : null),
    );
  }

  Future<EventPaymentSummary> getEventPayments(String eventId) async {
    final response = await _apiClient.get(
      ApiEndpoints.eventPayments(eventId),
      accessToken: await _token(),
    );
    final data = response['data'];
    final source = data is Map ? Map<String, dynamic>.from(data) : response;
    final totals = <String, int>{};
    final rawTotals = source['totalsByStatusMinor'];
    if (rawTotals is Map) {
      for (final entry in rawTotals.entries) {
        totals[entry.key.toString()] = entry.value is num
            ? (entry.value as num).round()
            : 0;
      }
    }
    return EventPaymentSummary(
      payments: _paymentList(source['payments']),
      totalsByStatusMinor: totals,
    );
  }

  Future<BrioPayment> cancelPayment(String paymentId) async {
    final response = await _apiClient.post(
      ApiEndpoints.cancelPayment(paymentId),
      accessToken: await _token(),
    );
    return BrioPayment.fromJson(_payment(response));
  }

  String _newIdempotencyKey(String eventId) {
    final now = DateTime.now().microsecondsSinceEpoch;
    final random = Random.secure().nextInt(1 << 32);
    return 'brio-$eventId-$now-$random';
  }

  Map<String, dynamic> _payment(Map<String, dynamic> response) {
    final value = response['payment'];
    if (value is Map) return Map<String, dynamic>.from(value);
    final data = response['data'];
    if (data is Map && data['payment'] is Map) {
      return Map<String, dynamic>.from(data['payment'] as Map);
    }
    throw const ApiException(message: 'BRIMX returned an invalid payment.');
  }

  List<BrioPayment> _paymentList(dynamic value) {
    if (value is! List) return const <BrioPayment>[];
    return value
        .whereType<Map>()
        .map((item) => BrioPayment.fromJson(Map<String, dynamic>.from(item)))
        .toList();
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

  void dispose() => _apiClient.close();
}
