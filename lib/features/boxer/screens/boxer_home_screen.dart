import 'package:flutter/material.dart';

import '../../../core/ui/brio_nav_bar.dart';

import '../../../core/services/viewer.dart';
import '../../achievements/screens/boxer/trophy_gallery_screen.dart';
import '../../dashboard/dashboard_screen.dart';
import '../../matchmaking/screens/match_requests_screen.dart';
import '../../messaging/screens/messages_screen.dart';
import 'settings/boxer_settings_screen.dart';

import '../../../core/localization/app_locale.dart';

import '../../../core/services/session_service.dart';

import '../../../core/theme/app_colors.dart';

import '../../auth/screens/welcome_screen.dart';

import '../../events/screens/boxer/boxer_event_registrations_screen.dart';

import '../../events/screens/boxer/boxer_events_screen.dart';
import '../../events/models/brio_event.dart';
import '../../events/services/event_service.dart';

import '../../matchmaking/screens/explore_boxers_screen.dart';

import '../../trainer_relationships/screens/trainer_relationships_screen.dart';
import '../../payments/screens/my_payments_screen.dart';
import '../../social/screens/social_feed_screen.dart';
import '../../home/brio_home_tabs.dart';

import '../models/boxer_profile.dart';

import '../services/boxer_service.dart';
import '../../../core/widgets/app_snackbar.dart';

class BoxerHomeScreen extends StatefulWidget {
  const BoxerHomeScreen({required this.initialProfile, super.key});

  final BoxerProfile initialProfile;

  @override
  State<BoxerHomeScreen> createState() {
    return _BoxerHomeScreenState();
  }
}

class _BoxerHomeScreenState extends State<BoxerHomeScreen> {
  late BoxerProfile _profile;

  late final BoxerService _boxerService;
  late final EventService _eventService;

  List<BrioEvent> _featuredEvents = const <BrioEvent>[];
  bool _isRefreshingEvents = false;
  DateTime? _eventsLoadedAt;

  static const Duration _eventCacheLifetime = Duration(minutes: 5);

  int _selectedIndex = 0;

  /// Bumped when Home is tapped while already on Home (scroll feed to top).
  final ValueNotifier<int> _feedTop = ValueNotifier<int>(0);

  int _requestsInitialTab = 0;

  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();

    _profile = widget.initialProfile;
    _setViewer();

    _boxerService = BoxerService();
    _eventService = EventService();
    _loadFeaturedEvents();
  }

  void _setViewer() => Viewer.set(
    userId: _profile.userId,
    role: 'BOXER',
    displayName: _profile.displayName,
    avatarUrl: _profile.profileImageUrl,
  );

  @override
  void dispose() {
    _feedTop.dispose();
    _boxerService.dispose();
    _eventService.dispose();

    super.dispose();
  }

  Future<void> _refreshProfile() async {
    if (_isRefreshing) {
      return;
    }

    setState(() {
      _isRefreshing = true;
    });

    try {
      final updatedProfile = await _boxerService.getMyProfile();

      if (!mounted) {
        return;
      }

      setState(() {
        _profile = updatedProfile;
      });

      await _loadFeaturedEvents(force: true);
    } catch (_) {
      if (!mounted) {
        return;
      }

      _showMessage('Your boxer profile could not be refreshed.');
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshing = false;
        });
      }
    }
  }

  Future<void> _loadFeaturedEvents({bool force = false}) async {
    final loadedAt = _eventsLoadedAt;
    if (!force &&
        loadedAt != null &&
        DateTime.now().difference(loadedAt) < _eventCacheLifetime) {
      return;
    }

    if (_isRefreshingEvents) return;

    setState(() {
      _isRefreshingEvents = true;
    });

    try {
      final results = await _eventService.exploreEvents(feed: true);
      if (!mounted) return;

      final byId = <String, BrioEvent>{};
      for (final event in results) {
        if (!event.isDraft) byId[event.eventId] = event;
      }
      final feed = byId.values.toList()
        ..sort((first, second) {
          final rankComparison = _eventFeedRank(
            first,
          ).compareTo(_eventFeedRank(second));
          if (rankComparison != 0) return rankComparison;

          final firstDate = _eventDateTime(first);
          final secondDate = _eventDateTime(second);
          final historical = first.isCompleted || first.isCancelled;
          if (historical) {
            return secondDate.compareTo(firstDate);
          }
          return firstDate.compareTo(secondDate);
        });

      setState(() {
        _featuredEvents = feed;
        _eventsLoadedAt = DateTime.now();
        _isRefreshingEvents = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _isRefreshingEvents = false;
        });
      }
    }
  }

  int _eventFeedRank(BrioEvent event) {
    if (event.isInProgress) return 0;
    if (event.canRegister) return 1;
    if (event.isPublished ||
        event.status.toUpperCase() == 'REGISTRATION_CLOSED') {
      return 2;
    }
    if (event.isCompleted) return 3;
    if (event.isCancelled) return 4;
    return 5;
  }

  DateTime _eventDateTime(BrioEvent event) {
    final date = event.schedule.eventDate.trim();
    final time = event.schedule.startTime.trim();
    return DateTime.tryParse('${date}T${time.isEmpty ? '00:00' : time}:00') ??
        DateTime(2100);
  }

  Future<void> _openDashboard() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (dashboardContext) {
          void go(VoidCallback action) {
            Navigator.pop(dashboardContext);
            action();
          }

          return DashboardScreen(
            onOpenProfile: _openProfile,
            onOpenMessages: _openMessages,
            onOpenSparring: _openMatchRequests,
            onOpenEvents: _openEvents,
            links: [
              DashboardLink(
                icon: Icons.person_outline_rounded,
                label: tr('My profile', 'Mi perfil'),
                onTap: () => go(_openProfile),
              ),
              DashboardLink(
                icon: Icons.mail_outline_rounded,
                label: tr('Messages', 'Mensajes'),
                onTap: () => go(_openMessages),
              ),
              DashboardLink(
                icon: Icons.sports_mma_rounded,
                label: tr('Sparring requests', 'Solicitudes de sparring'),
                onTap: () => go(_openMatchRequests),
              ),
              DashboardLink(
                icon: Icons.search_rounded,
                label: tr('Find opponents', 'Buscar rivales'),
                onTap: () => go(() => _openExplore(tab: 0)),
              ),
              DashboardLink(
                icon: Icons.groups_2_outlined,
                label: tr('My trainer', 'Mi entrenador'),
                onTap: () => go(_openTrainerRelationships),
              ),
              DashboardLink(
                icon: Icons.calendar_month_outlined,
                label: tr('Events', 'Eventos'),
                onTap: () => go(_openEvents),
              ),
              DashboardLink(
                icon: Icons.workspace_premium_outlined,
                label: tr('Trophies', 'Trofeos'),
                onTap: () => Navigator.of(dashboardContext).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => const TrophyGalleryScreen(),
                  ),
                ),
              ),
              DashboardLink(
                icon: Icons.receipt_long_outlined,
                label: tr('Payments', 'Pagos'),
                onTap: _openPayments,
              ),
            ],
          );
        },
      ),
    );
  }

  void _openMessages() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => MessagesScreen(currentUserId: _profile.userId),
      ),
    );
  }

  Future<void> _openSettings() async {
    final updated = await Navigator.of(context).push<BoxerProfile>(
      MaterialPageRoute<BoxerProfile>(
        builder: (_) => BoxerSettingsScreen(profile: _profile),
      ),
    );
    if (updated != null && mounted) {
      setState(() => _profile = updated);
      _setViewer();
    }
  }

  void _openExplore({int tab = 0}) {
    ExploreBoxersScreen.requestedInitialTab = tab;

    setState(() {
      _selectedIndex = 1;
    });
  }

  void _openMatchRequests() {
    setState(() {
      _requestsInitialTab = 0;

      _selectedIndex = 2;
    });
  }

  void _openTrainerRelationships() {
    setState(() {
      _requestsInitialTab = 1;

      _selectedIndex = 2;
    });
  }

  void _openProfile() {
    setState(() {
      _selectedIndex = 4;
    });
  }

  void _openEvents() {
    setState(() {
      _selectedIndex = 3;
    });
  }

  void _openPayments() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const MyPaymentsScreen()),
    );
  }

  Future<void> _signOut() async {
    await SessionService.clearSession();

    if (!mounted) {
      return;
    }

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) {
          return const WelcomeScreen();
        },
      ),

      (route) => false,
    );
  }

  void _showMessage(String message) {
    AppSnackbar.auto(context, message: message);
  }

  Widget _preservedPages() {
    // IndexedStack keeps every tab mounted. Its scroll position, loaded API
    // data, form state and nested navigation state survive tab changes.
    return IndexedStack(
      index: _selectedIndex,
      children: <Widget>[
        // BRIO-ECOM RF-005: Community / Events / BRIO Shop.
        BrioHomeTabs(
          community: (tabs) => SocialFeedScreen(
            profile: _profile,
            events: _featuredEvents,
            onRefreshProfile: _refreshProfile,
            onOpenDashboard: _openDashboard,
            onOpenMyProfile: _openProfile,
            scrollToTop: _feedTop,
            homeTabs: tabs,
          ),
        ),
        const ExploreBoxersScreen(),
        _RequestsHub(
          key: ValueKey<int>(_requestsInitialTab),
          initialTab: _requestsInitialTab,
        ),
        const BoxerEventsScreen(),
        // One unified profile for the signed-in boxer (UAT-004).
        SocialProfileScreen(
          userId: _profile.userId,
          viewerUserId: _profile.userId,
          embedded: true,
          onOpenSettings: _openSettings,
          onSignOut: _signOut,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Android back / back swipe on another tab returns to Home instead of
    // closing the app; only Home lets the system close it (UAT-006).
    return PopScope(
      canPop: _selectedIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _selectedIndex = 0);
      },
      child: Scaffold(
        backgroundColor: AppColors.background,

        // The profile header paints behind the status bar itself (no white
        // strip above the blue, UAT V3-005).
        body: SafeArea(top: _selectedIndex != 4, child: _preservedPages()),

        // GT-UAT-001: one-line labels, aligned icons, on every width.
        bottomNavigationBar: BrioNavBar(
          selectedIndex: _selectedIndex,
          onSelected: (index) {
            if (index == 0 && _selectedIndex == 0) {
              _feedTop.value++;
              return;
            }
            setState(() {
              _selectedIndex = index;
            });
          },
          items: [
            BrioNavItem(
              icon: Icons.home_outlined,
              selectedIcon: Icons.home_rounded,
              label: tr('Home', 'Inicio'),
            ),
            BrioNavItem(
              icon: Icons.search_rounded,
              selectedIcon: Icons.search_rounded,
              label: tr('Explore', 'Explorar'),
            ),
            BrioNavItem(
              icon: Icons.forum_outlined,
              selectedIcon: Icons.forum_rounded,
              label: tr('Requests', 'Solicitudes'),
            ),
            BrioNavItem(
              icon: Icons.calendar_month_outlined,
              selectedIcon: Icons.calendar_month_rounded,
              label: tr('Events', 'Eventos'),
            ),
            BrioNavItem(
              icon: Icons.person_outline_rounded,
              selectedIcon: Icons.person_rounded,
              label: tr('Profile', 'Perfil'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RequestsHub extends StatelessWidget {
  const _RequestsHub({required this.initialTab, super.key});

  final int initialTab;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,

      initialIndex: initialTab,

      child: Column(
        children: [
          Container(
            color: AppColors.white,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const BrioText(
                  'Requests',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.4,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  labelPadding: const EdgeInsets.only(right: 24),
                  labelColor: AppColors.textPrimary,
                  unselectedLabelColor: AppColors.textSecondary,
                  indicatorColor: AppColors.brandGold,
                  indicatorWeight: 3,
                  indicatorSize: TabBarIndicatorSize.label,
                  dividerColor: Colors.transparent,
                  // UAT V2-007: these tabs stayed in English in Spanish mode.
                  tabs: [
                    Tab(text: tr('Matches', 'Combates')),
                    Tab(text: tr('Trainer', 'Entrenador')),
                    Tab(text: tr('Events', 'Eventos')),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          const Expanded(
            child: TabBarView(
              children: [
                MatchRequestsScreen(),

                TrainerRelationshipsScreen(viewerRole: 'boxer'),

                BoxerEventRegistrationsScreen(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
