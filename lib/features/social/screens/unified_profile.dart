part of 'social_feed_screen.dart';

/// One profile layout for everyone (boxer, promoter, trainer, member), opened
/// from the bottom bar, a feed avatar or name, a repost's original creator,
/// a notification or the dashboard.
///
/// Compact header (photo, name, class, W–L–D, follower counts), a ••• button
/// for full boxing details, then Posts / Reposts / Activity / Gallery tabs
/// that are visible straight away.
class SocialProfileScreen extends StatefulWidget {
  const SocialProfileScreen({
    required this.userId,
    required this.viewerUserId,
    this.embedded = false,
    this.onOpenSettings,
    this.onSignOut,
    super.key,
  });

  final String userId;
  final String viewerUserId;

  /// True when shown as a bottom-bar tab (no back arrow).
  final bool embedded;

  /// Own profile only: opens the role's settings screen.
  final VoidCallback? onOpenSettings;
  final Future<void> Function()? onSignOut;

  @override
  State<SocialProfileScreen> createState() => _SocialProfileScreenState();
}

class _SocialProfileScreenState extends State<SocialProfileScreen>
    with TickerProviderStateMixin {
  late final SocialService _service = SocialService();
  late final ProfileService _profiles = ProfileService();

  /// Posts · Reposts · Activity · Gallery, plus Trophies on boxer profiles
  /// (UAT V2-005). Rebuilt once we know whether this is a boxer.
  late TabController _tabs = _newTabs(4);

  TabController _newTabs(int length) {
    final c = TabController(length: length, vsync: this);
    c.addListener(() {
      if (c.index == 2 && _activity == null) _loadActivity();
    });
    return c;
  }

  void _syncTabs() {
    final want = _boxing != null ? 5 : 4;
    if (_tabs.length == want) return;
    final keep = _tabs.index.clamp(0, want - 1);
    _tabs.dispose();
    _tabs = _newTabs(want)..index = keep;
  }

  SocialProfile? _profile;
  BoxingDetails? _boxing;
  List<SocialPost> _posts = <SocialPost>[];
  String? _cursor;
  bool _loadingMore = false;
  List<ActivityItem>? _activity;
  bool _loading = true;
  bool _savingFollow = false;

  bool get _isSelf => _profile?.isSelf ?? Viewer.isMe(widget.userId);

  @override
  void initState() {
    super.initState();
    _load();
    _loadBiometricState();
    // A post finishing in the background appears on its author's profile.
    _createdSubscription = PostUploadController.instance.created.listen((post) {
      if (!mounted || post.author.userId != widget.userId) return;
      setState(() {
        _posts.removeWhere((item) => item.postId == post.postId);
        _posts.insert(0, post);
      });
    });
  }

  StreamSubscription<SocialPost>? _createdSubscription;

  @override
  void dispose() {
    _createdSubscription?.cancel();
    _tabs.dispose();
    _service.dispose();
    _profiles.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = _profile == null);
    try {
      final results = await Future.wait<Object?>([
        _service.getProfile(widget.userId),
        _service.getProfilePosts(widget.userId),
        _profiles.boxing(widget.userId).catchError((_) => null),
      ]);
      if (!mounted) return;
      final page = results[1] as SocialFeedPage;
      setState(() {
        _profile = results[0] as SocialProfile;
        _posts = page.posts;
        _cursor = page.nextCursor;
        _boxing = results[2] as BoxingDetails?;
        _loading = false;
        _syncTabs();
      });
    } catch (error) {
      if (!mounted) return;
      debugPrint('BRIO_PROFILE_LOAD_FAILED: $error');
      setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    final cursor = _cursor;
    if (cursor == null || _loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      final page = await _service.getProfilePosts(
        widget.userId,
        cursor: cursor,
      );
      if (!mounted) return;
      setState(() {
        _posts = [..._posts, ...page.posts];
        _cursor = page.nextCursor;
      });
    } catch (_) {
      // Keep what is on screen; the next scroll retries.
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _loadActivity() async {
    try {
      final items = await _profiles.activity(widget.userId);
      if (mounted) setState(() => _activity = items);
    } catch (_) {
      if (mounted) setState(() => _activity = const <ActivityItem>[]);
    }
  }

  Future<void> _toggleFollow() async {
    final profile = _profile;
    if (profile == null || profile.isSelf || _savingFollow) return;
    setState(() => _savingFollow = true);
    try {
      await _service.setFollowing(widget.userId, !profile.isFollowing);
      final fresh = await _service.getProfile(widget.userId);
      if (mounted) setState(() => _profile = fresh);
    } catch (error) {
      _toast(error.toString());
    } finally {
      if (mounted) setState(() => _savingFollow = false);
    }
  }

  void _message() {
    final profile = _profile;
    if (profile == null) return;
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => DirectChatScreen(
          targetUserId: widget.userId,
          currentUserId: widget.viewerUserId,
          displayName: profile.author.displayName,
          role: _role(profile.author.role),
          avatarUrl: profile.author.avatarUrl,
        ),
      ),
    );
  }

  void _connections(String kind) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _ConnectionsScreen(
          profileUserId: widget.userId,
          viewerUserId: widget.viewerUserId,
          kind: kind,
          service: _service,
        ),
      ),
    );
  }

  Future<void> _openDetails() async {
    final profile = _profile;
    if (profile == null) return;
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => BoxingDetailsScreen(
          userId: widget.userId,
          displayName: profile.author.displayName,
          initial: _boxing,
          editable: _isSelf,
        ),
      ),
    );
    if (changed == true) _load();
  }

  Future<void> _report() async {
    final sent = await showReportContentSheet(
      context,
      targetType: SafetyTargetType.profile,
      targetId: widget.userId,
    );
    if (sent == true) _toast(tr('Report submitted.', 'Reporte enviado.'));
  }

  Future<void> _block() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: BrioText(tr('Block this account?', '¿Bloquear esta cuenta?')),
        content: BrioText(
          tr(
            'You will no longer see each other’s posts or messages.',
            'Ya no verán sus publicaciones ni mensajes.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: BrioText(tr('Cancel', 'Cancelar')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: BrioText(tr('Block', 'Bloquear')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final safety = SafetyService();
    try {
      await safety.block(widget.userId);
      if (mounted) Navigator.of(context).maybePop();
    } catch (error) {
      _toast(error.toString());
    } finally {
      safety.dispose();
    }
  }

  bool _coverBusy = false;
  bool? _biometricOn;

  Future<void> _loadBiometricState() async {
    if (!Viewer.isMe(widget.userId)) return;
    final available = await BiometricService.isAvailable();
    final on = await SessionService.isBiometricEnabled();
    if (mounted) setState(() => _biometricOn = available ? on : null);
  }

  /// UAT V3-005: the owner picks their own header image (any role).
  Future<void> _changeCover() async {
    if (_coverBusy) return;
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 2200,
      imageQuality: 86,
    );
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    final lower = picked.name.toLowerCase();
    final contentType = lower.endsWith('.png')
        ? 'image/png'
        : lower.endsWith('.webp')
        ? 'image/webp'
        : 'image/jpeg';
    if (bytes.length > 8 * 1024 * 1024) {
      _toast(tr('Choose an image under 8 MB.', 'Elige una imagen de menos de 8 MB.'));
      return;
    }
    final save = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BrioText(
                tr('Preview your header', 'Vista previa del encabezado'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              // Same shape as the header, filled without stretching.
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: AspectRatio(
                  aspectRatio: 2.6,
                  child: Image.memory(bytes, fit: BoxFit.cover),
                ),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => Navigator.pop(sheetContext, true),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  backgroundColor: AppColors.primary,
                ),
                child: BrioText(tr('Save header', 'Guardar encabezado')),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.pop(sheetContext, false),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                child: BrioText(tr('Cancel', 'Cancelar')),
              ),
            ],
          ),
        ),
      ),
    );
    if (save != true || !mounted) return;
    setState(() => _coverBusy = true);
    try {
      await _service.uploadCover(bytes: bytes, contentType: contentType);
      final fresh = await _service.getProfile(widget.userId);
      if (mounted) setState(() => _profile = fresh);
      _toast(tr('Header updated.', 'Encabezado actualizado.'));
    } catch (error) {
      _toast(
        error is ApiException
            ? error.message
            : tr('The header could not be saved. Try again.', 'No se pudo guardar el encabezado. Inténtalo de nuevo.'),
      );
    } finally {
      if (mounted) setState(() => _coverBusy = false);
    }
  }

  bool _avatarBusy = false;

  /// PR-UAT-V4-005: the owner changes their personal profile picture
  /// (not the header). JPG, PNG or WebP up to 5 MB, previewed as a circle.
  Future<void> _changeAvatar() async {
    if (_avatarBusy) return;
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 88,
    );
    if (picked == null || !mounted) return;
    final lower = picked.name.toLowerCase();
    // Resized gallery images come back as JPEG unless they are PNG/WebP;
    // anything else (GIF, video, documents) is refused.
    final ext = lower.contains('.') ? lower.split('.').last : '';
    final String? contentType = switch (ext) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'jpg' || 'jpeg' || 'heic' || 'heif' || '' => 'image/jpeg',
      _ => null,
    };
    if (contentType == null) {
      _toast(
        tr(
          'Choose a JPG, PNG or WebP image.',
          'Elige una imagen JPG, PNG o WebP.',
        ),
      );
      return;
    }
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    if (bytes.length > 5 * 1024 * 1024) {
      _toast(
        tr(
          'Choose an image under 5 MB.',
          'Elige una imagen de menos de 5 MB.',
        ),
      );
      return;
    }
    final save = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BrioText(
                tr('Preview your profile picture', 'Vista previa de tu foto de perfil'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 16),
              ClipOval(
                child: SizedBox(
                  width: 168,
                  height: 168,
                  child: Image.memory(bytes, fit: BoxFit.cover),
                ),
              ),
              const SizedBox(height: 8),
              BrioText(
                tr(
                  'This is how it will look on your profile and posts.',
                  'Así se verá en tu perfil y en tus publicaciones.',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => Navigator.pop(sheetContext, true),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  backgroundColor: AppColors.primary,
                ),
                child: BrioText(tr('Save picture', 'Guardar foto')),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.pop(sheetContext, false),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                child: BrioText(tr('Cancel', 'Cancelar')),
              ),
            ],
          ),
        ),
      ),
    );
    if (save != true || !mounted) return;
    setState(() => _avatarBusy = true);
    try {
      final url = await _service.uploadAvatar(bytes: bytes, contentType: contentType);
      final fresh = await _service.getProfile(widget.userId);
      if (mounted) setState(() => _profile = fresh);
      Viewer.updateAvatar(url ?? fresh.author.avatarUrl);
      _toast(tr('Profile picture updated.', 'Foto de perfil actualizada.'));
    } catch (error) {
      _toast(
        error is ApiException
            ? error.message
            : tr(
                'The picture could not be saved. Try again.',
                'No se pudo guardar la foto. Inténtalo de nuevo.',
              ),
      );
    } finally {
      if (mounted) setState(() => _avatarBusy = false);
    }
  }

  Future<void> _restoreCover() async {
    if (_coverBusy) return;
    setState(() => _coverBusy = true);
    try {
      await _service.removeCover();
      final fresh = await _service.getProfile(widget.userId);
      if (mounted) setState(() => _profile = fresh);
      _toast(tr('Default header restored.', 'Encabezado predeterminado restaurado.'));
    } catch (error) {
      _toast(error is ApiException ? error.message : '$error');
    } finally {
      if (mounted) setState(() => _coverBusy = false);
    }
  }

  /// Fingerprint / face sign-in on or off (UAT V3-005, option B).
  Future<void> _toggleBiometric() async {
    if (_biometricOn == true) {
      await SessionService.disableBiometric();
      if (mounted) setState(() => _biometricOn = false);
      _toast(tr('Fingerprint sign-in turned off.', 'Entrada con huella desactivada.'));
      return;
    }
    if (!await BiometricService.authenticate()) return;
    final ok = await SessionService.enableBiometric();
    if (mounted) setState(() => _biometricOn = ok);
    if (ok) _toast(tr('Fingerprint sign-in is on.', 'Entrada con huella activada.'));
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: BrioText(text)));
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    if (_loading) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: _ProfilePageSkeleton(),
      );
    }
    if (profile == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: widget.embedded ? null : AppBar(),
        body: Center(
          child: BrioEmptyState(
            icon: Icons.person_off_outlined,
            title: tr('Profile unavailable', 'Perfil no disponible'),
            message: tr(
              'This account may be private, blocked or no longer active.',
              'Esta cuenta puede ser privada, estar bloqueada o ya no estar activa.',
            ),
            actionLabel: tr('Try again', 'Reintentar'),
            onAction: _load,
          ),
        ),
      );
    }

    final originals = _posts.where((p) => p.originalPost == null).toList();
    final reposts = _posts.where((p) => p.originalPost != null).toList();
    final media = <SocialAttachment>[
      for (final p in _posts)
        for (final a in [...p.attachments, ...?p.originalPost?.attachments])
          if (a.available && a.mediaUrl != null) a,
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.extentAfter < 500) _loadMore();
          return false;
        },
        child: NestedScrollView(
          headerSliverBuilder: (context, _) => [
            SliverToBoxAdapter(
              child: _UnifiedProfileHeader(
                profile: profile,
                boxing: _boxing,
                embedded: widget.embedded,
                savingFollow: _savingFollow,
                onFollow: _toggleFollow,
                onMessage: _message,
                onFollowers: () => _connections('followers'),
                onFollowing: () => _connections('following'),
                onDetails: _openDetails,
                onSettings: widget.onOpenSettings,
                onSignOut: widget.onSignOut,
                onReport: _report,
                onBlock: _block,
                coverBusy: _coverBusy,
                avatarBusy: _avatarBusy,
                onChangeAvatar: profile.isSelf ? _changeAvatar : null,
                onChangeCover: profile.isSelf ? _changeCover : null,
                onRestoreCover: profile.isSelf && profile.coverUrl != null
                    ? _restoreCover
                    : null,
                biometricOn: profile.isSelf ? _biometricOn : null,
                onToggleBiometric: _toggleBiometric,
              ),
            ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _TabsDelegate(
                TabBar(
                  controller: _tabs,
                  // UAT V2-004: scroll instead of cutting words
                  // ("Publicaci…", "Activid…").
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  labelPadding: const EdgeInsets.symmetric(horizontal: 14),
                  labelColor: AppColors.primary,
                  unselectedLabelColor: AppColors.textSecondary,
                  indicatorColor: AppColors.brandGold,
                  indicatorWeight: 3,
                  indicatorSize: TabBarIndicatorSize.label,
                  dividerColor: Colors.transparent,
                  labelStyle: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                  unselectedLabelStyle: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                  tabs: [
                    Tab(text: tr('Posts', 'Publicaciones')),
                    Tab(text: tr('Reposts', 'Reposts')),
                    Tab(text: tr('Activity', 'Actividad')),
                    Tab(text: tr('Gallery', 'Galería')),
                    if (_boxing != null) Tab(text: tr('Trophies', 'Trofeos')),
                  ],
                ),
              ),
            ),
          ],
          body: TabBarView(
            controller: _tabs,
            children: [
              _postList(
                originals,
                tr('No posts yet', 'Aún no hay publicaciones'),
              ),
              _postList(reposts, tr('No reposts yet', 'Aún no hay reposts')),
              _activityTab(),
              _ProfileGallery(media: media),
              if (_boxing != null)
                _TrophiesTab(userId: widget.userId, service: _service),
            ],
          ),
        ),
      ),
    );
  }

  Widget _postList(List<SocialPost> posts, String emptyTitle) {
    if (posts.isEmpty) {
      return ListView(children: [BrioEmptyState(title: emptyTitle)]);
    }
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: posts.length + (_loadingMore ? 1 : 0),
        itemBuilder: (context, i) {
          if (i >= posts.length) {
            return const Padding(
              padding: EdgeInsets.all(18),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            );
          }
          final post = posts[i];
          return _PostCard(
            post: post,
            service: _service,
            viewerUserId: widget.viewerUserId,
            viewerDisplayName: Viewer.displayName,
            following: _profile?.isFollowing ?? false,
            onFollowingChanged: (_) => _load(),
            onDeleted: () => setState(
              () => _posts.removeWhere((p) => p.postId == post.postId),
            ),
            onCommentAdded: () async {},
            onReposted: _load,
            onOpenProfile: post.author.userId == widget.userId
                ? null
                : () => openBrioProfile(context, post.author.userId),
          );
        },
      ),
    );
  }

  Widget _activityTab() {
    final items = _activity;
    if (items == null) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    if (items.isEmpty) {
      return ListView(
        children: [
          BrioEmptyState(
            title: tr('No activity yet', 'Aún no hay actividad'),
            message: tr(
              'Comments and replies will show here.',
              'Aquí aparecerán comentarios y respuestas.',
            ),
          ),
        ],
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final a = items[i];
        return BrioCard(
          onTap: () => openBrioPost(context, a.postId),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: BrioText(
                      tr(
                        'Commented on ${a.postAuthorName}’s post',
                        'Comentó la publicación de ${a.postAuthorName}',
                      ),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  Flexible(
                    child: BrioText(
                      brioTimeAgo(a.createdAt),
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              BrioText(
                a.text,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.4,
                  color: AppColors.textPrimary,
                ),
              ),
              if (a.postText.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: BrioText(
                    a.postText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _UnifiedProfileHeader extends StatelessWidget {
  const _UnifiedProfileHeader({
    required this.profile,
    required this.boxing,
    required this.embedded,
    required this.savingFollow,
    required this.onFollow,
    required this.onMessage,
    required this.onFollowers,
    required this.onFollowing,
    required this.onDetails,
    required this.onSettings,
    required this.onSignOut,
    required this.onReport,
    required this.onBlock,
    this.coverBusy = false,
    this.avatarBusy = false,
    this.onChangeAvatar,
    this.onChangeCover,
    this.onRestoreCover,
    this.biometricOn,
    this.onToggleBiometric,
  });

  final SocialProfile profile;
  final bool coverBusy;

  /// Own profile only (PR-UAT-V4-005): change the personal profile picture.
  final bool avatarBusy;
  final VoidCallback? onChangeAvatar;

  /// Own profile only (UAT V3-005): change or restore the header image.
  final VoidCallback? onChangeCover, onRestoreCover;

  /// Null hides the switch (other people's profiles, or no biometrics).
  final bool? biometricOn;
  final VoidCallback? onToggleBiometric;
  final BoxingDetails? boxing;
  final bool embedded, savingFollow;
  final VoidCallback onFollow, onMessage, onFollowers, onFollowing, onDetails;
  final VoidCallback? onSettings;
  final Future<void> Function()? onSignOut;
  final VoidCallback onReport, onBlock;

  @override
  Widget build(BuildContext context) {
    final author = profile.author;
    final b = boxing;
    final canPop = !embedded && Navigator.of(context).canPop();
    final weightClass = b?.weightClass ?? profile.weightClass;
    final missing = profile.isSelf && b != null
        ? b.missingForMatching
        : const <String>[];

    // The avatar sits on top of everything (cover + white section) so the
    // white details area can never paint over the photo.
    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // UAT V3-005: the blue header reaches the top of the screen (no
            // white strip); the owner's own image replaces the BRIO default.
            SizedBox(
              height: 150 + MediaQuery.paddingOf(context).top,
              child: _CoverPanel(
                coverUrl: profile.coverUrl,
                busy: coverBusy,
                child: SafeArea(
                  bottom: false,
                  child: Row(
                    children: [
                      if (canPop)
                        IconButton(
                          tooltip: tr('Back', 'Atrás'),
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            color: Colors.white,
                          ),
                        )
                      else
                        const SizedBox(width: 18),
                      // UAT V2-001: BRIO lockup on the blue header.
                      const BrioPanelLogo(height: 24),
                      const Spacer(),
                      if (profile.isSelf && onSettings != null)
                        IconButton(
                          tooltip: tr('Settings', 'Configuración'),
                          onPressed: onSettings,
                          icon: const Icon(
                            Icons.settings_outlined,
                            color: Colors.white,
                          ),
                        ),
                      PopupMenuButton<String>(
                        icon: const Icon(
                          Icons.more_horiz_rounded,
                          color: Colors.white,
                        ),
                        onSelected: (value) {
                          switch (value) {
                            case 'details':
                              onDetails();
                            case 'report':
                              onReport();
                            case 'block':
                              onBlock();
                            case 'signout':
                              onSignOut?.call();
                            case 'avatar':
                              onChangeAvatar?.call();
                            case 'cover':
                              onChangeCover?.call();
                            case 'restoreCover':
                              onRestoreCover?.call();
                            case 'biometric':
                              onToggleBiometric?.call();
                          }
                        },
                        itemBuilder: (_) => [
                          if (b != null)
                            PopupMenuItem(
                              value: 'details',
                              child: BrioText(
                                tr('Boxing details', 'Detalles de boxeo'),
                              ),
                            ),
                          if (!profile.isSelf) ...[
                            PopupMenuItem(
                              value: 'report',
                              child: BrioText(tr('Report', 'Reportar')),
                            ),
                            PopupMenuItem(
                              value: 'block',
                              child: BrioText(tr('Block', 'Bloquear')),
                            ),
                          ],
                          if (onChangeAvatar != null)
                            PopupMenuItem(
                              value: 'avatar',
                              child: BrioText(
                                tr(
                                  'Change profile picture',
                                  'Cambiar foto de perfil',
                                ),
                              ),
                            ),
                          if (onChangeCover != null)
                            PopupMenuItem(
                              value: 'cover',
                              child: BrioText(
                                tr('Change header', 'Cambiar encabezado'),
                              ),
                            ),
                          if (onRestoreCover != null)
                            PopupMenuItem(
                              value: 'restoreCover',
                              child: BrioText(
                                tr(
                                  'Restore default header',
                                  'Restaurar encabezado',
                                ),
                              ),
                            ),
                          if (biometricOn != null)
                            PopupMenuItem(
                              value: 'biometric',
                              child: BrioText(
                                biometricOn!
                                    ? tr(
                                        'Turn off fingerprint sign-in',
                                        'Desactivar entrada con huella',
                                      )
                                    : tr(
                                        'Turn on fingerprint sign-in',
                                        'Activar entrada con huella',
                                      ),
                              ),
                            ),
                          if (profile.isSelf && onSignOut != null)
                            PopupMenuItem(
                              value: 'signout',
                              child: BrioText(tr('Sign out', 'Cerrar sesión')),
                            ),
                        ],
                      ),
                      const SizedBox(width: 4),
                    ],
                  ),
                ),
              ),
            ),
            Container(
              color: AppColors.white,
              padding: const EdgeInsets.fromLTRB(18, 46, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: BrioText(
                          author.displayName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                            letterSpacing: -.3,
                          ),
                        ),
                      ),
                      if (profile.verified) ...[
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.verified_rounded,
                          size: 19,
                          color: AppColors.primary,
                        ),
                      ],
                    ],
                  ),
                  if ((b?.ringName ?? '').isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: BrioText(
                        '“${b!.ringName}”',
                        style: const TextStyle(
                          fontSize: 13,
                          fontStyle: FontStyle.italic,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      BrioPill(roleLabel(author.role)),
                      if ((weightClass ?? '').isNotEmpty)
                        BrioPill(
                          translateUi(weightClass!),
                          color: AppColors.primary,
                          background: AppColors.primarySoft,
                          icon: Icons.fitness_center_rounded,
                        ),
                      if ((profile.location ?? '').isNotEmpty)
                        BrioPill(
                          profile.location!,
                          color: AppColors.textSecondary,
                          background: AppColors.background,
                          icon: Icons.place_outlined,
                        ),
                    ],
                  ),
                  // GT-UAT-008: accepted trainer and gym, compact, each
                  // opening the trainer's profile.
                  if ((profile.affiliation ?? b?.affiliation) != null) ...[
                    const SizedBox(height: 10),
                    _TeamLine(
                      team: (profile.affiliation ?? b?.affiliation)!,
                    ),
                  ],
                  if ((profile.bio ?? '').isNotEmpty) ...[
                    const SizedBox(height: 10),
                    BrioText(
                      profile.bio!,
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 1.45,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                  if (b != null) ...[
                    const SizedBox(height: 14),
                    _RecordStrip(boxing: b, onDetails: onDetails),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: BrioStat(
                          value: '${profile.followerCount}',
                          label: tr('Followers', 'Seguidores'),
                          onTap: onFollowers,
                        ),
                      ),
                      Expanded(
                        child: BrioStat(
                          value: '${profile.followingCount}',
                          label: tr('Following', 'Siguiendo'),
                          onTap: onFollowing,
                        ),
                      ),
                      Expanded(
                        child: BrioStat(
                          value: '${profile.postCount}',
                          label: tr('Posts', 'Publicaciones'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (profile.isSelf)
                    Row(
                      children: [
                        if (b != null)
                          Expanded(
                            child: _ProfileAction(
                              icon: Icons.edit_outlined,
                              label: tr('Edit details', 'Editar detalles'),
                              onPressed: onDetails,
                            ),
                          ),
                        if (b != null && onSettings != null)
                          const SizedBox(width: 10),
                        if (onSettings != null)
                          Expanded(
                            child: _ProfileAction(
                              icon: Icons.tune_rounded,
                              label: tr('Settings', 'Configuración'),
                              onPressed: onSettings!,
                            ),
                          ),
                      ],
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: savingFollow ? null : onFollow,
                            style: profile.isFollowing
                                ? FilledButton.styleFrom(
                                    backgroundColor: AppColors.primarySoft,
                                    foregroundColor: AppColors.primary,
                                  )
                                : null,
                            child: BrioText(
                              profile.isFollowing
                                  ? tr('Following', 'Siguiendo')
                                  : tr('Follow', 'Seguir'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _ProfileAction(
                            icon: Icons.mail_outline_rounded,
                            label: tr('Message', 'Mensaje'),
                            onPressed: onMessage,
                          ),
                        ),
                      ],
                    ),
                  if (missing.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _CompleteProfileHint(onTap: onDetails),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
        Positioned(
          left: 18,
          top: 150 - 40,
          child: _EditableAvatar(
            name: author.displayName,
            url: author.avatarUrl,
            busy: avatarBusy,
            onEdit: onChangeAvatar,
          ),
        ),
      ],
    );
  }
}

/// W–L–D at a glance with the ••• "More details" control right beside it.
class _RecordStrip extends StatelessWidget {
  const _RecordStrip({required this.boxing, required this.onDetails});

  final BoxingDetails boxing;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    final r = boxing.record;
    Widget cell(String value, String label, Color color) => Expanded(
      child: Column(
        children: [
          BrioText(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          BrioFitText(
            label,
            maxLines: 1,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 10),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          cell('${r.wins}', tr('Wins', 'Victorias'), AppColors.success),
          cell('${r.losses}', tr('Losses', 'Derrotas'), AppColors.error),
          cell('${r.draws}', tr('Draws', 'Empates'), AppColors.textPrimary),
          if (r.kos > 0) cell('${r.kos}', 'KO', AppColors.primary),
          Container(width: 1, height: 34, color: AppColors.divider),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton.filledTonal(
                  tooltip: tr('More details', 'Más detalles'),
                  onPressed: onDetails,
                  icon: const Icon(Icons.more_horiz_rounded),
                ),
                BrioText(
                  tr('Details', 'Detalles'),
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CompleteProfileHint extends StatelessWidget {
  const _CompleteProfileHint({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(14),
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          const Icon(Icons.trending_up_rounded, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: BrioText(
              tr(
                'Add your missing details. A complete profile gets more visibility and more accurate sparring and match suggestions.',
                'Agrega tus datos faltantes. Un perfil completo tiene más visibilidad y sugerencias de sparring y combates más precisas.',
              ),
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.35,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.primary),
        ],
      ),
    ),
  );
}

class _TabsDelegate extends SliverPersistentHeaderDelegate {
  _TabsDelegate(this.tabBar);
  final TabBar tabBar;

  @override
  double get minExtent => tabBar.preferredSize.height + 1;
  @override
  double get maxExtent => tabBar.preferredSize.height + 1;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      Container(
        color: AppColors.white,
        child: Column(
          children: [
            tabBar,
            const Divider(height: 1, color: AppColors.divider),
          ],
        ),
      );

  @override
  bool shouldRebuild(covariant _TabsDelegate old) => old.tabBar != tabBar;
}

class _ProfileGallery extends StatelessWidget {
  const _ProfileGallery({required this.media});
  final List<SocialAttachment> media;

  @override
  Widget build(BuildContext context) {
    if (media.isEmpty) {
      return ListView(
        children: [
          BrioEmptyState(
            title: tr('No photos or videos yet', 'Aún no hay fotos ni videos'),
          ),
        ],
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.all(2),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 200,
        mainAxisSpacing: 2,
        crossAxisSpacing: 2,
      ),
      itemCount: media.length,
      itemBuilder: (context, i) {
        final m = media[i];
        return GestureDetector(
          onTap: () => Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => _MediaViewer(attachment: m),
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (m.isVideo)
                const ColoredBox(
                  color: AppColors.blueDark,
                  child: BrioLineArt(motif: BrioArtMotif.gloves, opacity: .2),
                )
              else
                Image.network(
                  m.mediaUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      const ColoredBox(color: AppColors.surfaceMuted),
                ),
              if (m.isVideo)
                const Center(
                  child: Icon(
                    Icons.play_circle_fill_rounded,
                    color: Colors.white,
                    size: 34,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _MediaViewer extends StatelessWidget {
  const _MediaViewer({required this.attachment});
  final SocialAttachment attachment;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
    ),
    body: Center(
      child: attachment.isVideo
          ? _FeedVideo(url: attachment.mediaUrl!)
          : InteractiveViewer(child: Image.network(attachment.mediaUrl!)),
    ),
  );
}

/// A single post on its own screen (from notifications and Activity).
class BrioPostScreen extends StatefulWidget {
  const BrioPostScreen({required this.postId, super.key});
  final String postId;

  @override
  State<BrioPostScreen> createState() => _BrioPostScreenState();
}

class _BrioPostScreenState extends State<BrioPostScreen> {
  final SocialService _service = SocialService();
  SocialPost? _post;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final post = await _service.getPost(widget.postId);
      if (mounted) setState(() => _post = post);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final post = _post;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: BrioText(tr('Post', 'Publicación'))),
      body: post != null
          ? ListView(
              children: [
                _PostCard(
                  post: post,
                  service: _service,
                  viewerUserId: Viewer.userId,
                  viewerDisplayName: Viewer.displayName,
                  following: false,
                  onFollowingChanged: (_) {},
                  onDeleted: () => Navigator.of(context).maybePop(),
                  onCommentAdded: () async {},
                  onReposted: () async {},
                  onOpenProfile: () =>
                      openBrioProfile(context, post.author.userId),
                ),
              ],
            )
          : _failed
          ? Center(
              child: BrioEmptyState(
                icon: Icons.hide_source_rounded,
                title: tr('Post unavailable', 'Publicación no disponible'),
                message: tr(
                  'It may have been deleted or is no longer visible.',
                  'Puede haber sido eliminada o ya no es visible.',
                ),
              ),
            )
          : const Center(child: CircularProgressIndicator(strokeWidth: 2)),
    );
  }
}

/* ------------------------------------------------------------------ */
/* Navigation helpers used everywhere                                  */
/* ------------------------------------------------------------------ */

bool _openingProfile = false;

/// Opens the unified profile for [userId]. Rapid double taps open one screen.
Future<void> openBrioProfile(BuildContext context, String userId) async {
  final id = userId.trim();
  if (id.isEmpty || _openingProfile) return;
  // Short guard: stops a double tap from stacking two identical screens,
  // but still lets the person open other profiles from inside this one.
  _openingProfile = true;
  Future<void>.delayed(const Duration(milliseconds: 700), () {
    _openingProfile = false;
  });
  await Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) =>
          SocialProfileScreen(userId: id, viewerUserId: Viewer.userId),
    ),
  );
}

Future<void> openBrioPost(BuildContext context, String postId) async {
  if (postId.trim().isEmpty) return;
  await Navigator.of(context).push<void>(
    MaterialPageRoute<void>(builder: (_) => BrioPostScreen(postId: postId)),
  );
}

/// Trophies (UAT V3-002): only awards an event organizer issued to this
/// boxer, each linked to its event. Boxers can view them but never add,
/// edit or remove them. Gallery keeps their own photos and videos.
class _TrophiesTab extends StatefulWidget {
  const _TrophiesTab({required this.userId, required this.service});

  final String userId;
  final SocialService service;

  @override
  State<_TrophiesTab> createState() => _TrophiesTabState();
}

class _TrophiesTabState extends State<_TrophiesTab>
    with AutomaticKeepAliveClientMixin {
  List<SocialTrophy>? _trophies;
  String? _error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await widget.service.getTrophies(widget.userId);
      if (mounted) setState(() {
        _trophies = list;
        _error = null;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _error = error is ApiException ? error.message : '$error');
      }
    }
  }

  String _typeLabel(String type) {
    switch (type) {
      case 'BELT':
        return tr('Belt', 'Cinturón');
      case 'TITLE':
        return tr('Title', 'Título');
      case 'MEDAL':
        return tr('Medal', 'Medalla');
      case 'TROPHY':
        return tr('Trophy', 'Trofeo');
      case 'WIN':
        return tr('Win', 'Victoria');
      case 'CERTIFICATE':
        return tr('Certificate', 'Certificado');
      case 'PARTICIPATION':
        return tr('Participation', 'Participación');
      default:
        return tr('Award', 'Reconocimiento');
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final trophies = _trophies;
    if (trophies == null && _error == null) {
      return const Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.primary),
        ),
      );
    }
    if (trophies == null || trophies.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(32, 48, 32, 32),
          children: [
            Center(
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppColors.brandGoldSoft,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.brandGoldLight),
                ),
                child: const Icon(
                  Icons.emoji_events_outlined,
                  color: AppColors.brandGoldDeep,
                  size: 30,
                ),
              ),
            ),
            const SizedBox(height: 16),
            BrioText(
              _error != null && trophies == null
                  ? tr('Trophies could not be loaded.', 'No se pudieron cargar los trofeos.')
                  // UAT V3-002: the defined empty-state message.
                  : tr(
                      'No trophies have been assigned yet. Trophies will appear here when awarded by an event organizer.',
                      'Aún no se han asignado trofeos. Los trofeos aparecerán aquí cuando un organizador de eventos los otorgue.',
                    ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                height: 1.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        itemCount: trophies.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final t = trophies[index];
          final date = t.dateWon == null
              ? null
              : '${t.dateWon!.day.toString().padLeft(2, '0')}/${t.dateWon!.month.toString().padLeft(2, '0')}/${t.dateWon!.year}';
          final details = [t.division, date].whereType<String>().join(' · ');
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.divider),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 64,
                    height: 64,
                    child: t.imageUrl != null
                        ? Image.network(
                            t.imageUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const _TrophyIcon(),
                          )
                        : const _TrophyIcon(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      BrioText(
                        _typeLabel(t.type).toUpperCase(),
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: .8,
                          color: AppColors.brandGoldDeep,
                        ),
                      ),
                      const SizedBox(height: 3),
                      BrioText(
                        t.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (t.eventName != null) ...[
                        const SizedBox(height: 4),
                        BrioText(
                          t.eventName!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                      if (details.isNotEmpty || t.issuingOrganization != null) ...[
                        const SizedBox(height: 3),
                        BrioText(
                          [t.issuingOrganization, details]
                              .whereType<String>()
                              .where((part) => part.isNotEmpty)
                              .join(' · '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Icon(Icons.verified_rounded, color: AppColors.primary, size: 18),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TrophyIcon extends StatelessWidget {
  const _TrophyIcon();

  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: AppColors.brandGoldSoft,
    child: Icon(Icons.emoji_events_rounded, color: AppColors.brandGoldDeep, size: 30),
  );
}

/// Outlined profile button whose label stays on one line and is never cut
/// mid-word ("Configuraci-ón"), even in Spanish on narrow phones.
class _ProfileAction extends StatelessWidget {
  const _ProfileAction({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onPressed,
    style: OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(46),
      padding: const EdgeInsets.symmetric(horizontal: 10),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 18),
        const SizedBox(width: 6),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: BrioText(
              label,
              maxLines: 1,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Profile header background: the owner's image (filled, never stretched,
/// with a soft shade so the white icons stay readable) or the BRIO default.
class _CoverPanel extends StatelessWidget {
  const _CoverPanel({
    required this.coverUrl,
    required this.child,
    this.busy = false,
  });

  final String? coverUrl;
  final Widget child;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final panel = coverUrl == null
        ? BrioArtPanel(
            motif: BrioArtMotif.ring,
            padding: EdgeInsets.zero,
            child: child,
          )
        : DecoratedBox(
            decoration: const BoxDecoration(gradient: brioHeroGradient),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.network(
                  coverUrl!,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) =>
                      const BrioLineArt(motif: BrioArtMotif.ring),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x80000000),
                        Color(0x00000000),
                        Color(0x33000000),
                      ],
                      stops: [0, .55, 1],
                    ),
                  ),
                ),
                child,
              ],
            ),
          );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          panel,
          if (busy)
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: LinearProgressIndicator(
                minHeight: 3,
                color: AppColors.brandGold,
              ),
            ),
        ],
      ),
    );
  }
}

/// Profile photo; on the owner's profile it shows a camera button and opens
/// the picture picker when tapped (PR-UAT-V4-005).
class _EditableAvatar extends StatelessWidget {
  const _EditableAvatar({
    required this.name,
    required this.url,
    required this.busy,
    required this.onEdit,
  });

  final String name;
  final String? url;
  final bool busy;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final avatar = BrioAvatar(name: name, url: url, radius: 40, ring: true);
    if (onEdit == null) return avatar;
    return Semantics(
      button: true,
      label: tr('Change profile picture', 'Cambiar foto de perfil'),
      child: GestureDetector(
        onTap: busy ? null : onEdit,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            avatar,
            if (busy)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.black.withValues(alpha: 0.35),
                  ),
                  alignment: Alignment.center,
                  child: const SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: const Icon(
                  Icons.photo_camera_rounded,
                  size: 14,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


/// GT-UAT-008: "Trainer · Gym" line on the main boxer profile.
class _TeamLine extends StatelessWidget {
  const _TeamLine({required this.team});

  final TeamAffiliation team;

  @override
  Widget build(BuildContext context) {
    Widget link(IconData icon, String label, String value) => InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => openBrioProfile(context, team.trainerUserId),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: AppColors.textSecondary),
            const SizedBox(width: 5),
            BrioText(
              '$label: ',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
            Flexible(
              child: BrioText(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return Wrap(
      spacing: 14,
      runSpacing: 2,
      children: [
        if (team.trainerName.isNotEmpty)
          link(
            Icons.sports_rounded,
            tr('Trainer', 'Entrenador'),
            team.trainerName,
          ),
        if ((team.gymName ?? '').isNotEmpty)
          link(
            Icons.fitness_center_rounded,
            tr('Gym', 'Gimnasio'),
            team.gymName!,
          ),
      ],
    );
  }
}
