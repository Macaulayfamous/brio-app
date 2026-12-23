import 'package:flutter/material.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/services/viewer.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/ui/brio_ui.dart';
import '../../event_documents/screens/event_documents_screen.dart';
import '../../events/screens/boxer/boxer_event_detail_screen.dart';
import '../../events/screens/organizer/organizer_event_detail_screen.dart';
import '../../events/screens/organizer/event_registrations_screen.dart';
import '../../events/screens/trainer/trainer_event_match_approvals_screen.dart';
import '../../trainer/screens/trainer_match_approvals_screen.dart';
import '../../events/services/event_service.dart';
import '../../trainer_relationships/screens/trainer_relationships_screen.dart';
import '../services/badge_counts.dart';
import '../../matchmaking/screens/match_requests_screen.dart';
import '../../messaging/screens/messages_screen.dart';
import '../../social/screens/social_feed_screen.dart';
import '../models/brio_notification.dart';
import '../services/notification_service.dart';

/// In-app notification centre (no push yet). Each alert names who did it and
/// opens the right profile, conversation, post, request or event.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _service = NotificationService();
  NotificationResult? _result;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final r = await _service.list();
      // BR-UAT-002: the bell and the Panel follow what this list shows.
      BadgeCounts.instance.set(
        alerts: r.unreadAlerts,
        messages: r.unreadMessages,
      );
      if (mounted) {
        setState(() {
          _result = r;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _markAllRead() async {
    BadgeCounts.instance.set(
      alerts: 0,
      messages: BadgeCounts.instance.messages,
    );
    try {
      await _service.markAllRead();
    } finally {
      await _refresh();
      BadgeCounts.instance.refresh();
    }
  }

  Future<void> _open(BrioNotification n) async {
    if (!n.isRead) {
      // GT-UAT-004 / BR-UAT-002: reading one alert lowers both counts by
      // one straight away; the server number follows.
      final badges = BadgeCounts.instance;
      badges.set(alerts: badges.alerts - 1, messages: badges.messages);
      await _service.markRead(n.notificationKey).catchError((_) {});
      BadgeCounts.instance.refresh();
    }
    if (!mounted) return;
    await openNotificationTarget(context, n);
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: BrioText(tr('Notifications', 'Notificaciones')),
        actions: [
          if ((r?.unreadCount ?? 0) > 0)
            TextButton(
              onPressed: _markAllRead,
              child: BrioText(tr('Mark all read', 'Marcar como leídas')),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: r == null && !_failed
            ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
            : _failed
            ? ListView(
                children: [
                  BrioEmptyState(
                    icon: Icons.cloud_off_rounded,
                    title: tr(
                      'Could not load notifications',
                      'No se pudieron cargar las notificaciones',
                    ),
                    actionLabel: tr('Try again', 'Reintentar'),
                    onAction: _refresh,
                  ),
                ],
              )
            : r!.notifications.isEmpty
            ? ListView(
                children: [
                  BrioEmptyState(
                    title: tr('Nothing new', 'Nada nuevo'),
                    message: tr(
                      'Requests, approvals, documents and activity on your posts will show here.',
                      'Aquí verás solicitudes, aprobaciones, documentos y la actividad de tus publicaciones.',
                    ),
                  ),
                ],
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                itemCount: r.notifications.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final n = r.notifications[i];
                  return BrioCard(
                    onTap: () => _open(n),
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: n.isRead
                                ? AppColors.background
                                : AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            notificationIcon(n.type),
                            size: 20,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              BrioText(
                                notificationTitle(n),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: n.isRead
                                      ? FontWeight.w600
                                      : FontWeight.w800,
                                ),
                              ),
                              if (notificationBody(n).isNotEmpty) ...[
                                const SizedBox(height: 3),
                                BrioText(
                                  notificationBody(n),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 4),
                              BrioText(
                                brioTimeAgo(n.createdAt),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!n.isRead)
                          Container(
                            margin: const EdgeInsets.only(top: 6),
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}

IconData notificationIcon(String type) {
  final t = type.toUpperCase();
  if (t.startsWith('AFFILIATION')) return Icons.groups_2_outlined;
  if (t.startsWith('REGISTRATION') || t == 'BOXER_REGISTERED') {
    return Icons.how_to_reg_rounded;
  }
  if (t.startsWith('BOUT')) return Icons.sports_mma_rounded;
  if (t == 'POST_REPOST') return Icons.repeat_rounded;
  if (t == 'EVENT_RETENTION_NOTICE') return Icons.inventory_2_outlined;
  if (t.contains('FOLLOW')) return Icons.person_add_alt_1_rounded;
  if (t.contains('LIKE')) return Icons.favorite_rounded;
  if (t.contains('COMMENT') || t.contains('REPLY'))
    return Icons.mode_comment_rounded;
  if (t.contains('SPARRING') || t.contains('MATCH'))
    return Icons.sports_mma_rounded;
  if (t.contains('PAYMENT')) return Icons.payments_outlined;
  if (t.contains('MESSAGE')) return Icons.mail_rounded;
  if (t.contains('DOCUMENT') || t.contains('GUARDIAN')) {
    return Icons.verified_user_outlined;
  }
  if (t.contains('MODERATION')) return Icons.shield_outlined;
  if (t.contains('EVENT')) return Icons.event_rounded;
  return Icons.notifications_none_rounded;
}

/// Title in the selected language, built from the actor's name when known.
String notificationTitle(BrioNotification n) {
  // GT-UAT-005: server-sent Spanish text when available.
  if (n.titleEs != null) return tr(n.title, n.titleEs!);
  final who = (n.actorName ?? '').trim();
  switch (n.type.toUpperCase()) {
    case 'NEW_FOLLOWER':
      return who.isEmpty
          ? tr('New follower', 'Nuevo seguidor')
          : tr('$who started following you', '$who comenzó a seguirte');
    case 'POST_COMMENT':
      return who.isEmpty
          ? tr('New comment on your post', 'Nuevo comentario en tu publicación')
          : tr('$who commented on your post', '$who comentó tu publicación');
    case 'COMMENT_REPLY':
      return who.isEmpty
          ? tr('New reply to your comment', 'Nueva respuesta a tu comentario')
          : tr(
              '$who replied to your comment',
              '$who respondió a tu comentario',
            );
    case 'POST_LIKE':
      return who.isEmpty
          ? tr('New like on your post', 'Nuevo me gusta en tu publicación')
          : tr('$who liked your post', 'A $who le gustó tu publicación');
    case 'DIRECT_MESSAGE':
      return who.isEmpty
          ? tr('New message', 'Nuevo mensaje')
          : tr('Message from $who', 'Mensaje de $who');
    case 'SPARRING_REQUEST':
      return who.isEmpty
          ? tr('New sparring request', 'Nueva solicitud de sparring')
          : tr(
              '$who sent you a sparring request',
              '$who te envió una solicitud de sparring',
            );
  }
  return translateUi(n.title);
}

String notificationBody(BrioNotification n) {
  if (n.bodyEs != null) return tr(n.body, n.bodyEs!);
  switch (n.type.toUpperCase()) {
    case 'NEW_FOLLOWER':
    case 'POST_LIKE':
    case 'POST_COMMENT':
    case 'COMMENT_REPLY':
    case 'SPARRING_REQUEST':
      return tr('Tap to open', 'Toca para abrir');
    default:
      return translateUi(n.body);
  }
}

/// Opens what the alert is about. Missing or removed items fail gracefully.
Future<void> openNotificationTarget(
  BuildContext context,
  BrioNotification n,
) async {
  final id = (n.entityId ?? '').trim();
  final nav = Navigator.of(context);
  switch ((n.entityType ?? '').toUpperCase()) {
    // PR-UAT-V5-001: opens the boxer's document in the organizer's review
    // queue. The server re-checks that this account owns the event.
    case 'DOCUMENT_REVIEW':
      final docEventId = n.dataId('eventId');
      if (docEventId.isEmpty) return;
      final docRegistrationId = n.dataId('registrationId');
      await nav.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => EventDocumentsScreen(
            eventId: docEventId,
            registrationId: docRegistrationId.isEmpty
                ? null
                : docRegistrationId,
            organizerMode: true,
          ),
        ),
      );
      return;
    case 'REGISTRATION':
      final regEventId = n.dataId('eventId');
      if (regEventId.isEmpty) return;
      await nav.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => EventRegistrationsScreen(
            eventId: regEventId,
            eventName: '',
          ),
        ),
      );
      return;
    case 'AFFILIATION':
      await nav.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            backgroundColor: AppColors.background,
            appBar: AppBar(title: BrioText(tr('My boxers', 'Mis boxeadores'))),
            body: TrainerRelationshipsScreen(
              viewerRole: Viewer.role == 'BOXER' ? 'boxer' : 'trainer',
            ),
          ),
        ),
      );
      return;
    case 'EVENT_MATCH_APPROVAL':
      await nav.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const TrainerEventMatchApprovalsScreen(),
        ),
      );
      return;
    case 'PROFILE':
      if (id.isNotEmpty) await openBrioProfile(context, id);
      return;
    case 'POST':
      if (id.isNotEmpty) await openBrioPost(context, id);
      return;
    case 'CONVERSATION':
      final other = (n.actorUserId ?? '').trim();
      if (other.isNotEmpty) {
        await nav.push<void>(
          MaterialPageRoute<void>(
            builder: (_) => DirectChatScreen(
              targetUserId: other,
              currentUserId: Viewer.userId,
              displayName: n.actorName ?? tr('Conversation', 'Conversación'),
              role: '',
            ),
          ),
        );
      } else {
        await nav.push<void>(
          MaterialPageRoute<void>(
            builder: (_) => MessagesScreen(currentUserId: Viewer.userId),
          ),
        );
      }
      return;
    // BR-UAT-V6-005: trainers go straight to Direct fight approvals.
    case 'DIRECT_MATCH_APPROVAL':
      await nav.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const TrainerMatchApprovalsScreen(),
        ),
      );
      return;
    case 'MATCH_REQUEST':
      await nav.push<void>(
        MaterialPageRoute<void>(builder: (_) => const MatchRequestsScreen()),
      );
      return;
    case 'EVENT_DOCUMENT':
      if (id.isNotEmpty) {
        await nav.push<void>(
          MaterialPageRoute<void>(
            builder: (_) => EventDocumentsScreen(
              eventId: id,
              organizerMode: Viewer.role == 'ORGANIZER',
            ),
          ),
        );
      }
      return;
    case 'EVENT':
      if (id.isEmpty) return;
      final service = EventService();
      try {
        final event = await service.getEvent(id);
        await nav.push<void>(
          MaterialPageRoute<void>(
            builder: (_) => Viewer.role == 'ORGANIZER'
                ? OrganizerEventDetailScreen(initialEvent: event)
                : BoxerEventDetailScreen(event: event),
          ),
        );
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: BrioText(
                tr(
                  'This event is no longer available.',
                  'Este evento ya no está disponible.',
                ),
              ),
            ),
          );
        }
      } finally {
        service.dispose();
      }
      return;
  }
}
