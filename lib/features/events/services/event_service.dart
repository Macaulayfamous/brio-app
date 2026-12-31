import '../../../core/localization/app_locale.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../models/brio_event.dart';

class EventService {
  EventService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<BrioEvent> createEvent({required Map<String, dynamic> event}) async {
    final idToken = await _requireIdToken();

    final response = await _apiClient.post(
      ApiEndpoints.createEvent,
      accessToken: idToken,
      body: event,
    );

    return BrioEvent.fromJson(_extractEvent(response));
  }

  /// PR-UAT-V4-001: save an unfinished event as a draft (new or existing).
  /// The server allows up to three drafts; a fourth is refused with code
  /// DRAFT_LIMIT_REACHED.
  Future<BrioEvent> saveDraft({
    String? eventId,
    required String clientEventId,
    required Map<String, dynamic> event,
    required int step,
  }) async {
    final body = {...event, 'saveAsDraft': true, 'draftStep': step};
    if (eventId == null || eventId.isEmpty) {
      return createEvent(event: {...body, 'clientEventId': clientEventId});
    }
    return updateEvent(eventId: eventId, updates: body);
  }

  /// Deletes one of the organizer's drafts (never a published event).
  Future<void> deleteDraft(String eventId) async {
    final idToken = await _requireIdToken();
    await _apiClient.delete(
      '${ApiEndpoints.event(eventId)}/draft',
      accessToken: idToken,
    );
  }

  Future<BrioEvent> updateEvent({
    required String eventId,
    required Map<String, dynamic> updates,
  }) async {
    final idToken = await _requireIdToken();

    await _apiClient.put(
      ApiEndpoints.updateEvent(eventId),
      accessToken: idToken,
      body: updates,
    );

    return _refreshAfterAction(eventId);
  }

  Future<BrioEvent> getEvent(String eventId) async {
    final idToken = await _requireIdToken();

    final response = await _apiClient.get(
      ApiEndpoints.event(eventId),
      accessToken: idToken,
    );

    return BrioEvent.fromJson(_extractEvent(response));
  }

  Future<List<BrioEvent>> getMyEvents() async {
    final idToken = await _requireIdToken();

    final response = await _apiClient.get(
      ApiEndpoints.myEvents,
      accessToken: idToken,
    );

    return _extractEventList(response);
  }

  Future<List<BrioEvent>> exploreEvents({
    bool feed = false,
    String? city,
    String? state,
    String? country,
    String? eventType,
    String? boxingLevel,
    String? status,
  }) async {
    final idToken = await _requireIdToken();

    final queryParameters = <String, String>{
      if (feed) 'feed': 'true',
      if (city != null && city.trim().isNotEmpty) 'city': city.trim(),
      if (state != null && state.trim().isNotEmpty) 'state': state.trim(),
      if (country != null && country.trim().isNotEmpty)
        'country': country.trim(),
      if (eventType != null && eventType.trim().isNotEmpty)
        'eventType': eventType.trim().toUpperCase(),
      if (boxingLevel != null && boxingLevel.trim().isNotEmpty)
        'boxingLevel': boxingLevel.trim().toUpperCase(),
      if (status != null && status.trim().isNotEmpty)
        'status': status.trim().toUpperCase(),
    };

    final uri = Uri.parse(ApiEndpoints.exploreEvents).replace(
      queryParameters: queryParameters.isEmpty ? null : queryParameters,
    );

    final response = await _apiClient.get(uri.toString(), accessToken: idToken);

    return _extractEventList(response);
  }

  Future<BrioEvent> publishEvent(String eventId) {
    return _eventAction(
      eventId: eventId,
      endpoint: ApiEndpoints.publishEvent(eventId),
    );
  }

  Future<BrioEvent> closeRegistration(String eventId) {
    return _eventAction(
      eventId: eventId,
      endpoint: ApiEndpoints.closeEventRegistration(eventId),
    );
  }

  Future<BrioEvent> startEvent(String eventId) {
    return _eventAction(
      eventId: eventId,
      endpoint: ApiEndpoints.startEvent(eventId),
    );
  }

  Future<BrioEvent> completeEvent(String eventId) {
    return _eventAction(
      eventId: eventId,
      endpoint: ApiEndpoints.completeEvent(eventId),
    );
  }

  Future<BrioEvent> cancelEvent({required String eventId, String reason = ''}) {
    return _eventAction(
      eventId: eventId,
      endpoint: ApiEndpoints.cancelEvent(eventId),
      body: <String, dynamic>{'reason': reason.trim()},
    );
  }

  Future<BrioEvent> _eventAction({
    required String eventId,
    required String endpoint,
    Map<String, dynamic>? body,
  }) async {
    final idToken = await _requireIdToken();

    // The action may return only a success message or ring data.
    // Do not try to parse that response as a complete event.
    await _apiClient.put(
      endpoint,
      accessToken: idToken,
      body: body ?? <String, dynamic>{},
    );

    // Fetch the authoritative event after the action succeeds.
    return _refreshAfterAction(eventId);
  }

  Future<BrioEvent> _refreshAfterAction(String eventId) async {
    try {
      return await getEvent(eventId);
    } catch (_) {
      // The mutation has already succeeded. Do not repeat it.
      throw ApiException(
        message: tr(
          'The event action succeeded, but the updated details could not be loaded. Tap Refresh before trying another action.',
          'La acción del evento se realizó, pero no se pudieron cargar los detalles actualizados. Toca Actualizar antes de intentar otra acción.',
        ),
      );
    }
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

  Map<String, dynamic>? _asMap(dynamic value) {
    if (value is Map<String, dynamic>) {
      return value;
    }

    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }

    return null;
  }

  bool _looksLikeEvent(Map<String, dynamic> value) {
    // Do not mistake a success acknowledgement or event summary
    // for a complete event.
    final eventId = value['eventId'];
    final hasName =
        value['eventName'] != null ||
        value['name'] != null ||
        value['title'] != null;

    return eventId is String &&
        eventId.trim().isNotEmpty &&
        hasName &&
        value['schedule'] is Map;
  }

  Map<String, dynamic> _extractEvent(Map<String, dynamic> response) {
    final data = _asMap(response['data']);

    final candidates = <Map<String, dynamic>?>[
      _asMap(response['event']),
      if (data != null) _asMap(data['event']),
      data,
      response,
    ];

    for (final candidate in candidates) {
      if (candidate != null && _looksLikeEvent(candidate)) {
        return candidate;
      }
    }

    throw const ApiException(message: 'BRIMX returned an invalid event.');
  }

  List<BrioEvent> _extractEventList(Map<String, dynamic> response) {
    final data = response['data'];

    final candidates = <dynamic>[
      response['events'],
      if (data is Map) data['events'],
      if (data is Map) data['items'],
      response['items'],
      if (data is List) data,
    ];

    for (final candidate in candidates) {
      if (candidate is List) {
        return candidate
            .whereType<Map>()
            .map((item) => BrioEvent.fromJson(Map<String, dynamic>.from(item)))
            .toList();
      }
    }

    return const <BrioEvent>[];
  }

  void dispose() {
    _apiClient.close();
  }
}
