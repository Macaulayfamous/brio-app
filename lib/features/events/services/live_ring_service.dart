import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../models/live_ring.dart';

class LiveRingService {
  LiveRingService({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<LiveRingResponse> getLiveRing({
    required String eventId,
    required String ringId,
  }) async {
    final idToken = await _requireIdToken();

    final response = await _apiClient.get(
      ApiEndpoints.liveRing(eventId, ringId),
      accessToken: idToken,
    );

    return LiveRingResponse.fromJson(response);
  }

  Future<LiveRing> startMatch({
    required String eventId,
    required String ringId,
  }) {
    return _control(eventId: eventId, ringId: ringId, action: 'START_MATCH');
  }

  Future<LiveRing> pause({required String eventId, required String ringId}) {
    return _control(eventId: eventId, ringId: ringId, action: 'PAUSE');
  }

  Future<LiveRing> resume({required String eventId, required String ringId}) {
    return _control(eventId: eventId, ringId: ringId, action: 'RESUME');
  }

  Future<LiveRing> endRound({required String eventId, required String ringId}) {
    return _control(eventId: eventId, ringId: ringId, action: 'END_ROUND');
  }

  Future<LiveRing> nextRound({
    required String eventId,
    required String ringId,
  }) {
    return _control(eventId: eventId, ringId: ringId, action: 'NEXT_ROUND');
  }

  Future<LiveRing> skipRest({required String eventId, required String ringId}) {
    return _control(eventId: eventId, ringId: ringId, action: 'SKIP_REST');
  }

  Future<LiveRing> addTime({
    required String eventId,
    required String ringId,
    required int seconds,
  }) {
    return _control(
      eventId: eventId,
      ringId: ringId,
      action: 'ADD_TIME',
      body: <String, dynamic>{'seconds': seconds},
    );
  }

  Future<LiveRing> soundBell({
    required String eventId,
    required String ringId,
  }) {
    return _control(eventId: eventId, ringId: ringId, action: 'SOUND_BELL');
  }

  Future<LiveRing> endMatch({required String eventId, required String ringId}) {
    return _control(eventId: eventId, ringId: ringId, action: 'END_MATCH');
  }

  Future<LiveRing> resetTimer({
    required String eventId,
    required String ringId,
  }) {
    return _control(eventId: eventId, ringId: ringId, action: 'RESET_TIMER');
  }

  Future<LiveRing> loadNextMatch({
    required String eventId,
    required String ringId,
  }) {
    return _control(
      eventId: eventId,
      ringId: ringId,
      action: 'LOAD_NEXT_MATCH',
    );
  }

  Future<LiveRing> _control({
    required String eventId,
    required String ringId,
    required String action,
    Map<String, dynamic> body = const <String, dynamic>{},
  }) async {
    final idToken = await _requireIdToken();

    final response = await _apiClient.put(
      ApiEndpoints.controlVirtualBell(eventId, ringId),
      accessToken: idToken,
      body: <String, dynamic>{'action': action, ...body},
    );

    return LiveRing.fromJson(_extractRing(response));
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

  Map<String, dynamic> _extractRing(Map<String, dynamic> response) {
    final directRing = response['ring'];

    if (directRing is Map) {
      return Map<String, dynamic>.from(directRing);
    }

    final data = response['data'];

    if (data is Map) {
      final nestedRing = data['ring'];

      if (nestedRing is Map) {
        return Map<String, dynamic>.from(nestedRing);
      }
    }

    throw const ApiException(
      message: 'BRIMX returned an invalid live ring state.',
    );
  }

  void dispose() {
    _apiClient.close();
  }
}
