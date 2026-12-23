import 'package:flutter/material.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/localization/app_locale.dart';
import '../../core/network/api_client.dart';
import '../../core/services/session_service.dart';
import '../../core/services/viewer.dart';
import '../../core/theme/app_colors.dart';
import '../../core/ui/brio_art.dart';
import '../../core/ui/brio_ui.dart';
import '../events/models/brio_event.dart';
import '../events/services/event_service.dart';
import '../notifications/models/brio_notification.dart';
import '../notifications/screens/notifications_screen.dart';
import '../notifications/services/badge_counts.dart';
import '../notifications/services/notification_service.dart';
import '../profile/profile_models.dart';
import '../profile/profile_service.dart';
import '../social/models/social_post.dart';
import '../social/services/social_service.dart';
import '../trainer/services/trainer_pending_counts.dart';

/// A shortcut tile on the dashboard. The role home screen supplies these so
/// each opens the right tab or screen.
class DashboardLink {
  const DashboardLink({
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int badge;
}

/// The four-square button in the top-right opens this: what needs action,
/// real counts, recent activity and quick links. Not a copy of the profile.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.links,
    this.onOpenProfile,
    this.onOpenMessages,
    this.onOpenSparring,
    this.onOpenEvents,
    this.onOpenSafety,
    this.onOpenApprovals,
    this.onOpenBoxers,
  });

  final List<DashboardLink> links;
  final VoidCallback? onOpenProfile;
  final VoidCallback? onOpenMessages;
  final VoidCallback? onOpenSparring;
  final VoidCallback? onOpenEvents;
  final VoidCallback? onOpenSafety;
  final VoidCallback? onOpenApprovals;

  /// Trainer/gym roster (GT-UAT-004: pending team requests open it).
  final VoidCallback? onOpenBoxers;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _notifications = NotificationService();
  final _social = SocialService();
  final _profiles = ProfileService();
  final _events = EventService();
  final _api = ApiClient();

  NotificationResult? _alerts;
  SocialProfile? _me;
  EngagementStats? _stats;
  BoxingDetails? _boxing;
  int? _pendingSparring;
  int? _pendingApprovals;
  int? _teamRequests;
  List<BrioEvent>? _myEvents;
  bool _loading = true;

  String get _role => Viewer.role;
  bool get _isBoxer => _role == 'BOXER';
  bool get _isPromoter => _role == 'ORGANIZER' || _role == 'PROMOTER';
  bool get _isTrainer => _role == 'TRAINER';

  @override
  void initState() {
    super.initState();
    BadgeCounts.instance.addListener(_onBadges);
    _load();
  }

  // BR-UAT-002: the Panel repaints whenever the header bell changes.
  void _onBadges() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    BadgeCounts.instance.removeListener(_onBadges);
    _notifications.dispose();
    _social.dispose();
    _profiles.dispose();
    _events.dispose();
    _api.close();
    super.dispose();
  }

  Future<T?> _try<T>(Future<T> future) async {
    try {
      return await future;
    } catch (error) {
      debugPrint('BRIO_DASHBOARD_PART_FAILED: $error');
      return null;
    }
  }

  Future<String> _token() async =>
      (await SessionService.getIdToken())?.trim() ?? '';

  Future<int> _countPendingSparring() async {
    final r = await _api.get(
      ApiEndpoints.matchRequests,
      accessToken: await _token(),
    );
    final received = r['received'];
    if (received is! List) return 0;
    return received
        .whereType<Map>()
        .where((m) => '${m['status']}'.toUpperCase() == 'PENDING')
        .length;
  }

  Future<void> _load() async {
    final me = Viewer.userId;
    final none = Future<Object?>.value(null);
    final results = await Future.wait<Object?>([
      _try<Object?>(_notifications.list()),
      _try<Object?>(_social.getProfile(me)),
      _try<Object?>(_profiles.stats(me)),
      _isBoxer ? _try<Object?>(_profiles.boxing(me)) : none,
      _isBoxer ? _try<Object?>(_countPendingSparring()) : none,
      _isTrainer
          ? _try<Object?>(TrainerPendingCounts.instance.refresh())
          : none,
      _isPromoter ? _try<Object?>(_events.getMyEvents()) : none,
    ]);
    if (!mounted) return;
    setState(() {
      _alerts = results[0] as NotificationResult?;
      _me = results[1] as SocialProfile?;
      _stats = results[2] as EngagementStats?;
      _boxing = results[3] as BoxingDetails?;
      _pendingSparring = results[4] as int?;
      if (_isTrainer) {
        // GT-UAT-004: same numbers as the bottom-bar badges and the lists.
        final counts = TrainerPendingCounts.instance;
        _pendingApprovals = counts.approvals;
        _teamRequests = counts.teamRequests;
      }
      _myEvents = results[6] as List<BrioEvent>?;
      _loading = false;
    });
    final alerts = _alerts;
    if (alerts != null) {
      BadgeCounts.instance.set(
        alerts: alerts.unreadAlerts,
        messages: alerts.unreadMessages,
      );
    }
  }

  // PR-UAT-V4-004 / BR-UAT-002: one shared source with the header bell
  // and messages icon, so the numbers can never drift apart.
  int get _unreadMessages => BadgeCounts.instance.messages;

  int get _unreadAlerts => BadgeCounts.instance.alerts;

  void _openNotifications() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()),
    );
    _load();
  }

  /// Pops the dashboard first, then runs a shell action (tab switch).
  void _go(VoidCallback? action) {
    if (action == null) return;
    Navigator.of(context).maybePop();
    action();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _header()),
            if (_loading)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                sliver: SliverList.list(
                  children: [
                    ..._actionCards(),
                    const SizedBox(height: 6),
                    BrioSectionTitle(tr('Engagement', 'Interacción')),
                    _metrics(),
                    if (_isPromoter) ...[
                      const SizedBox(height: 18),
                      BrioSectionTitle(
                        tr('Your events', 'Tus eventos'),
                        action: tr('See all', 'Ver todos'),
                        onAction: () => _go(widget.onOpenEvents),
                      ),
                      _eventSummary(),
                    ],
                    const SizedBox(height: 18),
                    BrioSectionTitle(tr('Quick access', 'Acceso rápido')),
                    _links(),
                    const SizedBox(height: 18),
                    BrioSectionTitle(
                      tr('Recent activity', 'Actividad reciente'),
                      action: tr('All', 'Todo'),
                      onAction: _openNotifications,
                    ),
                    _recent(),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    final me = _me;
    return BrioArtPanel(
      motif: _isBoxer ? BrioArtMotif.gloves : BrioArtMotif.ring,
      padding: EdgeInsets.zero,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 16, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconButton(
                tooltip: tr('Back', 'Atrás'),
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 10),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => _go(widget.onOpenProfile),
                      child: BrioAvatar(
                        name: me?.author.displayName ?? Viewer.displayName,
                        url: me?.author.avatarUrl ?? Viewer.avatarUrl,
                        radius: 26,
                        ring: true,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          BrioText(
                            tr('Dashboard', 'Panel'),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          BrioText(
                            me?.author.displayName ?? Viewer.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Things waiting on the user, most urgent first. Only shown when > 0.
  List<Widget> _actionCards() {
    final cards = <Widget>[];
    void add(
      IconData icon,
      String title,
      String body,
      VoidCallback onTap,
      Color color,
    ) {
      cards.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: BrioCard(
            onTap: onTap,
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(icon, color: color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      BrioText(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      BrioText(
                        body,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textMuted,
                ),
              ],
            ),
          ),
        ),
      );
    }

    final sparring = _pendingSparring ?? 0;
    if (sparring > 0) {
      add(
        Icons.sports_mma_rounded,
        tr(
          '$sparring sparring request${sparring == 1 ? '' : 's'}',
          '$sparring solicitud${sparring == 1 ? '' : 'es'} de sparring',
        ),
        tr('Waiting for your answer', 'Esperando tu respuesta'),
        () => _go(widget.onOpenSparring),
        AppColors.primary,
      );
    }
    final team = _teamRequests ?? 0;
    if (team > 0) {
      add(
        Icons.group_add_outlined,
        tr(
          '$team team request${team == 1 ? '' : 's'}',
          '$team solicitud${team == 1 ? '' : 'es'} de equipo',
        ),
        tr(
          'Boxers want to join your team',
          'Boxeadores quieren unirse a tu equipo',
        ),
        () => _go(widget.onOpenBoxers),
        AppColors.primary,
      );
    }
    final approvals = _pendingApprovals ?? 0;
    if (approvals > 0) {
      add(
        Icons.how_to_reg_rounded,
        tr(
          '$approvals approval${approvals == 1 ? '' : 's'} pending',
          '$approvals aprobación${approvals == 1 ? '' : 'es'} pendiente${approvals == 1 ? '' : 's'}',
        ),
        tr(
          'Your boxers need your OK',
          'Tus boxeadores necesitan tu aprobación',
        ),
        () => _go(widget.onOpenApprovals),
        AppColors.primary,
      );
    }
    if (_unreadMessages > 0) {
      add(
        Icons.mail_rounded,
        tr(
          '$_unreadMessages unread message${_unreadMessages == 1 ? '' : 's'}',
          '$_unreadMessages mensaje${_unreadMessages == 1 ? '' : 's'} sin leer',
        ),
        tr('Open your conversations', 'Abre tus conversaciones'),
        () => _go(widget.onOpenMessages),
        AppColors.primary,
      );
    }
    final missing = _boxing?.missingForMatching ?? const <String>[];
    if (missing.isNotEmpty) {
      add(
        Icons.trending_up_rounded,
        tr('Complete your profile', 'Completa tu perfil'),
        tr(
          'More visibility and more accurate sparring and match suggestions.',
          'Más visibilidad y sugerencias de sparring y combates más precisas.',
        ),
        () => _go(widget.onOpenProfile),
        AppColors.success,
      );
    }
    if (cards.isEmpty) {
      cards.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: BrioCard(
            child: Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.success,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: BrioText(
                    tr('You’re all caught up.', 'Estás al día.'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return cards;
  }

  Widget _metrics() {
    final me = _me;
    final s = _stats;
    Widget tile(
      String value,
      String label,
      IconData icon, {
      VoidCallback? onTap,
    }) => Expanded(
      child: BrioCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        child: Column(
          children: [
            Icon(icon, size: 20, color: AppColors.primary),
            const SizedBox(height: 6),
            BrioText(
              value,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            BrioFitText(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
    String v(int? n) => n == null ? '—' : '$n';
    return Column(
      children: [
        Row(
          children: [
            tile(
              v(me?.followerCount),
              tr('Followers', 'Seguidores'),
              Icons.group_outlined,
              onTap: () => _go(widget.onOpenProfile),
            ),
            const SizedBox(width: 10),
            tile(
              v(s?.likesReceived),
              tr('Likes received', 'Me gusta recibidos'),
              Icons.favorite_border_rounded,
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            tile(
              v(s?.profileViews),
              tr('Profile views', 'Visitas al perfil'),
              Icons.visibility_outlined,
            ),
            const SizedBox(width: 10),
            tile(
              v(me?.postCount),
              tr('Posts', 'Publicaciones'),
              Icons.grid_view_rounded,
              onTap: () => _go(widget.onOpenProfile),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8, left: 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: BrioText(
              tr(
                'Profile views are counted from this update onward. Post views are not tracked yet.',
                'Las visitas al perfil se cuentan desde esta actualización. Las vistas de publicaciones aún no se registran.',
              ),
              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          ),
        ),
      ],
    );
  }

  Widget _eventSummary() {
    final events = _myEvents;
    if (events == null) {
      return BrioCard(
        child: BrioText(
          tr(
            'Events could not be loaded.',
            'No se pudieron cargar los eventos.',
          ),
        ),
      );
    }
    final published = events
        .where((e) => e.isPublished || e.isInProgress)
        .length;
    final drafts = events.where((e) => e.isDraft).length;
    final registrations = events.fold<int>(
      0,
      (sum, e) => sum + e.statistics.registrationCount,
    );
    final upcoming = events
        .where((e) => !e.isDraft && !e.isCompleted && !e.isCancelled)
        .take(3)
        .toList();
    return Column(
      children: [
        BrioCard(
          onTap: () => _go(widget.onOpenEvents),
          child: Row(
            children: [
              Expanded(
                child: BrioStat(
                  value: '$published',
                  label: tr('Published', 'Publicados'),
                ),
              ),
              Expanded(
                child: BrioStat(
                  value: '$drafts',
                  label: tr('Drafts', 'Borradores'),
                ),
              ),
              Expanded(
                child: BrioStat(
                  value: '$registrations',
                  label: tr('Registrations', 'Inscripciones'),
                ),
              ),
            ],
          ),
        ),
        for (final e in upcoming)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: BrioCard(
              onTap: () => _go(widget.onOpenEvents),
              child: Row(
                children: [
                  const Icon(Icons.event_rounded, color: AppColors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        BrioText(
                          e.eventName,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        BrioText(
                          '${e.schedule.eventDate} · ${tr('${e.statistics.registrationCount} registered', '${e.statistics.registrationCount} inscritos')}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _links() {
    final links = [
      DashboardLink(
        icon: Icons.notifications_none_rounded,
        label: tr('Notifications', 'Notificaciones'),
        badge: _unreadAlerts,
        onTap: _openNotifications,
      ),
      ...widget.links,
    ];
    return GridView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 150,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent: 104,
      ),
      children: [
        for (final l in links)
          BrioCard(
            onTap: l.onTap,
            padding: const EdgeInsets.all(10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Badge(
                  isLabelVisible: l.badge > 0,
                  label: Text(badgeLabel(l.badge) ?? ''),
                  child: Icon(l.icon, color: AppColors.primary, size: 24),
                ),
                const SizedBox(height: 8),
                BrioFitText(
                  l.label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _recent() {
    final items = (_alerts?.notifications ?? const <BrioNotification>[])
        .take(5)
        .toList();
    if (items.isEmpty) {
      return BrioCard(
        child: BrioText(
          tr('No recent activity yet.', 'Aún no hay actividad reciente.'),
          style: const TextStyle(color: AppColors.textSecondary),
        ),
      );
    }
    return BrioCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final n in items)
            ListTile(
              onTap: () => openNotificationTarget(context, n),
              leading: Icon(notificationIcon(n.type), color: AppColors.primary),
              title: BrioText(
                notificationTitle(n),
                style: TextStyle(
                  fontWeight: n.isRead ? FontWeight.w600 : FontWeight.w800,
                  fontSize: 13.5,
                ),
              ),
              subtitle: BrioText(
                brioTimeAgo(n.createdAt),
                style: const TextStyle(fontSize: 11.5),
              ),
              trailing: n.isRead
                  ? null
                  : Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
            ),
        ],
      ),
    );
  }
}
