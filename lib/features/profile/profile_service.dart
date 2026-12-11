import '../../core/constants/api_endpoints.dart';
import '../../core/network/api_client.dart';
import '../../core/services/session_service.dart';
import 'profile_models.dart';

/// Unified-profile data: boxing details, fight history, activity, stats,
/// and the boxer's own detail edits.
class ProfileService {
  ProfileService({ApiClient? apiClient}) : _api = apiClient ?? ApiClient();
  final ApiClient _api;

  static const _base = ApiEndpoints.baseUrl;
  String _id(String v) => Uri.encodeComponent(v.trim());
  Future<String> _token() async =>
      (await SessionService.getIdToken())?.trim() ?? '';

  /// Null when the account is not a boxer.
  Future<BoxingDetails?> boxing(String userId) async {
    final r = await _api.get(
      '$_base/social/profiles/${_id(userId)}/boxing',
      accessToken: await _token(),
    );
    final b = r['boxer'];
    return b is Map
        ? BoxingDetails.fromJson(Map<String, dynamic>.from(b))
        : null;
  }

  Future<List<FightResult>> fights(String userId) async {
    final uri = Uri.parse(
      ApiEndpoints.boxerMatchHistory,
    ).replace(queryParameters: {'userId': userId});
    final r = await _api.get(uri.toString(), accessToken: await _token());
    final list = r['history'];
    return list is List
        ? list
              .whereType<Map>()
              .map((e) => FightResult.fromJson(Map<String, dynamic>.from(e)))
              .toList()
        : const [];
  }

  Future<List<ActivityItem>> activity(String userId) async {
    final r = await _api.get(
      '$_base/social/profiles/${_id(userId)}/activity',
      accessToken: await _token(),
    );
    final list = r['activity'];
    return list is List
        ? list
              .whereType<Map>()
              .map((e) => ActivityItem.fromJson(Map<String, dynamic>.from(e)))
              .toList()
        : const [];
  }

  Future<EngagementStats> stats(String userId) async {
    final r = await _api.get(
      '$_base/social/profiles/${_id(userId)}/stats',
      accessToken: await _token(),
    );
    return EngagementStats.fromJson(r['stats']);
  }

  /// Owner-only edit of height, weight (value + KG/LB), class, stance, etc.
  Future<void> updateBoxerDetails(Map<String, dynamic> changes) async {
    await _api.put(
      '$_base/boxers/profile/details',
      accessToken: await _token(),
      body: changes,
    );
  }

  void dispose() => _api.close();
}
