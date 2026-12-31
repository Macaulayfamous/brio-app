import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';

class DisplaySessionService {
  DisplaySessionService({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<Map<String, dynamic>> pairDisplaySession({
    required String sessionId,
    required String eventId,
    required String ringId,
  }) async {
    final idToken = await SessionService.getIdToken();

    if (idToken == null || idToken.trim().isEmpty) {
      throw const ApiException(
        message: 'Your session has expired. Please sign in again.',
        statusCode: 401,
      );
    }

    final response = await _apiClient.put(
      ApiEndpoints.pairDisplaySession(sessionId),
      accessToken: idToken.trim(),
      body: <String, dynamic>{
        'eventId': eventId.trim(),
        'ringId': ringId.trim(),
      },
    );

    final displaySession = response['displaySession'];

    if (displaySession is Map<String, dynamic>) {
      return displaySession;
    }

    if (displaySession is Map) {
      return Map<String, dynamic>.from(displaySession);
    }

    final data = response['data'];

    if (data is Map) {
      final nestedSession = data['displaySession'];

      if (nestedSession is Map) {
        return Map<String, dynamic>.from(nestedSession);
      }
    }

    throw const ApiException(
      message: 'BRIMX returned an invalid display session.',
    );
  }

  void dispose() {
    _apiClient.close();
  }
}
