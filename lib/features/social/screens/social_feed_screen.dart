import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../boxer/services/boxer_service.dart';
import '../../boxer/models/boxer_profile.dart';
import '../../events/models/brio_event.dart';
import '../../events/screens/boxer/boxer_event_detail_screen.dart';
import '../../events/screens/organizer/organizer_event_detail_screen.dart';
import '../../events/services/event_service.dart';
import '../../messaging/screens/messages_screen.dart';
import '../../notifications/screens/notifications_screen.dart';
import '../../notifications/services/badge_counts.dart';
import '../models/social_post.dart';
import '../services/post_upload_controller.dart';
import '../services/social_service.dart';

import '../../../core/localization/app_locale.dart';
import '../../safety/models/safety_report.dart';
import '../../safety/screens/report_content_sheet.dart';
import '../../safety/services/safety_service.dart';
import '../../../core/services/viewer.dart';
import '../../../core/services/session_service.dart';
import '../../../core/services/biometric_service.dart';
import '../../../core/ui/brio_art.dart';
import '../../../core/ui/brio_ui.dart';
import '../../../core/ui/responsive.dart';
import '../../profile/boxing_details_screen.dart';
import '../../profile/profile_models.dart';
import '../../profile/profile_service.dart';
import '../../search/global_search_screen.dart';
import '../../../core/widgets/app_snackbar.dart';

part 'unified_profile.dart';

class SocialFeedIdentity {
  const SocialFeedIdentity({
    required this.userId,
    required this.displayName,
    required this.role,
    this.avatarUrl,
  });
  final String userId;
  final String displayName;
  final String role;
  final String? avatarUrl;
}

class SocialFeedScreen extends StatefulWidget {
  SocialFeedScreen({
    required BoxerProfile profile,
    required this.onRefreshProfile,
    this.events = const <BrioEvent>[],
    this.onOpenDashboard,
    this.onOpenMyProfile,
    this.scrollToTop,
    this.homeTabs,
    super.key,
  }) : identity = SocialFeedIdentity(
         userId: profile.userId,
         displayName: profile.displayName,
         role: profile.role,
         avatarUrl: profile.profileImageUrl,
       );

  const SocialFeedScreen.forIdentity({
    required this.identity,
    required this.onRefreshProfile,
    this.events = const <BrioEvent>[],
    this.onOpenDashboard,
    this.onOpenMyProfile,
    this.scrollToTop,
    this.homeTabs,
    super.key,
  });

  /// BRIO-ECOM RF-005: Community / Events / BRIO Shop tabs shown under the
  /// header. With them, Events has its own tab, so the feed keeps only
  /// For you / Following.
  final Widget? homeTabs;

  final SocialFeedIdentity identity;
  final Future<void> Function() onRefreshProfile;
  final List<BrioEvent> events;
  final VoidCallback? onOpenDashboard;

  /// Header avatar: opens the signed-in person's profile.
  final VoidCallback? onOpenMyProfile;

  /// Bumped by the home screen when Home is tapped while already on Home.
  final ValueListenable<int>? scrollToTop;

  @override
  State<SocialFeedScreen> createState() => _SocialFeedScreenState();
}

class _SocialFeedScreenState extends State<SocialFeedScreen> {
  late final SocialService _service;
  final _scrollController = ScrollController();
  List<SocialPost> _posts = [];
  String? _nextCursor;
  bool _loading = true;
  bool _loadingMore = false;
  Set<String> _following = <String>{};
  String? _error;
  StreamSubscription<SocialPost>? _createdSubscription;

  /// 0 = For you, 1 = Following, 2 = Events.
  int _tab = 0;
  List<BrioEvent> _events = const <BrioEvent>[];

  @override
  void initState() {
    super.initState();
    _service = SocialService();
    _createdSubscription = PostUploadController.instance.created.listen(
      _onPostCreated,
    );
    _scrollController.addListener(_onScroll);
    widget.scrollToTop?.addListener(_jumpToTop);
    BadgeCounts.instance.start();
    Viewer.avatarRevision.addListener(_onAvatarChanged);
    _load();
  }

  /// Second tap on Home: back to the first item, no reload (UAT-007).
  void _jumpToTop() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _createdSubscription?.cancel();
    Viewer.avatarRevision.removeListener(_onAvatarChanged);
    widget.scrollToTop?.removeListener(_jumpToTop);
    _scrollController.dispose();
    _service.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.extentAfter < 400 &&
        !_loadingMore &&
        _nextCursor != null) {
      _loadMore();
    }
  }

  /// New profile picture: reload quietly so my posts show it too.
  void _onAvatarChanged() {
    if (mounted) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _posts.isEmpty;
      _error = null;
    });
    try {
      unawaited(_loadEvents());
      final results = await Future.wait<dynamic>([
        _service.getFeed(),
        _service.getFollowingIds(),
      ]);
      final page = results[0] as SocialFeedPage;
      final following = results[1] as Set<String>;
      if (!mounted) return;
      setState(() {
        _posts = page.posts;
        _nextCursor = page.nextCursor;
        _following = following;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    final cursor = _nextCursor;
    if (cursor == null) return;
    setState(() => _loadingMore = true);
    try {
      final page = await _service.getFeed(cursor: cursor);
      if (mounted)
        setState(() {
          _posts.addAll(page.posts);
          _nextCursor = page.nextCursor;
        });
    } catch (error) {
      // Keep the current timeline uninterrupted. A later scroll or refresh can
      // retry pagination without replacing visible posts with an error state.
      debugPrint('BRIO_FEED_PAGINATION_FAILED: $error');
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _compose({bool media = false}) async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _CreatePostScreen(
          service: _service,
          profile: widget.identity,
          openMediaChooser: media,
        ),
      ),
    );
    // The post uploads in the background; it is added at the top when the
    // server confirms it (see _onPostCreated). Jump up so it is seen.
    if (created == true) _jumpToTop();
  }

  void _onPostCreated(SocialPost post) {
    if (!mounted) return;
    setState(() {
      _posts.removeWhere((item) => item.postId == post.postId);
      _posts.insert(0, post);
      // Feed tabs: show the new post on For you.
      if (_tab == 2) _tab = 0;
    });
  }

  /// PR-UAT-V3-001: published events arrive as real feed posts (newest at
  /// the top), so For you is simply the timeline. The Events tab lists
  /// every upcoming and live public event, for every role.
  List<Object> _visibleFeed() {
    switch (_tab) {
      case 1:
        return _posts
            .where(
              (post) =>
                  _following.contains(post.author.userId) ||
                  post.author.userId == widget.identity.userId,
            )
            .toList();
      case 2:
        final events = _events.isNotEmpty ? _events : widget.events;
        return events.where((event) => !event.isDraft).toList();
      default:
        return _posts;
    }
  }

  /// Events for the Events tab. Failures keep the current list.
  Future<void> _loadEvents() async {
    final service = EventService();
    try {
      final results = await service.exploreEvents(feed: true);
      final byId = <String, BrioEvent>{
        for (final event in results)
          if (!event.isDraft) event.eventId: event,
      };
      final list = byId.values.toList()
        ..sort((a, b) {
          final rank = _eventRank(a).compareTo(_eventRank(b));
          if (rank != 0) return rank;
          return a.schedule.eventDate.compareTo(b.schedule.eventDate);
        });
      if (mounted) setState(() => _events = list);
    } catch (error) {
      debugPrint('BRIO_FEED_EVENTS_FAILED: $error');
    } finally {
      service.dispose();
    }
  }

  /// Live first, then open for registration, then other upcoming, then past.
  int _eventRank(BrioEvent event) {
    if (event.isInProgress) return 0;
    if (event.isCompleted || event.isCancelled) return 3;
    if (event.registration.isOpen) return 1;
    return 2;
  }

  @override
  Widget build(BuildContext context) {
    final feed = _visibleFeed();
    final baseTheme = Theme.of(context);
    return Theme(
      data: baseTheme.copyWith(
        textTheme: GoogleFonts.montserratTextTheme(baseTheme.textTheme),
        primaryTextTheme: GoogleFonts.montserratTextTheme(
          baseTheme.primaryTextTheme,
        ),
      ),
      child: ColoredBox(
        color: AppColors.background,
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            await Future.wait([_load(), widget.onRefreshProfile()]);
          },
          child: CustomScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverAppBar(
                floating: true,
                snap: true,
                toolbarHeight: 62,
                titleSpacing: 18,
                backgroundColor: AppColors.white,
                surfaceTintColor: AppColors.white,
                title: Row(
                  children: [
                    Image.asset(
                      'assets/branding/brio_mark.png',
                      width: 30,
                      height: 30,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(width: 10),
                    // UAT V2-001: the BRIO wordmark in brand blue, as in
                    // the approved earlier design.
                    const BrioText(
                      'BRIMX',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.6,
                      ),
                    ),
                  ],
                ),
                actions: [
                  // PR-UAT-V4-004: unread counts, same source as the Panel.
                  ListenableBuilder(
                    listenable: BadgeCounts.instance,
                    builder: (context, _) => Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _BarButton(
                          tooltip: tr('Notifications', 'Notificaciones'),
                          icon: Icons.notifications_none_rounded,
                          badge: BadgeCounts.instance.alerts,
                          onTap: () async {
                            await Navigator.of(context).push<void>(
                              MaterialPageRoute<void>(
                                builder: (_) => const NotificationsScreen(),
                              ),
                            );
                            BadgeCounts.instance.refresh();
                          },
                        ),
                        _BarButton(
                          tooltip: translateUi('Messages'),
                          icon: Icons.chat_bubble_outline_rounded,
                          badge: BadgeCounts.instance.messages,
                          onTap: () async {
                            await Navigator.of(context).push<void>(
                              MaterialPageRoute<void>(
                                builder: (_) => MessagesScreen(
                                  currentUserId: widget.identity.userId,
                                ),
                              ),
                            );
                            BadgeCounts.instance.refresh();
                          },
                        ),
                      ],
                    ),
                  ),
                  if (widget.onOpenDashboard != null)
                    _BarButton(
                      tooltip: translateUi('Dashboard'),
                      icon: Icons.grid_view_rounded,
                      onTap: widget.onOpenDashboard!,
                      brand: true,
                    ),
                  if (widget.onOpenMyProfile != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: widget.onOpenMyProfile,
                        child: Tooltip(
                          message: tr('My profile', 'Mi perfil'),
                          child: ValueListenableBuilder<int>(
                            valueListenable: Viewer.avatarRevision,
                            builder: (context, revision, _) => _Avatar(
                              name: widget.identity.displayName,
                              url: revision > 0
                                  ? Viewer.avatarUrl
                                  : widget.identity.avatarUrl,
                              radius: 20,
                            ),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(width: 14),
                ],
                bottom: widget.homeTabs == null
                    ? PreferredSize(
                        preferredSize: const Size.fromHeight(45),
                        child: _FeedTabs(
                          index: _tab,
                          onChanged: (index) => setState(() => _tab = index),
                        ),
                      )
                    : PreferredSize(
                        preferredSize: const Size.fromHeight(46 + 45),
                        child: Column(
                          children: [
                            widget.homeTabs!,
                            _FeedTabs(
                              index: _tab,
                              showEvents: false,
                              onChanged: (index) =>
                                  setState(() => _tab = index),
                            ),
                          ],
                        ),
                      ),
              ),
              // GT-UAT-009: global search entry on Home, every role.
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    brioContentInset(context) + 14,
                    10,
                    brioContentInset(context) + 14,
                    2,
                  ),
                  child: Material(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => const GlobalSearchScreen(),
                        ),
                      ),
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.divider),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.search_rounded,
                              size: 20,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: BrioText(
                                tr(
                                  'Search boxers, trainers, gyms, promoters, events',
                                  'Buscar boxeadores, entrenadores, gimnasios, promotores, eventos',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: _Composer(
                  inset: brioContentInset(context),
                  profile: widget.identity,
                  onTap: _compose,
                  onMedia: () => _compose(media: true),
                  onAvatar: widget.onOpenMyProfile,
                ),
              ),
              if (_loading)
                SliverList.builder(
                  itemCount: 3,
                  itemBuilder: (_, index) =>
                      _FeedSkeletonCard(compact: index.isOdd),
                )
              else if (_error != null)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _Message(
                    icon: Icons.cloud_off_outlined,
                    title: 'Could not load your BRIMX feed',
                    detail: _error!,
                    action: _load,
                  ),
                )
              else if (feed.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _tab == 0
                      ? _Message(
                          icon: Icons.dynamic_feed_outlined,
                          title: 'Your feed is ready',
                          detail:
                              'Be the first to share training, a fight update or a proud moment.',
                          action: _compose,
                          actionLabel: 'Create first post',
                        )
                      : _Message(
                          icon: _tab == 1
                              ? Icons.group_outlined
                              : Icons.event_outlined,
                          title: _tab == 1
                              ? 'Nothing from people you follow yet'
                              : 'No events right now',
                          detail: _tab == 1
                              ? 'Follow boxers, trainers and promoters to see their posts here.'
                              : 'New events will show here as soon as they are published.',
                        ),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.symmetric(
                    horizontal: brioContentInset(context),
                  ),
                  sliver: SliverList.builder(
                    itemCount: feed.length,
                    itemBuilder: (context, index) {
                      final item = feed[index];
                      if (item is BrioEvent) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                          child: _EventFeedCard(event: item),
                        );
                      }
                      final post = item as SocialPost;
                      return _PostCard(
                        post: post,
                        service: _service,
                        viewerUserId: widget.identity.userId,
                        viewerDisplayName: widget.identity.displayName,
                        following: _following.contains(post.author.userId),
                        onFollowingChanged: (following) => setState(() {
                          if (following) {
                            _following.add(post.author.userId);
                          } else {
                            _following.remove(post.author.userId);
                          }
                        }),
                        onDeleted: () => setState(
                          () => _posts.removeWhere(
                            (item) => item.postId == post.postId,
                          ),
                        ),
                        onCommentAdded: _load,
                        onReposted: _load,
                        onOpenProfile: () => _openProfile(post.author.userId),
                      );
                    },
                  ),
                ),
              if (_loadingMore)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 16)),
            ],
          ),
        ),
      ),
    );
  }

  // No reload on return: the feed keeps its place (UAT-008).
  Future<void> _openProfile(String userId) => openBrioProfile(context, userId);
}

class _ConnectionsScreen extends StatefulWidget {
  const _ConnectionsScreen({
    required this.profileUserId,
    required this.viewerUserId,
    required this.kind,
    required this.service,
  });

  final String profileUserId;
  final String viewerUserId;
  final String kind;
  final SocialService service;

  @override
  State<_ConnectionsScreen> createState() => _ConnectionsScreenState();
}

class _ConnectionsScreenState extends State<_ConnectionsScreen> {
  final _searchController = TextEditingController();
  List<SocialAuthor>? _accounts;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
    _searchController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final accounts = await widget.service.getProfileConnections(
        widget.profileUserId,
        widget.kind,
      );
      if (mounted)
        setState(() {
          _accounts = accounts;
          _error = null;
        });
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  void _openProfile(SocialAuthor account) =>
      openBrioProfile(context, account.userId);

  void _message(SocialAuthor account) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => DirectChatScreen(
          targetUserId: account.userId,
          currentUserId: widget.viewerUserId,
          displayName: account.displayName,
          role: _role(account.role),
          avatarUrl: account.avatarUrl,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.kind == 'followers'
        ? tr('Followers', 'Seguidores')
        : tr('Following', 'Seguidos');
    final query = _searchController.text.trim().toLowerCase();
    final visible = (_accounts ?? const <SocialAuthor>[]).where((account) {
      return query.isEmpty ||
          account.displayName.toLowerCase().contains(query) ||
          account.role.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: BrioText(
          title,
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: tr('Search people', 'Buscar personas'),
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: query.isEmpty
                    ? null
                    : IconButton(
                        onPressed: _searchController.clear,
                        icon: const Icon(Icons.close_rounded),
                      ),
                fillColor: AppColors.surfaceMuted,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: _error != null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.cloud_off_outlined,
                          size: 42,
                          color: AppColors.primary,
                        ),
                        const SizedBox(height: 12),
                        BrioText(
                          tr(
                            'Could not load people.',
                            'No se pudieron cargar las personas.',
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: () => _load(),
                          child: BrioText(tr('Try again', 'Intentar de nuevo')),
                        ),
                      ],
                    ),
                  )
                : _accounts == null
                ? const _ProfileListSkeleton()
                : visible.isEmpty
                ? Center(
                    child: BrioText(
                      query.isEmpty
                          ? tr('No accounts yet.', 'Aún no hay cuentas.')
                          : tr(
                              'No matching accounts.',
                              'No hay cuentas coincidentes.',
                            ),
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.only(bottom: 24),
                    itemCount: visible.length,
                    separatorBuilder: (_, index) =>
                        const Divider(height: 1, indent: 84),
                    itemBuilder: (_, index) {
                      final account = visible[index];
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 7,
                        ),
                        leading: GestureDetector(
                          onTap: () => _openProfile(account),
                          child: _Avatar(
                            name: account.displayName,
                            url: account.avatarUrl,
                            radius: 25,
                          ),
                        ),
                        title: BrioText(
                          account.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        subtitle: BrioText(
                          _role(account.role),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        onTap: () => _openProfile(account),
                        trailing: account.userId == widget.viewerUserId
                            ? null
                            : OutlinedButton(
                                onPressed: () => _message(account),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(94, 40),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  side: const BorderSide(
                                    color: AppColors.border,
                                  ),
                                  foregroundColor: AppColors.primary,
                                  backgroundColor: AppColors.white,
                                ),
                                child: BrioText(tr('Message', 'Mensaje')),
                              ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _ProfilePageSkeleton extends StatelessWidget {
  const _ProfilePageSkeleton();
  @override
  Widget build(BuildContext context) => ListView(
    children: [
      Container(
        height: 220,
        color: AppColors.white,
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const CircleAvatar(
              radius: 46,
              backgroundColor: AppColors.surfaceMuted,
            ),
            const SizedBox(height: 18),
            Container(
              width: 180,
              height: 16,
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              width: 110,
              height: 11,
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      const _FeedSkeletonCard(compact: true),
      const _FeedSkeletonCard(compact: false),
    ],
  );
}

class _ProfileListSkeleton extends StatelessWidget {
  const _ProfileListSkeleton();
  @override
  Widget build(BuildContext context) => ListView.builder(
    itemCount: 8,
    itemBuilder: (_, index) => ListTile(
      leading: const CircleAvatar(backgroundColor: AppColors.surfaceMuted),
      title: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          width: 150,
          height: 12,
          decoration: BoxDecoration(
            color: AppColors.surfaceMuted,
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      subtitle: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          width: 90,
          height: 9,
          margin: const EdgeInsets.only(top: 7),
          decoration: BoxDecoration(
            color: AppColors.surfaceMuted,
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
    ),
  );
}

class _Composer extends StatelessWidget {
  const _Composer({
    this.inset = 0,
    required this.profile,
    required this.onTap,
    this.onMedia,
    this.onAvatar,
  });
  final double inset;
  final SocialFeedIdentity profile;
  final VoidCallback onTap;

  /// Opens the composer with Take photo / Record video / Library.
  final VoidCallback? onMedia;

  /// Opens the signed-in person's own profile.
  final VoidCallback? onAvatar;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(12 + inset, 12, 12 + inset, 6),
      child: Material(
        color: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.divider),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
            child: Row(
              children: [
                GestureDetector(
                  onTap: onAvatar,
                  child: _Avatar(
                    name: profile.displayName,
                    url: profile.avatarUrl,
                    radius: 19,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: BrioText(
                    tr(
                      'Share a training update…',
                      'Comparte tu entrenamiento…',
                    ),
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13.5,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: tr('Photo or video', 'Foto o video'),
                  onPressed: onMedia ?? onTap,
                  icon: const Icon(
                    Icons.photo_camera_outlined,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BarButton extends StatelessWidget {
  const _BarButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.brand = false,
    this.badge = 0,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  /// Unread count shown on the corner; hidden at 0, "99+" above 99.
  final int badge;

  /// The dashboard ("panel") button: blue circle with a gold icon (UAT V2-001).
  final bool brand;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 8),
    child: Tooltip(
      message: tooltip,
      child: Material(
        color: brand ? AppColors.primary : AppColors.background,
        shape: brand
            ? const CircleBorder()
            : RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: InkWell(
          customBorder: brand
              ? const CircleBorder()
              : RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Center(
              child: CountBadge(
                count: badge,
                child: Icon(
                  icon,
                  size: 21,
                  color: brand ? AppColors.brandGold : AppColors.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _FeedTabs extends StatelessWidget {
  const _FeedTabs({
    required this.index,
    required this.onChanged,
    this.showEvents = true,
  });

  final int index;
  final ValueChanged<int> onChanged;
  final bool showEvents;

  @override
  Widget build(BuildContext context) {
    final labels = [
      tr('For you', 'Para ti'),
      tr('Following', 'Siguiendo'),
      if (showEvents) tr('Events', 'Eventos'),
    ];
    return Container(
      height: 45,
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 24),
              child: InkWell(
                onTap: () => onChanged(i),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: i == index
                            ? AppColors.brandGold
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                  child: BrioText(
                    labels[i],
                    style: TextStyle(
                      color: i == index
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ImmersiveBrioFeed extends StatefulWidget {
  const _ImmersiveBrioFeed({
    required this.items,
    required this.initialIndex,
    required this.service,
    required this.viewerUserId,
    required this.following,
    required this.onChanged,
  });

  final List<Object> items;
  final int initialIndex;
  final SocialService service;
  final String viewerUserId;
  final Set<String> following;
  final Future<void> Function() onChanged;

  @override
  State<_ImmersiveBrioFeed> createState() => _ImmersiveBrioFeedState();
}

class _ImmersiveBrioFeedState extends State<_ImmersiveBrioFeed> {
  late final Set<String> _following;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex
        .clamp(0, widget.items.length - 1)
        .toInt();
    _following = {...widget.following};
  }

  void _move(int delta) {
    final next = (_currentIndex + delta)
        .clamp(0, widget.items.length - 1)
        .toInt();
    if (next != _currentIndex) setState(() => _currentIndex = next);
  }

  Future<void> _showItemPicker() async {
    final selected = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: const Color(0xFF0B0D14),
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * .72,
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
            itemCount: widget.items.length,
            separatorBuilder: (_, __) =>
                const Divider(color: Color(0xFF252A38), height: 1),
            itemBuilder: (_, index) {
              final item = widget.items[index];
              final isEvent = item is BrioEvent;
              final title = isEvent
                  ? (item as BrioEvent).eventName
                  : (item as SocialPost).author.displayName;
              final subtitle = isEvent
                  ? tr('Boxing event', 'Evento de boxeo')
                  : ((item as SocialPost).text.trim().isEmpty
                        ? tr('Media post', 'Publicación multimedia')
                        : (item as SocialPost).text.trim());
              return ListTile(
                selected: index == _currentIndex,
                selectedTileColor: const Color(0xFF121B35),
                leading: CircleAvatar(
                  backgroundColor: index == _currentIndex
                      ? AppColors.primary
                      : const Color(0xFF202536),
                  foregroundColor: index == _currentIndex
                      ? const Color(0xFF07101F)
                      : AppColors.white,
                  child: BrioText('${index + 1}'),
                ),
                title: BrioText(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: BrioText(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFFAEB6C8)),
                ),
                trailing: Icon(
                  isEvent
                      ? Icons.emoji_events_outlined
                      : Icons.dynamic_feed_outlined,
                  color: AppColors.white,
                ),
                onTap: () => Navigator.pop(sheetContext, index),
              );
            },
          ),
        ),
      ),
    );
    if (selected != null && mounted) setState(() => _currentIndex = selected);
  }

  Widget _selectedItem() {
    final item = widget.items[_currentIndex];
    if (item is BrioEvent) {
      return _ImmersiveEventPage(
        key: ValueKey<String>('event-${item.eventId}'),
        event: item,
      );
    }
    final post = item as SocialPost;
    final visibleAuthorId =
        post.originalPost != null && post.text.trim().isEmpty
        ? post.originalPost!.author.userId
        : post.author.userId;
    return _ImmersivePostPage(
      key: ValueKey<String>('post-${post.postId}'),
      post: post,
      service: widget.service,
      viewerUserId: widget.viewerUserId,
      following: _following.contains(visibleAuthorId),
      onFollowingChanged: (following) {
        setState(() {
          if (following) {
            _following.add(visibleAuthorId);
          } else {
            _following.remove(visibleAuthorId);
          }
        });
      },
      onChanged: widget.onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(
        textTheme: GoogleFonts.montserratTextTheme(Theme.of(context).textTheme),
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFF05060B),
        body: LayoutBuilder(
          builder: (context, constraints) {
            final viewportWidth = constraints.maxWidth;
            final viewportHeight = constraints.maxHeight;
            final compact = viewportWidth < 360;
            final edge = compact ? 8.0 : 12.0;

            return SizedBox(
              width: viewportWidth,
              height: viewportHeight,
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  Positioned.fromRect(
                    rect: Rect.fromLTWH(0, 0, viewportWidth, viewportHeight),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onVerticalDragEnd: (details) {
                        final velocity = details.primaryVelocity ?? 0;
                        if (velocity < -120) _move(1);
                        if (velocity > 120) _move(-1);
                      },
                      child: KeyedSubtree(
                        key: ValueKey<int>(_currentIndex),
                        child: _selectedItem(),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(edge, 6, edge, 0),
                        child: Row(
                          children: [
                            IconButton.filledTonal(
                              tooltip: tr('Back', 'Atrás'),
                              onPressed: () => Navigator.pop(context),
                              style: IconButton.styleFrom(
                                backgroundColor: const Color(0x99070815),
                                foregroundColor: AppColors.white,
                              ),
                              icon: const Icon(Icons.arrow_back_rounded),
                            ),
                            const Spacer(),
                            InkWell(
                              onTap: _showItemPicker,
                              borderRadius: BorderRadius.circular(30),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0x99070815),
                                  borderRadius: BorderRadius.circular(30),
                                ),
                                child: BrioText(
                                  '${_currentIndex + 1}/${widget.items.length}',
                                  style: const TextStyle(
                                    color: AppColors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: edge,
                    top:
                        MediaQuery.paddingOf(context).top + (compact ? 56 : 64),
                    child: Column(
                      children: [
                        IconButton.filled(
                          tooltip: tr('Previous', 'Anterior'),
                          onPressed: _currentIndex > 0 ? () => _move(-1) : null,
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xB3070815),
                            disabledBackgroundColor: const Color(0x55070815),
                            foregroundColor: AppColors.white,
                          ),
                          icon: const Icon(Icons.keyboard_arrow_up_rounded),
                        ),
                        const SizedBox(height: 6),
                        IconButton.filled(
                          tooltip: tr('Next', 'Siguiente'),
                          onPressed: _currentIndex < widget.items.length - 1
                              ? () => _move(1)
                              : null,
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xB3070815),
                            disabledBackgroundColor: const Color(0x55070815),
                            foregroundColor: AppColors.white,
                          ),
                          icon: const Icon(Icons.keyboard_arrow_down_rounded),
                        ),
                      ],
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

class _ImmersivePostPage extends StatefulWidget {
  const _ImmersivePostPage({
    super.key,
    required this.post,
    required this.service,
    required this.viewerUserId,
    required this.following,
    required this.onFollowingChanged,
    required this.onChanged,
  });

  final SocialPost post;
  final SocialService service;
  final String viewerUserId;
  final bool following;
  final ValueChanged<bool> onFollowingChanged;
  final Future<void> Function() onChanged;

  @override
  State<_ImmersivePostPage> createState() => _ImmersivePostPageState();
}

class _ImmersivePostPageState extends State<_ImmersivePostPage> {
  late bool _reacted;
  late int _reactionCount;
  bool _savingReaction = false;

  SocialPost get post => widget.post;

  @override
  void initState() {
    super.initState();
    _reacted = post.reactedByViewer;
    _reactionCount = post.reactionCount;
  }

  Future<void> _toggleReaction() async {
    if (_savingReaction) return;
    setState(() {
      _savingReaction = true;
      _reacted = !_reacted;
      _reactionCount = (_reactionCount + (_reacted ? 1 : -1))
          .clamp(0, 1 << 30)
          .toInt();
    });
    try {
      final result = await widget.service.toggleReaction(post.postId);
      if (mounted)
        setState(() {
          _reacted = result.reacted;
          _reactionCount = result.reactionCount;
        });
    } finally {
      if (mounted) setState(() => _savingReaction = false);
    }
  }

  Future<void> _comments() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      builder: (_) => _CommentsSheet(
        post: post,
        service: widget.service,
        viewerDisplayName: tr('BRIMX member', 'Miembro de BRIMX'),
        onOpenProfile: (userId) {
          Navigator.pop(context);
          openBrioProfile(context, userId);
        },
      ),
    );
    await widget.onChanged();
  }

  Future<void> _repost() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.white,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(
                Icons.repeat_rounded,
                color: AppColors.primary,
              ),
              title: BrioText(
                tr('Repost', 'Republicar'),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              onTap: () => Navigator.pop(sheetContext, 'repost'),
            ),
            ListTile(
              leading: const Icon(
                Icons.format_quote_rounded,
                color: AppColors.primary,
              ),
              title: BrioText(
                tr('Repost with your thoughts', 'Republicar con tu opinión'),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              onTap: () => Navigator.pop(sheetContext, 'quote'),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    var text = '';
    if (action == 'quote') {
      final quote = await Navigator.of(context).push<String>(
        MaterialPageRoute<String>(
          fullscreenDialog: true,
          builder: (_) => _QuoteRepostScreen(post: post),
        ),
      );
      if (quote == null || quote.trim().isEmpty) return;
      text = quote.trim();
    }
    await widget.service.repost(post.postId, text: text);
    await widget.onChanged();
    if (mounted) {
      AppSnackbar.auto(context, message: text.isEmpty
                ? tr(
                    'Reposted to your BRIMX feed.',
                    'Republicado en tu feed de BRIMX.',
                  )
                : tr('Quote repost published.', 'Cita republicada.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ownMedia = post.attachments
        .where((item) => item.available && item.mediaUrl != null)
        .toList();
    final originalMedia =
        post.originalPost?.attachments
            .where((item) => item.available && item.mediaUrl != null)
            .toList() ??
        const <SocialAttachment>[];
    final attachment = ownMedia.isNotEmpty
        ? ownMedia.first
        : (originalMedia.isNotEmpty ? originalMedia.first : null);
    final isSimpleRepost =
        post.originalPost != null && post.text.trim().isEmpty;
    final visibleAuthor = isSimpleRepost
        ? post.originalPost!.author
        : post.author;
    final visibleText = isSimpleRepost ? post.originalPost!.text : post.text;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (attachment == null)
          const _ImmersiveTextBackdrop()
        else if (attachment.isVideo)
          _FeedVideo(url: attachment.mediaUrl!, immersive: true)
        else
          Positioned.fill(
            child: ColoredBox(
              color: Colors.black,
              child: Image.network(
                attachment.mediaUrl!,
                width: double.infinity,
                height: double.infinity,
                fit: BoxFit.cover,
                alignment: Alignment.center,
                loadingBuilder: (_, child, progress) => progress == null
                    ? child
                    : const _ImmersiveMediaPlaceholder(),
                errorBuilder: (_, __, ___) => const _ImmersiveTextBackdrop(),
              ),
            ),
          ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0, .45, 1],
              colors: [Color(0x66000000), Color(0x05000000), Color(0xE6000000)],
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 72, 12, 22),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _Avatar(
                            name: visibleAuthor.displayName,
                            url: visibleAuthor.avatarUrl,
                            radius: 22,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                BrioText(
                                  visibleAuthor.displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                if (isSimpleRepost)
                                  BrioText(
                                    tr(
                                      'Reposted by ${post.author.displayName}',
                                      'Republicado por ${post.author.displayName}',
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFFD5E2FA),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (visibleAuthor.userId != widget.viewerUserId)
                            OutlinedButton(
                              onPressed: () async {
                                final next = !widget.following;
                                await widget.service.setFollowing(
                                  visibleAuthor.userId,
                                  next,
                                );
                                widget.onFollowingChanged(next);
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.white,
                                side: const BorderSide(color: AppColors.white),
                              ),
                              child: BrioText(
                                widget.following
                                    ? tr('Following', 'Siguiendo')
                                    : tr('Follow', 'Seguir'),
                              ),
                            ),
                        ],
                      ),
                      if (visibleText.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        BrioText(
                          visibleText,
                          maxLines: 5,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 14.5,
                            height: 1.42,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                      if (post.originalPost != null && !isSimpleRepost) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: const Color(0xB3070815),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0x66D7A51E)),
                          ),
                          child: Row(
                            children: [
                              _Avatar(
                                name: post.originalPost!.author.displayName,
                                url: post.originalPost!.author.avatarUrl,
                                radius: 15,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    BrioText(
                                      post.originalPost!.author.displayName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: AppColors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    BrioText(
                                      post.originalPost!.text,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: AppColors.white,
                                        fontSize: 12,
                                        height: 1.3,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    _ImmersiveAction(
                      icon: _reacted
                          ? Icons.sports_mma_rounded
                          : Icons.sports_mma_outlined,
                      count: _reactionCount,
                      active: _reacted,
                      onTap: _toggleReaction,
                    ),
                    _ImmersiveAction(
                      icon: Icons.chat_bubble_outline_rounded,
                      count: post.commentCount,
                      onTap: _comments,
                    ),
                    _ImmersiveAction(
                      icon: Icons.repeat_rounded,
                      count: post.reshareCount,
                      onTap: _repost,
                    ),
                    _ImmersiveAction(
                      icon: Icons.send_rounded,
                      onTap: () async {
                        final text = await widget.service.shareText(post);
                        await SharePlus.instance.share(ShareParams(text: text));
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ImmersiveTextBackdrop extends StatelessWidget {
  const _ImmersiveTextBackdrop();

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColors.navy, AppColors.primary],
      ),
    ),
    child: const Stack(
      children: [
        Positioned(
          right: -65,
          top: 130,
          child: Icon(
            Icons.sports_mma_rounded,
            size: 310,
            color: Color(0x183157A4),
          ),
        ),
        Positioned(
          left: -30,
          bottom: 180,
          child: Icon(Icons.bolt_rounded, size: 240, color: Color(0x20D7A51E)),
        ),
      ],
    ),
  );
}

class _ImmersiveMediaPlaceholder extends StatelessWidget {
  const _ImmersiveMediaPlaceholder();

  @override
  Widget build(BuildContext context) => Container(
    color: const Color(0xFF07101F),
    alignment: Alignment.center,
    child: Image.asset(
      'assets/branding/brio_mark.png',
      width: 58,
      height: 58,
      fit: BoxFit.contain,
      opacity: const AlwaysStoppedAnimation<double>(.55),
    ),
  );
}

class _ImmersiveAction extends StatelessWidget {
  const _ImmersiveAction({
    required this.icon,
    required this.onTap,
    this.count,
    this.active = false,
  });
  final IconData icon;
  final VoidCallback onTap;
  final int? count;
  final bool active;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Column(
      children: [
        Material(
          color: const Color(0x99070815),
          shape: const CircleBorder(),
          child: IconButton(
            onPressed: onTap,
            icon: Icon(
              icon,
              color: active ? AppColors.white : AppColors.white,
              size: 27,
            ),
          ),
        ),
        if (count != null)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: BrioText(
              '$count',
              style: const TextStyle(
                color: AppColors.white,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
      ],
    ),
  );
}

class _ImmersiveEventPage extends StatelessWidget {
  const _ImmersiveEventPage({super.key, required this.event});
  final BrioEvent event;

  @override
  Widget build(BuildContext context) {
    final live = event.isInProgress;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.navy, AppColors.primary],
        ),
      ),
      child: Stack(
        children: [
          const Positioned(
            right: -70,
            top: 150,
            child: Icon(
              Icons.sports_mma_rounded,
              size: 340,
              color: Color(0x20FFFFFF),
            ),
          ),
          const Positioned(
            left: -30,
            bottom: 210,
            child: Icon(
              Icons.emoji_events_rounded,
              size: 230,
              color: Color(0x35D7A51E),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 82, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: live ? AppColors.error : AppColors.white,
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: BrioText(
                      live ? '● LIVE' : event.statusLabel.toUpperCase(),
                      style: TextStyle(
                        color: live ? AppColors.white : AppColors.primary,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: .7,
                      ),
                    ),
                  ),
                  const Spacer(),
                  BrioText(
                    event.eventName,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.white,
                      fontSize: 34,
                      height: 1.03,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 12),
                  BrioText(
                    event.organizer.displayName,
                    style: const TextStyle(
                      color: AppColors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _ImmersiveEventLine(
                    icon: Icons.calendar_month_rounded,
                    text:
                        '${event.schedule.eventDate} • ${event.schedule.startTime}',
                  ),
                  const SizedBox(height: 10),
                  _ImmersiveEventLine(
                    icon: Icons.location_on_rounded,
                    text: event.displayLocation,
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton.icon(
                      onPressed: () => Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => BoxerEventDetailScreen(event: event),
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.white,
                      ),
                      icon: Icon(
                        live
                            ? Icons.sensors_rounded
                            : Icons.confirmation_number_outlined,
                      ),
                      label: BrioOneLine(
                        live
                            ? tr('Open live event', 'Abrir evento en vivo')
                            : tr('View event', 'Ver evento'),
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ImmersiveEventLine extends StatelessWidget {
  const _ImmersiveEventLine({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: AppColors.white, size: 22),
      const SizedBox(width: 10),
      Expanded(
        child: BrioText(
          text,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.white,
            fontSize: 14,
            height: 1.35,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ],
  );
}

class _EventFeedCard extends StatelessWidget {
  const _EventFeedCard({required this.event, this.onTap});

  final BrioEvent event;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final live = event.isInProgress;
    final open =
        onTap ??
        () => Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => BoxerEventDetailScreen(event: event),
          ),
        );
    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.divider),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: open,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
              child: Container(
                height: 150,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  gradient: brioHeroGradient,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Stack(
                  children: [
                    const Positioned.fill(
                      child: BrioLineArt(
                        motif: BrioArtMotif.ring,
                        alignment: Alignment(0, .35),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          BrioText(
                            live
                                ? tr('● LIVE', '● EN VIVO')
                                : translateUi('EVENT'),
                            style: TextStyle(
                              color: live
                                  ? const Color(0xFFFF8A8F)
                                  : AppColors.white.withValues(alpha: .75),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1,
                            ),
                          ),
                          const Spacer(),
                          BrioText(
                            event.eventName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BrioText(
                    event.organizer.displayName,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _EventLine(
                    icon: Icons.calendar_today_outlined,
                    text:
                        '${event.schedule.eventDate} · ${event.schedule.startTime}',
                  ),
                  const SizedBox(height: 4),
                  _EventLine(
                    icon: Icons.location_on_outlined,
                    text: event.displayLocation,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// PR-UAT-V3-001: the automatic feed card for a published event. Shown inside
/// the normal post card, so it can be liked, commented on and shared.
class _EventPromo extends StatefulWidget {
  const _EventPromo({required this.event, required this.organizerUserId});

  final SocialEventCard event;
  final String organizerUserId;

  @override
  State<_EventPromo> createState() => _EventPromoState();
}

class _EventPromoState extends State<_EventPromo> {
  bool _opening = false;

  /// Opens the real event (fresh from the server): organizers get their
  /// management screen, everyone else the event page.
  Future<void> _open() async {
    if (_opening) return;
    setState(() => _opening = true);
    final service = EventService();
    try {
      final event = await service.getEvent(widget.event.eventId);
      if (!mounted) return;
      final mine = Viewer.isMe(widget.organizerUserId);
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => mine
              ? OrganizerEventDetailScreen(initialEvent: event)
              : BoxerEventDetailScreen(event: event),
        ),
      );
    } catch (error) {
      if (mounted) {
        AppSnackbar.error(context, message: error is ApiException
                    ? error.message
                    : tr(
                        'This event could not be opened.',
                        'No se pudo abrir este evento.',
                      ));
      }
    } finally {
      service.dispose();
      if (mounted) setState(() => _opening = false);
    }
  }

  String _typeLabel(String? type) {
    switch ((type ?? '').toUpperCase()) {
      case 'TOURNAMENT':
        return tr('Tournament', 'Torneo');
      case 'SPARRING':
        return tr('Sparring', 'Sparring');
      case 'FIGHT_NIGHT':
        return tr('Fight night', 'Noche de peleas');
      case 'EXHIBITION':
        return tr('Exhibition', 'Exhibición');
      default:
        return tr('Event', 'Evento');
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.event;
    final (String? badge, Color badgeColor) = e.isCancelled
        ? (tr('Cancelled', 'Cancelado'), AppColors.error)
        : e.isCompleted
        ? (tr('Completed', 'Finalizado'), AppColors.textSecondary)
        : e.isLive
        ? (tr('● Live', '● En vivo'), const Color(0xFFFF8A8F))
        : e.registrationOpen
        ? (tr('Registration open', 'Inscripción abierta'), AppColors.brandGoldLight)
        : (null, AppColors.white);
    final when = [
      e.eventDate,
      [e.startTime, e.endTime].whereType<String>().join(' – '),
    ].whereType<String>().where((part) => part.trim().isNotEmpty).join(' · ');
    final fee = e.isFree
        ? tr('Free', 'Gratis')
        : '${e.currency ?? ''} ${e.registrationFee.toStringAsFixed(e.registrationFee % 1 == 0 ? 0 : 2)}'.trim();
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      child: Material(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _open,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.divider),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: 140,
                  decoration: const BoxDecoration(gradient: brioHeroGradient),
                  child: Stack(
                    children: [
                      const Positioned.fill(
                        child: BrioLineArt(
                          motif: BrioArtMotif.ring,
                          alignment: Alignment(0, .35),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                BrioText(
                                  _typeLabel(e.eventType).toUpperCase(),
                                  style: TextStyle(
                                    color: AppColors.white.withValues(alpha: .78),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1,
                                  ),
                                ),
                                const Spacer(),
                                if (badge != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: .22),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: BrioText(
                                      badge,
                                      style: TextStyle(
                                        color: badgeColor == AppColors.textSecondary
                                            ? AppColors.white
                                            : badgeColor,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const Spacer(),
                            BrioText(
                              e.eventName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                height: 1.15,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -.3,
                                decoration: e.isCancelled
                                    ? TextDecoration.lineThrough
                                    : null,
                                decorationColor: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (when.isNotEmpty)
                        _EventLine(
                          icon: Icons.calendar_today_outlined,
                          text: e.timezone == null ? when : '$when (${e.timezone})',
                        ),
                      if (e.place.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        _EventLine(icon: Icons.location_on_outlined, text: e.place),
                      ],
                      const SizedBox(height: 5),
                      _EventLine(icon: Icons.confirmation_number_outlined, text: fee),
                      if ((e.description ?? '').isNotEmpty) ...[
                        const SizedBox(height: 9),
                        BrioText(
                          e.description!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.45,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 42,
                        child: OutlinedButton(
                          onPressed: _opening ? null : _open,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            side: const BorderSide(color: AppColors.primary),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            textStyle: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          child: _opening
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : BrioText(tr('View event', 'Ver evento')),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EventLine extends StatelessWidget {
  const _EventLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 15, color: AppColors.textSecondary),
      const SizedBox(width: 6),
      Expanded(
        child: BrioText(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12.5,
          ),
        ),
      ),
    ],
  );
}

class _PostCard extends StatefulWidget {
  const _PostCard({
    required this.post,
    required this.service,
    required this.viewerUserId,
    required this.viewerDisplayName,
    required this.following,
    required this.onFollowingChanged,
    required this.onDeleted,
    required this.onCommentAdded,
    required this.onReposted,
    required this.onOpenProfile,
  });
  final SocialPost post;
  final SocialService service;
  final String viewerUserId;
  final String viewerDisplayName;
  final bool following;
  final ValueChanged<bool> onFollowingChanged;
  final VoidCallback onDeleted;
  final Future<void> Function() onCommentAdded;
  final Future<void> Function() onReposted;
  final VoidCallback? onOpenProfile;

  @override
  State<_PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<_PostCard> {
  late bool _reacted;
  late int _reactionCount;
  late String? _viewerReaction;
  late Map<String, int> _reactionSummary;
  bool _savingReaction = false;

  SocialPost get post => widget.post;
  SocialService get service => widget.service;

  Future<void> _reportPost() async {
    final sent = await showReportContentSheet(
      context,
      targetType: SafetyTargetType.post,
      targetId: post.postId,
    );
    if (sent == true && mounted) {
      AppSnackbar.success(context, message: tr('Report submitted.', 'Reporte enviado.'));
    }
  }

  Future<void> _blockAuthor() async {
    final safety = SafetyService();
    try {
      await safety.block(post.author.userId);
      widget.onDeleted();
    } finally {
      safety.dispose();
    }
  }

  @override
  void initState() {
    super.initState();
    _reacted = post.reactedByViewer;
    _reactionCount = post.reactionCount;
    _viewerReaction = post.viewerReaction;
    _reactionSummary = Map<String, int>.from(post.reactionSummary);
  }

  Future<void> _toggleReaction([String? selectedType]) async {
    if (_savingReaction) return;
    final previousReacted = _reacted;
    final previousCount = _reactionCount;
    final previousType = _viewerReaction;
    final previousSummary = Map<String, int>.from(_reactionSummary);
    final requestedType = selectedType ?? (_viewerReaction ?? 'LIKE');
    setState(() => _savingReaction = true);
    try {
      final result = await service.toggleReaction(
        post.postId,
        reactionType: requestedType,
      );
      if (!mounted) return;
      setState(() {
        _reacted = result.reacted;
        _reactionCount = result.reactionCount;
        _viewerReaction = result.viewerReaction;
        _reactionSummary = result.reactionSummary;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _reacted = previousReacted;
        _reactionCount = previousCount;
        _viewerReaction = previousType;
        _reactionSummary = previousSummary;
      });
      AppSnackbar.error(context, message: error.toString());
    } finally {
      if (mounted) setState(() => _savingReaction = false);
    }
  }

  Future<void> _showReactions() async {
    if (_reactionCount <= 0) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ReactionPeopleSheet(
        postId: post.postId,
        service: service,
        initialSummary: _reactionSummary,
        initialTotal: _reactionCount,
        onOpenProfile: (userId) => openBrioProfile(context, userId),
      ),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const BrioText('Delete post?'),
        content: const BrioText('This removes the post from the BRIMX feed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const BrioText('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const BrioText('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await service.deletePost(post.postId);
      widget.onDeleted();
    } catch (error) {
      if (context.mounted)
        AppSnackbar.error(context, message: error.toString());
    }
  }

  Future<void> _submitRepost({String text = ''}) async {
    try {
      await service.repost(post.postId, text: text);
      await Future<void>.delayed(const Duration(milliseconds: 450));
      await widget.onReposted();
      if (!mounted) return;
      AppSnackbar.auto(context, message: text.trim().isEmpty
                ? tr(
                    'Reposted to your BRIMX feed.',
                    'Republicado en tu feed de BRIMX.',
                  )
                : tr('Quote repost published.', 'Cita republicada.'));
    } catch (error) {
      if (!mounted) return;
      AppSnackbar.error(context, message: error.toString());
    }
  }

  Future<void> _repost() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.white,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(
                  Icons.repeat_rounded,
                  color: AppColors.primary,
                ),
                title: BrioText(
                  tr('Repost', 'Republicar'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: BrioText(
                  tr(
                    'Share it directly with your followers.',
                    'Compártelo directamente con tus seguidores.',
                  ),
                ),
                onTap: () => Navigator.pop(sheetContext, 'repost'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.format_quote_rounded,
                  color: AppColors.primary,
                ),
                title: BrioText(
                  tr('Repost with your thoughts', 'Republicar con tu opinión'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: BrioText(
                  tr(
                    'Add your own words above the original post.',
                    'Añade tus palabras sobre la publicación original.',
                  ),
                ),
                onTap: () => Navigator.pop(sheetContext, 'quote'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'repost') {
      await _submitRepost();
      return;
    }
    final quote = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _QuoteRepostScreen(post: post),
      ),
    );
    if (quote != null && quote.trim().isNotEmpty) {
      await _submitRepost(text: quote.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasMedia = post.attachments.any(
      (attachment) => attachment.available && attachment.mediaUrl != null,
    );

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PostIdentityHeader(
            post: post,
            viewerUserId: widget.viewerUserId,
            following: widget.following,
            onFollowingChanged: widget.onFollowingChanged,
            service: service,
            onDelete: post.canDelete ? () => _delete(context) : null,
            onReport: post.author.userId == widget.viewerUserId
                ? null
                : _reportPost,
            onBlock: post.author.userId == widget.viewerUserId
                ? null
                : _blockAuthor,
            onOpenProfile: widget.onOpenProfile,
          ),
          if (post.isEvent)
            _EventPromo(
              event: post.event!,
              organizerUserId: post.author.userId,
            ),
          if (post.text.isNotEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(14, 10, 14, hasMedia ? 12 : 4),
              child: BrioText(
                post.text,
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.5,
                  fontWeight: FontWeight.w400,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          if (post.originalPost != null)
            _RepostPreview(post: post.originalPost!),
          for (final attachment in post.attachments)
            if (attachment.available && attachment.mediaUrl != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: AppColors.navy,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Stack(
                    children: [
                      attachment.isVideo
                          ? _FeedVideo(url: attachment.mediaUrl!)
                          : Image.network(
                              attachment.mediaUrl!,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              loadingBuilder: (_, child, progress) =>
                                  progress == null
                                  ? child
                                  : const _MediaLoadingPlaceholder(),
                              errorBuilder: (_, __, ___) => const AspectRatio(
                                aspectRatio: 1.3,
                                child: ColoredBox(
                                  color: AppColors.surfaceMuted,
                                  child: Center(
                                    child: Icon(
                                      Icons.broken_image_outlined,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                    ],
                  ),
                ),
              ),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
            child: Row(
              children: [
                _ReactionAction(
                  viewerReaction: _viewerReaction,
                  enabled: !_savingReaction,
                  count: _reactionCount,
                  summary: _reactionSummary,
                  onTap: () => _toggleReaction(),
                  onSelected: _toggleReaction,
                  onShowPeople: _reactionCount > 0 ? _showReactions : null,
                ),
                _PostAction(
                  icon: Icons.chat_bubble_outline_rounded,
                  label: post.commentCount == 0
                      ? tr('Comment', 'Comentar')
                      : '${post.commentCount}',
                  onTap: () => _showComments(context),
                ),
                _PostAction(
                  icon: Icons.repeat_rounded,
                  label: post.reshareCount == 0
                      ? tr('Repost', 'Repostear')
                      : '${post.reshareCount}',
                  onTap: _repost,
                ),
                const Spacer(),
                _PostAction(
                  icon: Icons.ios_share_rounded,
                  label: '',
                  tooltip: tr('Share', 'Compartir'),
                  onTap: post.canShareExternally
                      ? () async {
                          final text = await service.shareText(post);
                          await SharePlus.instance.share(
                            ShareParams(text: text),
                          );
                        }
                      : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showComments(BuildContext context) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (routeContext) => _CommentsSheet(
          post: post,
          service: service,
          viewerDisplayName: widget.viewerDisplayName,
          onOpenProfile: (userId) => openBrioProfile(routeContext, userId),
        ),
      ),
    );
    await widget.onCommentAdded();
  }
}

class _RepostPreview extends StatelessWidget {
  const _RepostPreview({required this.post});
  final SocialPostPreview post;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.divider),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0D070815),
          blurRadius: 16,
          offset: Offset(0, 5),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The ORIGINAL creator (not the reposter) opens on tap (UAT-09).
        InkWell(
          onTap: () => openBrioProfile(context, post.author.userId),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                _Avatar(
                  name: post.author.displayName,
                  url: post.author.avatarUrl,
                  radius: 17,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: BrioText(
                    post.author.displayName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                      decoration: TextDecoration.underline,
                      decorationColor: Color(0x551238C8),
                    ),
                  ),
                ),
                const Icon(
                  Icons.repeat_rounded,
                  size: 18,
                  color: AppColors.primary,
                ),
              ],
            ),
          ),
        ),
        if (post.text.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: BrioText(
              post.text,
              maxLines: 6,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(height: 1.35),
            ),
          ),
        for (final attachment in post.attachments.take(1))
          if (attachment.available && attachment.mediaUrl != null)
            attachment.isVideo
                ? _FeedVideo(url: attachment.mediaUrl!)
                : Image.network(
                    attachment.mediaUrl!,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
      ],
    ),
  );
}

class _PostIdentityHeader extends StatelessWidget {
  const _PostIdentityHeader({
    required this.post,
    required this.viewerUserId,
    required this.following,
    required this.onFollowingChanged,
    required this.service,
    required this.onDelete,
    required this.onReport,
    required this.onBlock,
    required this.onOpenProfile,
  });

  final SocialPost post;
  final String viewerUserId;
  final bool following;
  final ValueChanged<bool> onFollowingChanged;
  final SocialService service;
  final VoidCallback? onDelete;
  final VoidCallback? onReport;
  final VoidCallback? onBlock;
  final VoidCallback? onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final isMe = post.author.userId == viewerUserId;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 13, 4, 0),
      child: Row(
        children: [
          GestureDetector(
            onTap: onOpenProfile,
            child: _Avatar(
              name: post.author.displayName,
              url: post.author.avatarUrl,
              radius: 19,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: InkWell(
              onTap: onOpenProfile,
              borderRadius: BorderRadius.circular(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: BrioText(
                          post.author.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      BrioPill(roleLabel(post.author.role)),
                    ],
                  ),
                  const SizedBox(height: 2),
                  BrioText(
                    _time(post.createdAt),
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!isMe && !following)
            TextButton(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                foregroundColor: AppColors.primary,
              ),
              onPressed: () async {
                await service.setFollowing(post.author.userId, true);
                onFollowingChanged(true);
              },
              child: BrioText(
                tr('Follow', 'Seguir'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          PopupMenuButton<String>(
            color: AppColors.white,
            icon: const Icon(
              Icons.more_horiz_rounded,
              color: AppColors.textSecondary,
            ),
            onSelected: (value) async {
              if (value == 'unfollow') {
                await service.setFollowing(post.author.userId, false);
                onFollowingChanged(false);
              }
              if (value == 'delete') onDelete?.call();
              if (value == 'report') onReport?.call();
              if (value == 'block') onBlock?.call();
            },
            itemBuilder: (_) => [
              if (!isMe && following)
                PopupMenuItem(
                  value: 'unfollow',
                  child: Row(
                    children: [
                      const Icon(Icons.person_remove_outlined),
                      const SizedBox(width: 10),
                      Flexible(
                        child: BrioText(tr('Unfollow', 'Dejar de seguir')),
                      ),
                    ],
                  ),
                ),
              if (onDelete != null)
                const PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline, color: AppColors.error),
                      SizedBox(width: 10),
                      Flexible(child: BrioText('Delete post')),
                    ],
                  ),
                ),
              if (onReport != null)
                PopupMenuItem(
                  value: 'report',
                  child: Row(
                    children: [
                      const Icon(Icons.flag_outlined),
                      const SizedBox(width: 10),
                      Flexible(
                        child: BrioText(
                          tr('Report post', 'Reportar publicación'),
                        ),
                      ),
                    ],
                  ),
                ),
              if (onBlock != null)
                PopupMenuItem(
                  value: 'block',
                  child: Row(
                    children: [
                      const Icon(Icons.block_outlined),
                      const SizedBox(width: 10),
                      Flexible(
                        child: BrioText(tr('Block account', 'Bloquear cuenta')),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PostAction extends StatelessWidget {
  const _PostAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.tooltip,
  });

  final IconData icon;
  final String label;
  final String? tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip ?? label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 19, color: AppColors.textSecondary),
              if (label.isNotEmpty) ...[
                const SizedBox(width: 6),
                BrioText(
                  label,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

const Map<String, String> _reactionEmoji = {
  'LIKE': '👍',
  'LOVE': '❤️',
  'CARE': '🥰',
  'HAHA': '😆',
  'WOW': '😮',
  'SAD': '😢',
  'ANGRY': '😡',
};

const Map<String, String> _reactionLabel = {
  'LIKE': 'Like',
  'LOVE': 'Love',
  'CARE': 'Care',
  'HAHA': 'Haha',
  'WOW': 'Wow',
  'SAD': 'Sad',
  'ANGRY': 'Angry',
};

Color _reactionColor(String? type) {
  switch (type) {
    case 'LOVE':
      return const Color(0xFFE91E63);
    case 'CARE':
      return const Color(0xFFF4A825);
    case 'HAHA':
    case 'WOW':
      return const Color(0xFFF2A900);
    case 'SAD':
      return const Color(0xFFE5A11A);
    case 'ANGRY':
      return const Color(0xFFE5484D);
    default:
      return AppColors.primary;
  }
}

Future<String?> _showReactionPicker(BuildContext context, Offset point) {
  final screen = MediaQuery.sizeOf(context);
  final width = (screen.width - 20).clamp(280.0, 390.0).toDouble();
  final left = (point.dx - width / 2)
      .clamp(10.0, screen.width - width - 10)
      .toDouble();
  final top = (point.dy - 78)
      .clamp(MediaQuery.paddingOf(context).top + 8, screen.height - 82)
      .toDouble();
  return showGeneralDialog<String>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close reactions',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 150),
    pageBuilder: (dialogContext, animation, secondaryAnimation) => Stack(
      children: [
        Positioned(
          left: left,
          top: top,
          width: width,
          height: 62,
          child: ScaleTransition(
            scale: CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutBack,
            ),
            alignment: Alignment.bottomCenter,
            child: Material(
              color: Colors.white,
              elevation: 14,
              shadowColor: const Color(0x55000000),
              borderRadius: BorderRadius.circular(31),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                child: Row(
                  children: _reactionEmoji.entries
                      .map(
                        (entry) => Expanded(
                          child: Semantics(
                            button: true,
                            label: _reactionLabel[entry.key],
                            child: InkResponse(
                              onTap: () =>
                                  Navigator.pop(dialogContext, entry.key),
                              radius: 27,
                              containedInkWell: true,
                              highlightShape: BoxShape.circle,
                              child: Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: BrioText(
                                    entry.value,
                                    style: const TextStyle(
                                      fontSize: 29,
                                      height: 1,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Tap to like, long-press for other reactions, tap the number to see who
/// reacted.
class _ReactionAction extends StatelessWidget {
  const _ReactionAction({
    required this.viewerReaction,
    required this.enabled,
    required this.count,
    required this.summary,
    required this.onTap,
    required this.onSelected,
    this.onShowPeople,
  });
  final String? viewerReaction;
  final bool enabled;
  final int count;
  final Map<String, int> summary;
  final VoidCallback onTap;
  final ValueChanged<String> onSelected;
  final VoidCallback? onShowPeople;

  @override
  Widget build(BuildContext context) {
    final selected = viewerReaction?.toUpperCase();
    final color = selected == null
        ? AppColors.textSecondary
        : _reactionColor(selected);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onLongPressStart: enabled
              ? (details) async {
                  final choice = await _showReactionPicker(
                    context,
                    details.globalPosition,
                  );
                  if (choice != null) onSelected(choice);
                }
              : null,
          child: InkWell(
            onTap: enabled ? onTap : null,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 9, 4, 9),
              child: selected == null
                  ? const Icon(
                      Icons.favorite_border_rounded,
                      size: 19,
                      color: AppColors.textSecondary,
                    )
                  : (selected == 'LIKE' || selected == 'LOVE')
                  ? Icon(Icons.favorite_rounded, size: 19, color: color)
                  : BrioText(
                      _reactionEmoji[selected] ?? '❤️',
                      style: const TextStyle(fontSize: 17, height: 1.1),
                    ),
            ),
          ),
        ),
        InkWell(
          onTap: onShowPeople ?? (enabled ? onTap : null),
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(2, 9, 8, 9),
            child: BrioText(
              count == 0 ? tr('Like', 'Me gusta') : '$count',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: selected == null ? AppColors.textSecondary : color,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ReactionFaces extends StatelessWidget {
  const _ReactionFaces({required this.summary});
  final Map<String, int> summary;

  @override
  Widget build(BuildContext context) {
    final entries = summary.entries.where((entry) => entry.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (entries.isEmpty) return const SizedBox.shrink();
    final visible = entries.take(3).toList();
    return SizedBox(
      width: 18.0 + (visible.length - 1) * 13,
      height: 20,
      child: Stack(
        children: [
          for (var index = visible.length - 1; index >= 0; index--)
            Positioned(
              left: index * 13,
              child: Container(
                width: 20,
                height: 20,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: BrioText(
                  _reactionEmoji[visible[index].key] ?? '👍',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ReactionPeopleSheet extends StatefulWidget {
  const _ReactionPeopleSheet({
    required this.postId,
    required this.service,
    required this.initialSummary,
    required this.initialTotal,
    required this.onOpenProfile,
  });
  final String postId;
  final SocialService service;
  final Map<String, int> initialSummary;
  final int initialTotal;
  final ValueChanged<String> onOpenProfile;

  @override
  State<_ReactionPeopleSheet> createState() => _ReactionPeopleSheetState();
}

class _ReactionPeopleSheetState extends State<_ReactionPeopleSheet> {
  final List<SocialReactionPerson> _people = [];
  late Map<String, int> _summary;
  late int _total;
  String? _selectedType;
  String? _cursor;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _summary = Map<String, int>.from(widget.initialSummary);
    _total = widget.initialTotal;
    _load();
  }

  Future<void> _load({bool more = false}) async {
    if (more && (_loadingMore || _cursor == null)) return;
    setState(() {
      if (more)
        _loadingMore = true;
      else
        _loading = true;
      _error = null;
    });
    try {
      final page = await widget.service.getReactions(
        widget.postId,
        cursor: more ? _cursor : null,
      );
      if (!mounted) return;
      setState(() {
        if (!more) _people.clear();
        final known = _people
            .map((item) => '${item.account.userId}:${item.reactionType}')
            .toSet();
        for (final person in page.reactions) {
          if (known.add('${person.account.userId}:${person.reactionType}'))
            _people.add(person);
        }
        _summary = page.summary;
        _total = page.total;
        _cursor = page.nextCursor;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted)
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = _selectedType == null
        ? _people
        : _people
              .where((person) => person.reactionType == _selectedType)
              .toList();
    final tabs = <String?>[
      null,
      ..._reactionEmoji.keys.where((type) => (_summary[type] ?? 0) > 0),
    ];
    return FractionallySizedBox(
      heightFactor: .76,
      child: Material(
        color: AppColors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              const SizedBox(height: 9),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFB8BCC5),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 49,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  scrollDirection: Axis.horizontal,
                  itemCount: tabs.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 19),
                  itemBuilder: (_, index) {
                    final type = tabs[index];
                    final selected = type == _selectedType;
                    final count = type == null ? _total : (_summary[type] ?? 0);
                    return InkWell(
                      onTap: () => setState(() => _selectedType = type),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: selected
                                  ? AppColors.primary
                                  : Colors.transparent,
                              width: 3,
                            ),
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          children: [
                            if (type == null)
                              BrioText(
                                tr('All', 'Todos'),
                                style: TextStyle(
                                  color: selected
                                      ? AppColors.primary
                                      : AppColors.textSecondary,
                                  fontWeight: FontWeight.w700,
                                ),
                              )
                            else
                              BrioText(
                                _reactionEmoji[type]!,
                                style: const TextStyle(fontSize: 20),
                              ),
                            const SizedBox(width: 5),
                            BrioText(
                              '$count',
                              style: TextStyle(
                                color: selected
                                    ? AppColors.primary
                                    : AppColors.textSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: _loading
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      )
                    : _error != null
                    ? _CommentsMessage(
                        icon: Icons.cloud_off_outlined,
                        text: _error!,
                        onRetry: _load,
                      )
                    : visible.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            BrioText(
                              tr(
                                'No reactions loaded in this category yet.',
                                'Aún no hay reacciones cargadas en esta categoría.',
                              ),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                              ),
                            ),
                            if (_cursor != null)
                              TextButton(
                                onPressed: _loadingMore
                                    ? null
                                    : () => _load(more: true),
                                child: BrioText(tr('Load more', 'Cargar más')),
                              ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(15, 8, 15, 24),
                        itemCount: visible.length + (_cursor != null ? 1 : 0),
                        itemBuilder: (_, index) {
                          if (index == visible.length) {
                            return Center(
                              child: TextButton(
                                onPressed: _loadingMore
                                    ? null
                                    : () => _load(more: true),
                                child: _loadingMore
                                    ? const SizedBox.square(
                                        dimension: 19,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : BrioText(tr('Load more', 'Cargar más')),
                              ),
                            );
                          }
                          final person = visible[index];
                          return ListTile(
                            onTap: () =>
                                widget.onOpenProfile(person.account.userId),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 2,
                              vertical: 4,
                            ),
                            leading: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                _Avatar(
                                  name: person.account.displayName,
                                  url: person.account.avatarUrl,
                                  radius: 23,
                                ),
                                Positioned(
                                  right: -3,
                                  bottom: -3,
                                  child: Container(
                                    width: 21,
                                    height: 21,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Color(0x22000000),
                                          blurRadius: 3,
                                        ),
                                      ],
                                    ),
                                    child: BrioText(
                                      _reactionEmoji[person.reactionType] ??
                                          '👍',
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            title: BrioText(
                              person.account.displayName,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            subtitle: person.account.role.trim().isEmpty
                                ? null
                                : BrioText(
                                    _role(person.account.role),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuoteRepostScreen extends StatefulWidget {
  const _QuoteRepostScreen({required this.post});
  final SocialPost post;

  @override
  State<_QuoteRepostScreen> createState() => _QuoteRepostScreenState();
}

class _QuoteRepostScreenState extends State<_QuoteRepostScreen> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        title: BrioText(
          tr('Repost with your thoughts', 'Republicar con tu opinión'),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: _controller,
              builder: (_, value, __) => FilledButton(
                onPressed: value.text.trim().isEmpty
                    ? null
                    : () => Navigator.pop(context, value.text.trim()),
                child: BrioText(tr('Post', 'Publicar')),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: _controller,
                  autofocus: true,
                  minLines: 4,
                  maxLines: 10,
                  maxLength: 2000,
                  style: const TextStyle(
                    fontSize: 16,
                    height: 1.45,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: InputDecoration(
                    hintText: tr('Add your thoughts…', 'Añade tu opinión…'),
                    filled: true,
                    fillColor: AppColors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                _QuoteOriginalPost(post: widget.post),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuoteOriginalPost extends StatelessWidget {
  const _QuoteOriginalPost({required this.post});
  final SocialPost post;

  @override
  Widget build(BuildContext context) {
    final availableMedia = post.attachments
        .where((item) => item.available && item.mediaUrl != null)
        .toList();
    final media = availableMedia.isEmpty ? null : availableMedia.first;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                _Avatar(
                  name: post.author.displayName,
                  url: post.author.avatarUrl,
                  radius: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      BrioText(
                        post.author.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      BrioText(
                        _role(post.author.role),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.repeat_rounded, color: AppColors.primary),
              ],
            ),
          ),
          if (post.text.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: BrioText(
                post.text,
                maxLines: 8,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(height: 1.4),
              ),
            ),
          if (media != null)
            AspectRatio(
              aspectRatio: 16 / 10,
              child: media.isVideo
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        const ColoredBox(color: AppColors.primary),
                        const Center(
                          child: Icon(
                            Icons.play_circle_fill_rounded,
                            size: 54,
                            color: AppColors.white,
                          ),
                        ),
                      ],
                    )
                  : Image.network(media.mediaUrl!, fit: BoxFit.cover),
            ),
        ],
      ),
    );
  }
}

class _CreatePostScreen extends StatefulWidget {
  const _CreatePostScreen({
    required this.service,
    required this.profile,
    this.openMediaChooser = false,
  });
  final SocialService service;
  final SocialFeedIdentity profile;

  /// Opens Take photo / Record video / Choose existing straight away.
  final bool openMediaChooser;
  @override
  State<_CreatePostScreen> createState() => _CreatePostScreenState();
}

enum _Capture { photo, video }

class _CreatePostScreenState extends State<_CreatePostScreen> {
  final _controller = TextEditingController();
  final _camera = ImagePicker();
  Uint8List? _bytes;
  String? _fileName;
  String? _contentType;
  String? _localPath;

  /// Set when the media came from the camera, so the preview offers Retake.
  _Capture? _captured;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.openMediaChooser) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _chooseMedia());
    }
  }

  /// Take photo, record video, or choose existing media (UAT-010).
  Future<void> _chooseMedia() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.white,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(
                  Icons.photo_camera_outlined,
                  color: AppColors.primary,
                ),
                title: BrioText(tr('Take photo', 'Tomar foto')),
                onTap: () => Navigator.pop(context, 'photo'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.videocam_outlined,
                  color: AppColors.primary,
                ),
                title: BrioText(tr('Record video', 'Grabar video')),
                onTap: () => Navigator.pop(context, 'video'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_outlined,
                  color: AppColors.primary,
                ),
                title: BrioText(
                  tr('Choose from library', 'Elegir de la galería'),
                ),
                onTap: () => Navigator.pop(context, 'library'),
              ),
            ],
          ),
        ),
      ),
    );
    switch (choice) {
      case 'photo':
        await _capture(_Capture.photo);
      case 'video':
        await _capture(_Capture.video);
      case 'library':
        await _pick();
    }
  }

  Future<void> _capture(_Capture kind) async {
    try {
      final file = kind == _Capture.photo
          ? await _camera.pickImage(
              source: ImageSource.camera,
              imageQuality: 88,
              maxWidth: 2400,
            )
          : await _camera.pickVideo(
              source: ImageSource.camera,
              maxDuration: const Duration(minutes: 3),
            );
      if (file == null) return; // Cancelled: nothing changes.
      final bytes = await file.readAsBytes();
      final isVideo = kind == _Capture.video;
      final limit = isVideo ? 250 * 1024 * 1024 : 10 * 1024 * 1024;
      if (bytes.length > limit) {
        setState(
          () => _error = isVideo
              ? tr(
                  'Video must be 250 MB or smaller.',
                  'El video debe pesar 250 MB o menos.',
                )
              : tr(
                  'Photo must be 10 MB or smaller.',
                  'La foto debe pesar 10 MB o menos.',
                ),
        );
        return;
      }
      final lower = file.name.toLowerCase();
      setState(() {
        _bytes = bytes;
        _fileName = file.name;
        _localPath = file.path;
        _contentType = isVideo
            ? (lower.endsWith('.mov') ? 'video/quicktime' : 'video/mp4')
            : (lower.endsWith('.png') ? 'image/png' : 'image/jpeg');
        _captured = kind;
        _error = null;
      });
    } on PlatformException catch (e) {
      final denied = e.code.contains('denied') || e.code.contains('access');
      setState(
        () => _error = denied
            ? tr(
                'Camera or microphone permission is off. Allow it in your phone settings to capture.',
                'El permiso de cámara o micrófono está desactivado. Actívalo en los ajustes del teléfono.',
              )
            : tr(
                'The camera could not be opened. Please try again.',
                'No se pudo abrir la cámara. Inténtalo de nuevo.',
              ),
      );
    } catch (_) {
      setState(
        () => _error = tr(
          'Capture failed. Please try again.',
          'La captura falló. Inténtalo de nuevo.',
        ),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'mp4', 'mov'],
      withData: true,
    );
    final file = result?.files.single;
    if (file?.bytes == null) return;
    final extension = (file!.extension ?? '').toLowerCase();
    final content = {
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'webp': 'image/webp',
      'mp4': 'video/mp4',
      'mov': 'video/quicktime',
    }[extension];
    if (content == null) return;
    setState(() {
      _bytes = file.bytes;
      _fileName = file.name;
      _contentType = content;
      _localPath = file.path;
      _captured = null;
      _error = null;
    });
  }

  /// UAT V3-003: Share hands the post to the background uploader and closes
  /// the composer at once. Progress, success or a retryable failure show in
  /// the bar at the top while the person keeps using Brio. Each post is sent
  /// once with its own client ID, so a double tap or slow network can never
  /// create two copies.
  void _publish() {
    if (_saving) return;
    if (_controller.text.trim().isEmpty && _bytes == null) return;
    setState(() => _saving = true);
    PostUploadController.instance.submit(
      text: _controller.text,
      bytes: _bytes,
      contentType: _contentType,
    );
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final canPublish =
        !_saving && (_controller.text.trim().isNotEmpty || _bytes != null);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: AppColors.background,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, size: 30),
          onPressed: _saving ? null : () => Navigator.pop(context),
        ),
        title: const BrioText(
          'New post',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        centerTitle: true,
        actions: [
          TextButton(
            onPressed: canPublish ? _publish : null,
            child: const BrioText(
              'Share',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.divider),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _Avatar(
                          name: widget.profile.displayName,
                          url: widget.profile.avatarUrl,
                          radius: 23,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              BrioText(
                                widget.profile.displayName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 3),
                              const Row(
                                children: [
                                  Icon(
                                    Icons.public_rounded,
                                    size: 14,
                                    color: AppColors.textSecondary,
                                  ),
                                  SizedBox(width: 5),
                                  Flexible(
                                    child: BrioText(
                                      'Public • BRIMX community',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: _controller,
                      autofocus: _bytes == null,
                      minLines: 3,
                      maxLines: 10,
                      maxLength: 5000,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: translateUi('Add a caption…'),
                        border: InputBorder.none,
                        counterText: '',
                      ),
                      style: const TextStyle(fontSize: 19, height: 1.35),
                    ),
                    const SizedBox(height: 8),
                    if (_bytes == null)
                      InkWell(
                        onTap: _chooseMedia,
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            vertical: 38,
                            horizontal: 22,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceWarm,
                            border: Border.all(color: AppColors.divider),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Column(
                            children: [
                              CircleAvatar(
                                radius: 27,
                                backgroundColor: AppColors.primarySoft,
                                child: Icon(
                                  Icons.add_photo_alternate_outlined,
                                  size: 29,
                                  color: AppColors.primary,
                                ),
                              ),
                              SizedBox(height: 13),
                              BrioText(
                                'Add photo or video',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              SizedBox(height: 5),
                              BrioText(
                                'Bring your training, fight night or boxing story to life.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      _SelectedMedia(
                        bytes: _bytes!,
                        fileName: _fileName!,
                        contentType: _contentType!,
                        localPath: _localPath,
                        changeLabel: _captured != null ? 'Retake' : 'Change',
                        onChange: _captured != null
                            ? () => _capture(_captured!)
                            : _chooseMedia,
                        onRemove: () => setState(() {
                          _bytes = null;
                          _fileName = null;
                          _contentType = null;
                          _localPath = null;
                          _captured = null;
                        }),
                      ),
                    const SizedBox(height: 20),
                    _PostOption(
                      icon: Icons.public_rounded,
                      title: 'Audience',
                      value: 'Public',
                    ),
                    _PostOption(
                      icon: Icons.person_outline_rounded,
                      title: 'Posting as',
                      value: widget.profile.displayName,
                    ),
                    const _PostOption(
                      icon: Icons.shield_outlined,
                      title: 'Community standard',
                      value: 'Boxing-first',
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: AppColors.errorSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: BrioText(
                          _error!,
                          style: const TextStyle(
                            color: AppColors.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
              decoration: const BoxDecoration(
                color: AppColors.background,
                border: Border(top: BorderSide(color: AppColors.divider)),
              ),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton.icon(
                  onPressed: canPublish ? _publish : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.white,
                    disabledBackgroundColor: AppColors.surfaceMuted,
                    disabledForegroundColor: AppColors.textMuted,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: _saving
                      ? const SizedBox(
                          width: 19,
                          height: 19,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.white,
                          ),
                        )
                      : const Icon(
                          Icons.auto_awesome_rounded,
                          color: AppColors.white,
                        ),
                  label: BrioOneLine(
                    _saving ? 'Sharing…' : 'Share with BRIMX',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SelectedMedia extends StatelessWidget {
  const _SelectedMedia({
    required this.bytes,
    required this.fileName,
    required this.contentType,
    required this.onChange,
    required this.onRemove,
    this.localPath,
    this.changeLabel = 'Change',
  });
  final Uint8List bytes;
  final String fileName;
  final String contentType;
  final VoidCallback onChange;
  final VoidCallback onRemove;
  final String? localPath;
  final String changeLabel;

  @override
  Widget build(BuildContext context) {
    final isVideo = contentType.startsWith('video/');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: AspectRatio(
                aspectRatio: 4 / 5,
                child: isVideo
                    ? (localPath != null
                          ? _LocalVideoPreview(path: localPath!)
                          : const ColoredBox(
                              color: AppColors.primary,
                              child: Center(
                                child: Icon(
                                  Icons.play_circle_fill_rounded,
                                  size: 76,
                                  color: AppColors.white,
                                ),
                              ),
                            ))
                    : Image.memory(
                        bytes,
                        fit: BoxFit.cover,
                        width: double.infinity,
                      ),
              ),
            ),
            Positioned(
              top: 12,
              right: 12,
              child: Row(
                children: [
                  _MediaAction(
                    icon: changeLabel == 'Retake'
                        ? Icons.replay_rounded
                        : Icons.edit_outlined,
                    label: changeLabel,
                    onTap: onChange,
                  ),
                  const SizedBox(width: 8),
                  _MediaAction(
                    icon: Icons.close_rounded,
                    label: 'Remove',
                    onTap: onRemove,
                  ),
                ],
              ),
            ),
            Positioned(
              left: 12,
              bottom: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xCC070815),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Icon(
                      isVideo ? Icons.videocam_rounded : Icons.photo_rounded,
                      size: 16,
                      color: AppColors.white,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: BrioText(
                        isVideo ? 'VIDEO' : 'PHOTO',
                        style: const TextStyle(
                          color: AppColors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        BrioText(
          fileName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

/// Plays a just-recorded or picked video before it is posted.
class _LocalVideoPreview extends StatefulWidget {
  const _LocalVideoPreview({required this.path});
  final String path;

  @override
  State<_LocalVideoPreview> createState() => _LocalVideoPreviewState();
}

class _LocalVideoPreviewState extends State<_LocalVideoPreview> {
  late final VideoPlayerController _video = VideoPlayerController.file(
    File(widget.path),
  );
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _video
        .initialize()
        .then((_) {
          if (mounted) setState(() => _ready = true);
        })
        .catchError((_) {});
    _video.setLooping(true);
  }

  @override
  void dispose() {
    _video.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Colors.black,
    child: !_ready
        ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
        : GestureDetector(
            onTap: () => setState(
              () => _video.value.isPlaying ? _video.pause() : _video.play(),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: _video.value.size.width,
                    height: _video.value.size.height,
                    child: VideoPlayer(_video),
                  ),
                ),
                if (!_video.value.isPlaying)
                  const Center(
                    child: Icon(
                      Icons.play_circle_fill_rounded,
                      size: 70,
                      color: Colors.white,
                    ),
                  ),
              ],
            ),
          ),
  );
}

class _MediaAction extends StatelessWidget {
  const _MediaAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xD9070815),
    borderRadius: BorderRadius.circular(20),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: [
            Icon(icon, size: 16, color: AppColors.white),
            const SizedBox(width: 5),
            Flexible(
              child: BrioText(
                label,
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _PostOption extends StatelessWidget {
  const _PostOption({
    required this.icon,
    required this.title,
    required this.value,
  });
  final IconData icon;
  final String title;
  final String value;
  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: AppColors.divider)),
    ),
    child: ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: AppColors.primarySoft,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(icon, color: AppColors.primary),
      ),
      title: BrioText(
        title,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: BrioText(
              value,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(width: 5),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
        ],
      ),
    ),
  );
}

class _CommentsSheet extends StatefulWidget {
  const _CommentsSheet({
    required this.post,
    required this.service,
    required this.viewerDisplayName,
    required this.onOpenProfile,
  });
  final SocialPost post;
  final SocialService service;
  final String viewerDisplayName;
  final ValueChanged<String> onOpenProfile;
  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  List<SocialComment>? _comments;
  bool _sending = false;
  bool _savingReaction = false;
  late bool _reacted;
  late int _reactionCount;
  late String? _viewerReaction;
  late Map<String, int> _reactionSummary;
  SocialComment? _replyingTo;
  final Set<String> _expandedReplies = <String>{};
  String? _error;

  @override
  void initState() {
    super.initState();
    _reacted = widget.post.reactedByViewer;
    _reactionCount = widget.post.reactionCount;
    _viewerReaction = widget.post.viewerReaction;
    _reactionSummary = Map<String, int>.from(widget.post.reactionSummary);
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _toggleReaction([String? selectedType]) async {
    if (_savingReaction) return;
    final previousReacted = _reacted;
    final previousCount = _reactionCount;
    final previousType = _viewerReaction;
    final previousSummary = Map<String, int>.from(_reactionSummary);
    final requestedType = selectedType ?? (_viewerReaction ?? 'LIKE');
    setState(() => _savingReaction = true);
    try {
      final result = await widget.service.toggleReaction(
        widget.post.postId,
        reactionType: requestedType,
      );
      if (mounted)
        setState(() {
          _reacted = result.reacted;
          _reactionCount = result.reactionCount;
          _viewerReaction = result.viewerReaction;
          _reactionSummary = result.reactionSummary;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _reacted = previousReacted;
          _reactionCount = previousCount;
          _viewerReaction = previousType;
          _reactionSummary = previousSummary;
        });
    } finally {
      if (mounted) setState(() => _savingReaction = false);
    }
  }

  void _insertEmoji(String emoji) {
    final selection = _controller.selection;
    final text = _controller.text;
    final start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;
    _controller.value = TextEditingValue(
      text: text.replaceRange(start, end, emoji),
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );
    _focusNode.requestFocus();
  }

  Future<void> _load() async {
    try {
      final items = await widget.service.getComments(widget.post.postId);
      if (mounted)
        setState(() {
          _comments = items;
          _error = null;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _comments = const [];
          _error = 'Comments could not be loaded.';
        });
    }
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    final parent = _replyingTo;
    setState(() => _sending = true);
    try {
      await widget.service.addComment(
        widget.post.postId,
        text,
        parentCommentId: parent?.commentId,
      );
      _controller.clear();
      if (parent != null) _expandedReplies.add(parent.commentId);
      if (mounted) setState(() => _replyingTo = null);
      await _load();
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _replyTo(SocialComment comment) {
    setState(() => _replyingTo = comment);
    _focusNode.requestFocus();
  }

  Future<void> _delete(SocialComment comment) async {
    await widget.service.deleteComment(widget.post.postId, comment.commentId);
    if (!mounted) return;
    setState(
      () => _comments = _comments
          ?.where((item) => item.commentId != comment.commentId)
          .toList(),
    );
  }

  Future<void> _reactToComment(
    SocialComment comment, [
    String? selectedType,
  ]) async {
    final requestedType = selectedType ?? (comment.viewerReaction ?? 'LIKE');
    try {
      final result = await widget.service.toggleCommentReaction(
        widget.post.postId,
        comment.commentId,
        reactionType: requestedType,
      );
      if (!mounted) return;
      setState(() {
        _comments = _comments
            ?.map(
              (item) => item.commentId == comment.commentId
                  ? item.copyWith(
                      reactionCount: result.reactionCount,
                      viewerReaction: result.viewerReaction,
                      clearViewerReaction: result.viewerReaction == null,
                      reactionSummary: result.reactionSummary,
                    )
                  : item,
            )
            .toList();
      });
    } catch (error) {
      if (mounted)
        AppSnackbar.error(context, message: error.toString());
    }
  }

  Future<void> _showPostReactions() async {
    if (_reactionCount <= 0) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ReactionPeopleSheet(
        postId: widget.post.postId,
        service: widget.service,
        initialSummary: _reactionSummary,
        initialTotal: _reactionCount,
        onOpenProfile: widget.onOpenProfile,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final comments = _comments;
    final commentIds =
        comments?.map((comment) => comment.commentId).toSet() ??
        const <String>{};
    final mainComments = comments
        ?.where(
          (comment) =>
              comment.parentCommentId == null ||
              !commentIds.contains(comment.parentCommentId),
        )
        .toList();
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        surfaceTintColor: AppColors.white,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: AppColors.textPrimary,
          ),
        ),
        title: BrioText(
          widget.post.author.displayName,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        actions: [
          if (widget.post.canShareExternally)
            PopupMenuButton<String>(
              icon: const Icon(
                Icons.more_horiz_rounded,
                color: AppColors.textPrimary,
              ),
              onSelected: (value) async {
                if (value == 'share') {
                  final text = await widget.service.shareText(widget.post);
                  await SharePlus.instance.share(ShareParams(text: text));
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'share',
                  child: BrioText(tr('Share post', 'Compartir publicación')),
                ),
              ],
            ),
          const SizedBox(width: 4),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.divider),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverToBoxAdapter(
                  child: _CommentsPostContext(
                    post: widget.post,
                    reacted: _reacted,
                    reactionCount: _reactionCount,
                    viewerReaction: _viewerReaction,
                    reactionSummary: _reactionSummary,
                    onReact: _savingReaction ? null : () => _toggleReaction(),
                    onReactionSelected: _toggleReaction,
                    onViewReactions: _showPostReactions,
                    onComment: () => _focusNode.requestFocus(),
                    onShare: widget.post.canShareExternally
                        ? () async {
                            final text = await widget.service.shareText(
                              widget.post,
                            );
                            await SharePlus.instance.share(
                              ShareParams(text: text),
                            );
                          }
                        : null,
                    onOpenProfile: () =>
                        widget.onOpenProfile(widget.post.author.userId),
                  ),
                ),
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16, 13, 16, 12),
                    child: BrioText(
                      'Most relevant',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                if (comments == null)
                  const SliverToBoxAdapter(
                    child: SizedBox(height: 300, child: _CommentsSkeleton()),
                  )
                else if (_error != null)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _CommentsMessage(
                      icon: Icons.cloud_off_outlined,
                      text: _error!,
                      onRetry: _load,
                    ),
                  )
                else if (mainComments!.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: _CommentsMessage(
                      icon: Icons.chat_bubble_outline_rounded,
                      text: 'No comments yet. Be the first to comment.',
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
                    sliver: SliverList.separated(
                      itemCount: mainComments!.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 18),
                      itemBuilder: (_, index) {
                        final comment = mainComments![index];
                        final replies = comments!
                            .where(
                              (item) =>
                                  item.parentCommentId == comment.commentId,
                            )
                            .toList();
                        return _CommentThread(
                          comment: comment,
                          replies: replies,
                          expanded: _expandedReplies.contains(
                            comment.commentId,
                          ),
                          onToggleReplies: () => setState(() {
                            if (!_expandedReplies.add(comment.commentId))
                              _expandedReplies.remove(comment.commentId);
                          }),
                          onReply: _replyTo,
                          onReact: _reactToComment,
                          onOpenProfile: widget.onOpenProfile,
                          onDelete: _delete,
                          onReport: (item) => showReportContentSheet(
                            context,
                            targetType: SafetyTargetType.comment,
                            targetId: item.commentId,
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          Container(
            decoration: const BoxDecoration(
              color: AppColors.white,
              border: Border(top: BorderSide(color: AppColors.divider)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_replyingTo != null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: BrioText(
                              '${tr('Replying to', 'Respondiendo a')} ${_replyingTo!.author.displayName}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () => setState(() => _replyingTo = null),
                            icon: const Icon(Icons.close_rounded, size: 19),
                          ),
                        ],
                      ),
                    ),
                  SizedBox(
                    height: 48,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      children: ['❤️', '🙌', '🔥', '👏', '🥊', '😍', '😮', '😂']
                          .map(
                            (emoji) => InkWell(
                              onTap: () => _insertEmoji(emoji),
                              borderRadius: BorderRadius.circular(20),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                ),
                                child: BrioText(
                                  emoji,
                                  style: const TextStyle(fontSize: 24),
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 2, 10, 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _controller,
                            focusNode: _focusNode,
                            minLines: 1,
                            maxLines: 4,
                            textCapitalization: TextCapitalization.sentences,
                            onSubmitted: (_) => _send(),
                            decoration: InputDecoration(
                              hintText: _replyingTo == null
                                  ? '${tr('Comment as', 'Comentar como')} ${widget.viewerDisplayName}'
                                  : '${tr('Reply to', 'Responder a')} ${_replyingTo!.author.displayName}',
                              hintStyle: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 14,
                              ),
                              filled: true,
                              fillColor: const Color(0xFFF0F2F5),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 17,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(26),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 7),
                        IconButton.filled(
                          onPressed: _sending ? null : _send,
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: AppColors.white,
                          ),
                          icon: _sending
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.white,
                                  ),
                                )
                              : const Icon(Icons.send_rounded, size: 21),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CommentsPostContext extends StatelessWidget {
  const _CommentsPostContext({
    required this.post,
    required this.reacted,
    required this.reactionCount,
    required this.viewerReaction,
    required this.reactionSummary,
    required this.onReact,
    required this.onReactionSelected,
    required this.onViewReactions,
    required this.onComment,
    required this.onShare,
    required this.onOpenProfile,
  });
  final SocialPost post;
  final bool reacted;
  final int reactionCount;
  final String? viewerReaction;
  final Map<String, int> reactionSummary;
  final VoidCallback? onReact;
  final ValueChanged<String> onReactionSelected;
  final VoidCallback onViewReactions;
  final VoidCallback onComment;
  final VoidCallback? onShare;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final media = post.attachments
        .where((item) => item.available && item.mediaUrl != null)
        .toList();
    final attachment = media.isEmpty ? null : media.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 13, 16, 10),
          child: Row(
            children: [
              InkWell(
                onTap: onOpenProfile,
                borderRadius: BorderRadius.circular(24),
                child: _Avatar(
                  name: post.author.displayName,
                  url: post.author.avatarUrl,
                  radius: 21,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: onOpenProfile,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      BrioText(
                        post.author.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      BrioText(
                        _time(post.createdAt),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (post.text.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
            child: BrioText(
              post.text,
              style: const TextStyle(
                fontSize: 15,
                height: 1.38,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        if (post.originalPost != null) _RepostPreview(post: post.originalPost!),
        if (attachment != null)
          LayoutBuilder(
            builder: (context, constraints) {
              final mediaHeight = (constraints.maxWidth * 1.05)
                  .clamp(280.0, MediaQuery.sizeOf(context).height * .56)
                  .toDouble();
              return SizedBox(
                width: double.infinity,
                height: mediaHeight,
                child: attachment.isVideo
                    ? _FeedVideo(url: attachment.mediaUrl!)
                    : Image.network(
                        attachment.mediaUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const ColoredBox(
                          color: AppColors.surfaceMuted,
                          child: Center(
                            child: Icon(Icons.broken_image_outlined),
                          ),
                        ),
                      ),
              );
            },
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: Row(
            children: [
              InkWell(
                onTap: reactionCount > 0 ? onViewReactions : null,
                borderRadius: BorderRadius.circular(18),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      _ReactionFaces(summary: reactionSummary),
                      if (reactionSummary.isNotEmpty) const SizedBox(width: 6),
                      BrioText(
                        '$reactionCount',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              Flexible(
                child: BrioText(
                  '${post.commentCount} ${tr('comments', 'comentarios')}',
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        SizedBox(
          height: 48,
          child: Row(
            children: [
              Expanded(
                child: Center(
                  child: _ReactionAction(
                    viewerReaction: viewerReaction,
                    enabled: onReact != null,
                    count: reactionCount,
                    summary: reactionSummary,
                    onTap: onReact ?? () {},
                    onSelected: onReactionSelected,
                  ),
                ),
              ),
              Expanded(
                child: TextButton.icon(
                  onPressed: onComment,
                  icon: const Icon(Icons.chat_bubble_outline_rounded),
                  label: BrioOneLine(tr('Comment', 'Comentar')),
                ),
              ),
              Expanded(
                child: TextButton.icon(
                  onPressed: onShare,
                  icon: const Icon(Icons.share_outlined),
                  label: BrioOneLine(tr('Share', 'Compartir')),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
      ],
    );
  }
}

class _CommentThread extends StatelessWidget {
  const _CommentThread({
    required this.comment,
    required this.replies,
    required this.expanded,
    required this.onToggleReplies,
    required this.onReply,
    required this.onReact,
    required this.onOpenProfile,
    required this.onDelete,
    required this.onReport,
  });
  final SocialComment comment;
  final List<SocialComment> replies;
  final bool expanded;
  final VoidCallback onToggleReplies;
  final ValueChanged<SocialComment> onReply;
  final void Function(SocialComment, [String?]) onReact;
  final ValueChanged<String> onOpenProfile;
  final ValueChanged<SocialComment> onDelete;
  final ValueChanged<SocialComment> onReport;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _CommentRow(
        comment: comment,
        onOpenProfile: () => onOpenProfile(comment.author.userId),
        onReply: () => onReply(comment),
        onReact: ([type]) => onReact(comment, type),
        onDelete: comment.canDelete ? () => onDelete(comment) : null,
        onReport: comment.canDelete ? null : () => onReport(comment),
      ),
      if (replies.isNotEmpty) ...[
        Padding(
          padding: const EdgeInsets.only(left: 50, top: 7),
          child: InkWell(
            onTap: onToggleReplies,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
              child: BrioText(
                expanded
                    ? tr('Hide replies', 'Ocultar respuestas')
                    : '${tr('View', 'Ver')} ${replies.length} ${replies.length == 1 ? tr('reply', 'respuesta') : tr('replies', 'respuestas')}',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
        if (expanded)
          Padding(
            padding: const EdgeInsets.only(left: 42, top: 10),
            child: Column(
              children: [
                for (var index = 0; index < replies.length; index++) ...[
                  _CommentRow(
                    comment: replies[index],
                    compact: true,
                    onOpenProfile: () =>
                        onOpenProfile(replies[index].author.userId),
                    onReply: () => onReply(comment),
                    onReact: ([type]) => onReact(replies[index], type),
                    onDelete: replies[index].canDelete
                        ? () => onDelete(replies[index])
                        : null,
                    onReport: replies[index].canDelete
                        ? null
                        : () => onReport(replies[index]),
                  ),
                  if (index != replies.length - 1) const SizedBox(height: 14),
                ],
              ],
            ),
          ),
      ],
    ],
  );
}

class _CommentRow extends StatelessWidget {
  const _CommentRow({
    required this.comment,
    required this.onOpenProfile,
    required this.onReply,
    required this.onReact,
    this.onDelete,
    this.onReport,
    this.compact = false,
  });
  final SocialComment comment;
  final VoidCallback onOpenProfile;
  final VoidCallback onReply;
  final void Function([String?]) onReact;
  final VoidCallback? onDelete;
  final VoidCallback? onReport;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final avatarUrl = comment.author.avatarUrl;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: onOpenProfile,
          child: CircleAvatar(
            radius: compact ? 16 : 20,
            backgroundColor: AppColors.primarySoft,
            backgroundImage: avatarUrl == null ? null : NetworkImage(avatarUrl),
            child: avatarUrl == null
                ? BrioText(
                    comment.author.initials,
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  )
                : null,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: InkWell(
                      onTap: onOpenProfile,
                      child: BrioText(
                        comment.author.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: BrioText(
                      '· ${_time(comment.createdAt)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (onDelete != null || onReport != null)
                    SizedBox(
                      width: 30,
                      height: 22,
                      child: FittedBox(
                        child: PopupMenuButton<String>(
                          padding: EdgeInsets.zero,
                          icon: const Icon(
                            Icons.more_horiz_rounded,
                            color: AppColors.textSecondary,
                          ),
                          onSelected: (value) {
                            if (value == 'delete') onDelete?.call();
                            if (value == 'report') onReport?.call();
                          },
                          itemBuilder: (_) => [
                            if (onDelete != null)
                              const PopupMenuItem(
                                value: 'delete',
                                child: BrioText('Delete comment'),
                              ),
                            if (onReport != null)
                              PopupMenuItem(
                                value: 'report',
                                child: BrioText(
                                  tr('Report comment', 'Reportar comentario'),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              BrioText(
                comment.text,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.36,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  InkWell(
                    onTap: onReply,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 2,
                        horizontal: 1,
                      ),
                      child: BrioText(
                        tr('Reply', 'Responder'),
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  GestureDetector(
                    onLongPressStart: (details) async {
                      final choice = await _showReactionPicker(
                        context,
                        details.globalPosition,
                      );
                      if (choice != null) onReact(choice);
                    },
                    child: InkWell(
                      onTap: () => onReact(),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 2,
                          horizontal: 3,
                        ),
                        child: BrioText(
                          comment.viewerReaction == null
                              ? tr('Like', 'Me gusta')
                              : (_reactionLabel[comment.viewerReaction] ??
                                    'Like'),
                          style: TextStyle(
                            fontSize: 12.5,
                            color: comment.viewerReaction == null
                                ? AppColors.textSecondary
                                : _reactionColor(comment.viewerReaction),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (comment.reactionCount > 0) ...[
                    const Spacer(),
                    _ReactionFaces(summary: comment.reactionSummary),
                    const SizedBox(width: 4),
                    BrioText(
                      '${comment.reactionCount}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CommentsMessage extends StatelessWidget {
  const _CommentsMessage({
    required this.icon,
    required this.text,
    this.onRetry,
  });
  final IconData icon;
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 36, color: AppColors.primary),
          const SizedBox(height: 12),
          BrioText(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary, height: 1.4),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            TextButton(onPressed: onRetry, child: const BrioText('Try again')),
          ],
        ],
      ),
    ),
  );
}

class _FeedVideo extends StatefulWidget {
  const _FeedVideo({required this.url, this.immersive = false});
  final String url;
  final bool immersive;
  @override
  State<_FeedVideo> createState() => _FeedVideoState();
}

class _FeedVideoState extends State<_FeedVideo> with WidgetsBindingObserver {
  late final VideoPlayerController _controller;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _initialize();
  }

  Future<void> _initialize() async {
    await _controller.initialize();
    await _controller.setLooping(true);
    await _controller.setVolume(0);
    await _controller.play();
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_controller.value.isInitialized) return;
    if (state == AppLifecycleState.resumed) {
      _controller.play();
    } else {
      _controller.pause();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  void _togglePlayback() {
    setState(() {
      _controller.value.isPlaying ? _controller.pause() : _controller.play();
    });
  }

  @override
  Widget build(BuildContext context) {
    final video = _controller.value.isInitialized
        ? GestureDetector(
            onTap: _togglePlayback,
            child: widget.immersive
                ? FittedBox(
                    fit: BoxFit.cover,
                    child: SizedBox(
                      width: _controller.value.size.width,
                      height: _controller.value.size.height,
                      child: VideoPlayer(_controller),
                    ),
                  )
                : VideoPlayer(_controller),
          )
        : widget.immersive
        ? const _ImmersiveMediaPlaceholder()
        : const _MediaLoadingPlaceholder(aspectRatio: 16 / 9);
    final content = Stack(
      children: [
        Positioned.fill(child: video),
        if (_controller.value.isInitialized)
          Positioned(
            right: 12,
            bottom: 12,
            child: Material(
              color: const Color(0xB3070815),
              shape: const CircleBorder(),
              child: IconButton(
                tooltip: _controller.value.volume == 0
                    ? 'Turn sound on'
                    : 'Mute',
                onPressed: () async {
                  await _controller.setVolume(
                    _controller.value.volume == 0 ? 1 : 0,
                  );
                  if (mounted) setState(() {});
                },
                icon: Icon(
                  _controller.value.volume == 0
                      ? Icons.volume_off_rounded
                      : Icons.volume_up_rounded,
                  color: AppColors.white,
                ),
              ),
            ),
          ),
      ],
    );
    if (widget.immersive) {
      return ColoredBox(
        color: Colors.black,
        child: SizedBox.expand(child: content),
      );
    }
    return AspectRatio(
      aspectRatio: _controller.value.isInitialized
          ? _controller.value.aspectRatio
          : 16 / 9,
      child: content,
    );
  }
}

class _FeedSkeletonCard extends StatelessWidget {
  const _FeedSkeletonCard({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 6, bottom: 4),
      color: AppColors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 13, 15, 11),
            child: Row(
              children: [
                const _SkeletonBlock(width: 44, height: 44, circular: true),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      _SkeletonBlock(width: 150, height: 12),
                      SizedBox(height: 8),
                      _SkeletonBlock(width: 92, height: 9),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 2, 16, 13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SkeletonBlock(width: double.infinity, height: 11),
                SizedBox(height: 7),
                _SkeletonBlock(width: 235, height: 11),
              ],
            ),
          ),
          AspectRatio(
            aspectRatio: compact ? 1.6 : 1.15,
            child: const ColoredBox(color: Color(0xFFF0EEE8)),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                _SkeletonBlock(width: 66, height: 11),
                Spacer(),
                _SkeletonBlock(width: 94, height: 11),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MediaLoadingPlaceholder extends StatelessWidget {
  const _MediaLoadingPlaceholder({this.aspectRatio = 1});

  final double aspectRatio;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: const ColoredBox(
        color: Color(0xFFF0EEE8),
        child: Center(
          child: Icon(Icons.image_outlined, color: Color(0xFFCECAC0), size: 32),
        ),
      ),
    );
  }
}

class _CommentsSkeleton extends StatelessWidget {
  const _CommentsSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 12),
      itemCount: 5,
      separatorBuilder: (_, __) => const SizedBox(height: 4),
      itemBuilder: (_, index) => const ListTile(
        leading: _SkeletonBlock(width: 38, height: 38, circular: true),
        title: _SkeletonBlock(width: 190, height: 10),
        subtitle: Padding(
          padding: EdgeInsets.only(top: 7),
          child: _SkeletonBlock(width: 82, height: 8),
        ),
      ),
    );
  }
}

class _SkeletonBlock extends StatelessWidget {
  const _SkeletonBlock({
    required this.width,
    required this.height,
    this.circular = false,
  });

  final double width;
  final double height;
  final bool circular;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFE9E7E1),
        shape: circular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circular ? null : BorderRadius.circular(99),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, required this.url, required this.radius});
  final String name;
  final String? url;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final parts = name.trim().split(RegExp(r'\s+'));
    final initials = parts.isEmpty
        ? 'B'
        : (parts.length == 1
                  ? parts.first[0]
                  : '${parts.first[0]}${parts.last[0]}')
              .toUpperCase();
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.primary,
      foregroundImage: url == null ? null : NetworkImage(url!),
      child: BrioText(
        initials,
        style: const TextStyle(
          color: AppColors.white,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.detail,
    this.action,
    this.actionLabel = 'Try again',
  });
  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback? action;
  final String actionLabel;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(34),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: AppColors.primarySoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 28, color: AppColors.primary),
          ),
          const SizedBox(height: 16),
          BrioText(
            translateUi(title),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          BrioText(
            translateUi(detail),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13.5,
              height: 1.5,
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: 20),
            FilledButton(
              onPressed: action,
              child: BrioText(translateUi(actionLabel)),
            ),
          ],
        ],
      ),
    ),
  );
}

String _role(String value) {
  final role = value.trim().toLowerCase();
  if (role.isEmpty) return translateUi('BRIMX member');
  return '${role[0].toUpperCase()}${role.substring(1)}';
}

String _time(DateTime? date) {
  if (date == null) return translateUi('Just now');
  final difference = DateTime.now().toUtc().difference(date.toUtc());
  if (difference.inMinutes < 1) return translateUi('Just now');
  if (difference.inHours < 1) return '${difference.inMinutes}m';
  if (difference.inDays < 1) return '${difference.inHours}h';
  if (difference.inDays < 7) return '${difference.inDays}d';
  return '${date.day}/${date.month}/${date.year}';
}
