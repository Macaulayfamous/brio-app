import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../models/brio_notification.dart';

class NotificationResult {
  const NotificationResult(
    this.notifications,
    this.unreadCount, {
    this.unreadAlerts = 0,
    this.unreadMessages = 0,
  });
  final List<BrioNotification> notifications;
  final int unreadCount;

  /// PR-UAT-V4-004: unread non-message notifications / unread direct
  /// messages, counted by the server across the whole inbox.
  final int unreadAlerts;
  final int unreadMessages;
}

class NotificationService {
  NotificationService({ApiClient? apiClient}) : _api = apiClient ?? ApiClient();
  final ApiClient _api;

  Future<String> _token() async =>
      (await SessionService.getIdToken())?.trim() ?? '';

  Future<NotificationResult> list() async {
    final response = await _api.get(
      ApiEndpoints.notifications,
      accessToken: await _token(),
    );
    final all = (response['notifications'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (item) => BrioNotification.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
    // BR-UAT-002: direct messages have their own icon and counter, so the
    // Notifications list shows alerts only and matches the bell.
    bool isMessage(BrioNotification n) =>
        n.type.toUpperCase() == 'DIRECT_MESSAGE';
    final items = all.where((n) => !isMessage(n)).toList();
    final messages =
        (response['unreadMessages'] as num?)?.toInt() ??
        all.where((n) => !n.isRead && isMessage(n)).length;
    final alerts =
        (response['unreadAlerts'] as num?)?.toInt() ??
        items.where((n) => !n.isRead).length;
    return NotificationResult(
      items,
      alerts,
      unreadAlerts: alerts,
      unreadMessages: messages,
    );
  }

  Future<void> markRead(String notificationKey) async {
    await _api.put(
      ApiEndpoints.readNotification(notificationKey),
      accessToken: await _token(),
    );
  }

  Future<void> markAllRead() async {
    await _api.put(
      ApiEndpoints.readAllNotifications,
      accessToken: await _token(),
    );
  }

  void dispose() => _api.close();
}
