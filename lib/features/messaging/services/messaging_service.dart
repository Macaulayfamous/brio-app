import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../models/brio_conversation.dart';

class MessagingService {
  MessagingService({ApiClient? apiClient}) : _api = apiClient ?? ApiClient();
  final ApiClient _api;
  static const _base = ApiEndpoints.baseUrl;

  Future<String> _token() async =>
      (await SessionService.getIdToken())?.trim() ?? '';

  Future<List<BrioConversation>> conversations() async {
    final result = await _api.get(
      '$_base/messages/v2/conversations',
      accessToken: await _token(),
    );
    return (result['conversations'] is List
            ? result['conversations'] as List
            : const [])
        .whereType<Map>()
        .map(
          (item) => BrioConversation.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }

  Future<BrioConversation> start(String targetUserId) async {
    final result = await _api.post(
      '$_base/messages/start',
      accessToken: await _token(),
      body: {'targetUserId': targetUserId},
    );
    return BrioConversation.fromJson(
      Map<String, dynamic>.from(result['conversation'] as Map),
    );
  }

  Future<List<BrioMessage>> messages(String conversationId) async {
    final result = await _api.get(
      '$_base/messages/v2/conversations/${Uri.encodeComponent(conversationId)}/messages',
      accessToken: await _token(),
    );
    return (result['messages'] is List ? result['messages'] as List : const [])
        .whereType<Map>()
        .map((item) => BrioMessage.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<BrioMessage> send(String conversationId, String text) async {
    final result = await _api.post(
      '$_base/messages/v2/conversations/${Uri.encodeComponent(conversationId)}/messages',
      accessToken: await _token(),
      body: {'text': text.trim()},
    );
    return BrioMessage.fromJson(
      Map<String, dynamic>.from(result['message'] as Map),
    );
  }

  void dispose() => _api.close();
}
