import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../models/event_weigh_in.dart';

class EventWeighInData {
  const EventWeighInData({
    required this.weighIns,
    required this.mode,
    required this.toleranceKg,
    required this.preEventWindow,
    required this.eventDayWindow,
  });

  final List<EventWeighIn> weighIns;
  final String mode;
  final double toleranceKg;
  final Map<String, dynamic> preEventWindow;
  final Map<String, dynamic> eventDayWindow;
}

class EventWeighInService {
  EventWeighInService({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<List<EventWeighIn>> getEventWeighIns(String eventId) async {
    return (await getEventWeighInData(eventId)).weighIns;
  }

  Future<EventWeighInData> getEventWeighInData(String eventId) async {
    final token = await _requireIdToken();
    final response = await _apiClient.get(
      ApiEndpoints.eventWeighIns(eventId),
      accessToken: token,
    );

    dynamic items = response['weighIns'];
    final data = response['data'];
    if (items is! List && data is Map) items = data['weighIns'];
    if (items is! List) items = const <dynamic>[];

    final weighIns = items
        .whereType<Map>()
        .map((item) => EventWeighIn.fromJson(Map<String, dynamic>.from(item)))
        .toList();

    final configurationValue = response['weighInConfiguration'];
    final configuration = configurationValue is Map
        ? Map<String, dynamic>.from(configurationValue)
        : <String, dynamic>{};
    final preEventValue = configuration['preEvent'];
    final eventDayValue = configuration['eventDay'];

    return EventWeighInData(
      weighIns: weighIns,
      mode: (configuration['mode'] ?? 'EVENT_DAY_ONLY')
          .toString()
          .trim()
          .toUpperCase(),
      toleranceKg:
          double.tryParse(configuration['toleranceKg']?.toString() ?? '') ?? 0,
      preEventWindow: preEventValue is Map
          ? Map<String, dynamic>.from(preEventValue)
          : const <String, dynamic>{},
      eventDayWindow: eventDayValue is Map
          ? Map<String, dynamic>.from(eventDayValue)
          : const <String, dynamic>{},
    );
  }

  Future<EventWeighIn> saveWeighIn({
    required String eventId,
    required String eventMatchId,
    required String boxerUserId,
    required double measuredWeight,
    required String unit,
    required String notes,
    String weighInType = 'EVENT_DAY',
  }) async {
    final token = await _requireIdToken();
    final response = await _apiClient.put(
      ApiEndpoints.saveEventWeighIn(eventId, eventMatchId, boxerUserId),
      accessToken: token,
      body: <String, dynamic>{
        'measuredWeight': measuredWeight,
        'unit': unit.toUpperCase(),
        'weighInType': weighInType,
        'notes': notes.trim(),
      },
    );

    dynamic value = response['weighIn'];
    final data = response['data'];
    if (value is! Map && data is Map) value = data['weighIn'];
    if (value is! Map) {
      throw const ApiException(message: 'BRIMX returned an invalid weigh-in.');
    }

    return EventWeighIn.fromJson(Map<String, dynamic>.from(value));
  }

  Future<String> _requireIdToken() async {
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
