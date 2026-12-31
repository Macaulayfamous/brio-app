import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../models/event_match.dart';

class EventMatchService {
  EventMatchService({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<List<EventMatch>> generateSuggestions(String eventId) async {
    final idToken = await _requireIdToken();

    final response = await _apiClient.post(
      ApiEndpoints.generateEventMatchSuggestions(eventId),
      accessToken: idToken,
      body: <String, dynamic>{},
    );

    return _extractMatchList(
      response,
      preferredKeys: const <String>['suggestions', 'matches', 'eventMatches'],
    );
  }

  Future<List<EventMatch>> getEventMatches({
    required String eventId,
    String? status,
  }) async {
    final idToken = await _requireIdToken();

    final queryParameters = <String, String>{
      if (status != null && status.trim().isNotEmpty)
        'status': status.trim().toUpperCase(),
    };

    final uri = Uri.parse(ApiEndpoints.eventMatches(eventId)).replace(
      queryParameters: queryParameters.isEmpty ? null : queryParameters,
    );

    final response = await _apiClient.get(uri.toString(), accessToken: idToken);

    return _extractMatchList(response);
  }

  Future<List<EventMatch>> getMyEventMatches() async {
    final idToken = await _requireIdToken();

    final response = await _apiClient.get(
      ApiEndpoints.myEventMatches,
      accessToken: idToken,
    );

    return _extractMatchList(response);
  }

  Future<List<EventMatch>> getBoxerMatchHistory() async {
    final idToken = await _requireIdToken();

    final response = await _apiClient.get(
      ApiEndpoints.boxerMatchHistory,
      accessToken: idToken,
    );

    return _extractMatchList(
      response,
      preferredKeys: const <String>['history', 'matches', 'eventMatches'],
    );
  }

  Future<List<EventMatch>> getPendingTrainerApprovals() async {
    final idToken = await _requireIdToken();

    final response = await _apiClient.get(
      ApiEndpoints.pendingEventMatchApprovals,
      accessToken: idToken,
    );

    return _extractMatchList(
      response,
      // GT-UAT-010: the server's `pending` list holds only bouts still
      // waiting for this trainer; `matches` also contains decided ones.
      preferredKeys: const <String>[
        'pending',
        'approvals',
        'matches',
        'eventMatches',
      ],
    );
  }

  Future<EventMatch> respondToSuggestion({
    required String eventId,
    required String eventMatchId,
    required bool accept,
    String message = '',
    String? matchType,
    int? numberOfRounds,
    int? roundDurationSeconds,
    int? restDurationSeconds,
    String? scheduledDate,
    String? scheduledTime,
    String? ringId,
    String? ringName,
    double? contractedWeightKg,
    String? weightClass,
  }) async {
    final idToken = await _requireIdToken();

    final response = await _apiClient.put(
      ApiEndpoints.respondToEventMatchSuggestion(eventId, eventMatchId),
      accessToken: idToken,
      body: <String, dynamic>{
        'action': accept ? 'ACCEPTED' : 'REJECTED',
        'message': message.trim(),
        if (matchType != null) 'matchType': matchType.trim().toUpperCase(),
        if (numberOfRounds != null) 'numberOfRounds': numberOfRounds,
        if (roundDurationSeconds != null)
          'roundDurationSeconds': roundDurationSeconds,
        if (restDurationSeconds != null)
          'restDurationSeconds': restDurationSeconds,
        if (scheduledDate != null) 'scheduledDate': scheduledDate.trim(),
        if (scheduledTime != null) 'scheduledTime': scheduledTime.trim(),
        if (ringId != null) 'ringId': ringId.trim(),
        if (ringName != null) 'ringName': ringName.trim(),
        if (contractedWeightKg != null)
          'contractedWeightKg': contractedWeightKg,
        if (weightClass != null) 'weightClass': weightClass.trim(),
      },
    );

    return EventMatch.fromJson(_extractMatch(response));
  }

  Future<EventMatch> reviseMatch({
    required String eventId,
    required String eventMatchId,
    required Map<String, dynamic> changes,
  }) async {
    final idToken = await _requireIdToken();

    final response = await _apiClient.put(
      ApiEndpoints.reviseEventMatch(eventId, eventMatchId),
      accessToken: idToken,
      body: changes,
    );

    return EventMatch.fromJson(_extractMatch(response));
  }

  /// GT-UAT-013: set both corner colours, or swap the fighters between
  /// corners (amateur bouts, before the result is recorded).
  Future<void> setCorners({
    required String eventId,
    required String eventMatchId,
    String? colorA,
    String? colorB,
    bool swap = false,
  }) async {
    final idToken = await _requireIdToken();
    await _apiClient.put(
      '${ApiEndpoints.baseUrl}/events/${Uri.encodeComponent(eventId)}'
      '/matches/${Uri.encodeComponent(eventMatchId)}/corners',
      accessToken: idToken,
      body: swap
          ? <String, dynamic>{'swap': true}
          : <String, dynamic>{'A': colorA, 'B': colorB},
    );
  }

  Future<EventMatch> scheduleMatch({
    required String eventId,
    required String eventMatchId,
    required String scheduledDate,
    required String scheduledTime,
    required String ringId,
    required String ringName,
    int? fightOrder,
  }) async {
    final idToken = await _requireIdToken();

    final response = await _apiClient.put(
      ApiEndpoints.scheduleEventMatch(eventId, eventMatchId),
      accessToken: idToken,
      body: <String, dynamic>{
        'scheduledDate': scheduledDate.trim(),
        'scheduledTime': scheduledTime.trim(),
        'ringId': ringId.trim(),
        'ringName': ringName.trim(),
        if (fightOrder != null) 'fightOrder': fightOrder,
      },
    );

    return EventMatch.fromJson(_extractMatch(response));
  }

  Future<EventMatch> reorderMatch({
    required String eventId,
    required String eventMatchId,
    required String action,
    int? fightOrder,
  }) async {
    final idToken = await _requireIdToken();

    final response = await _apiClient.put(
      ApiEndpoints.reorderFightCard(eventId, eventMatchId),
      accessToken: idToken,
      body: <String, dynamic>{
        'action': action.trim().toUpperCase(),
        if (fightOrder != null) 'fightOrder': fightOrder,
      },
    );

    return EventMatch.fromJson(_extractMatch(response));
  }

  Future<EventMatch> removeMatch({
    required String eventId,
    required String eventMatchId,
    String reason = '',
  }) async {
    final idToken = await _requireIdToken();

    final response = await _apiClient.put(
      ApiEndpoints.removeEventMatch(eventId, eventMatchId),
      accessToken: idToken,
      body: <String, dynamic>{'reason': reason.trim()},
    );

    return EventMatch.fromJson(_extractMatch(response));
  }

  Future<EventMatch> respondToTrainerApproval({
    required String eventMatchId,
    required String action,
    String message = '',
    Map<String, dynamic> suggestedChanges = const <String, dynamic>{},
  }) async {
    final idToken = await _requireIdToken();

    final normalizedAction = action.trim().toUpperCase();

    final response = await _apiClient.put(
      ApiEndpoints.respondToEventMatchApproval(eventMatchId),
      accessToken: idToken,
      body: <String, dynamic>{
        'action': normalizedAction,
        'message': message.trim(),
        if (suggestedChanges.isNotEmpty) 'suggestedChanges': suggestedChanges,
        ...suggestedChanges,
      },
    );

    return EventMatch.fromJson(_extractMatch(response));
  }

  Future<EventMatch> recordResult({
    required String eventId,
    required String eventMatchId,
    required String resultType,
    required String method,
    String winnerBoxerUserId = '',
    int round = 1,
    int timeSeconds = 0,
    String notes = '',
  }) async {
    final idToken = await _requireIdToken();

    await _apiClient.put(
      ApiEndpoints.recordEventMatchResult(eventId, eventMatchId),
      accessToken: idToken,
      body: <String, dynamic>{
        'resultType': resultType.trim().toUpperCase(),
        'method': method.trim().toUpperCase(),
        'winnerBoxerUserId': winnerBoxerUserId.trim(),
        'round': round,
        'timeSeconds': timeSeconds,
        'notes': notes.trim(),
      },
    );

    final matches = await getEventMatches(eventId: eventId);

    for (final match in matches) {
      if (match.eventMatchId == eventMatchId) {
        return match;
      }
    }

    throw const ApiException(
      message:
          'The result was recorded, but the updated match could not be loaded. Refresh the fight card.',
    );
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

  Map<String, dynamic> _extractMatch(Map<String, dynamic> response) {
    final keys = <String>['eventMatch', 'match', 'matchItem'];

    for (final key in keys) {
      final value = response[key];

      if (value is Map) {
        return Map<String, dynamic>.from(value);
      }
    }

    final data = response['data'];

    if (data is Map) {
      for (final key in keys) {
        final value = data[key];

        if (value is Map) {
          return Map<String, dynamic>.from(value);
        }
      }

      return Map<String, dynamic>.from(data);
    }

    throw const ApiException(message: 'BRIMX returned an invalid event match.');
  }

  List<EventMatch> _extractMatchList(
    Map<String, dynamic> response, {
    List<String> preferredKeys = const <String>[
      'matches',
      'eventMatches',
      'items',
    ],
  }) {
    dynamic value;

    for (final key in preferredKeys) {
      if (response[key] is List) {
        value = response[key];
        break;
      }
    }

    final data = response['data'];

    if (value is! List && data is Map) {
      for (final key in preferredKeys) {
        if (data[key] is List) {
          value = data[key];
          break;
        }
      }
    }

    if (value is! List) {
      return const <EventMatch>[];
    }

    return value
        .whereType<Map>()
        .map((item) => EventMatch.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  void dispose() {
    _apiClient.close();
  }
}
