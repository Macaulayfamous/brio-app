import 'package:flutter/material.dart';

import '../../../core/services/session_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/screens/welcome_screen.dart';
import '../../matchmaking/screens/explore_boxers_screen.dart';
import '../../matchmaking/screens/match_requests_screen.dart';
import '../../trainer_relationships/screens/trainer_relationships_screen.dart';
import '../models/boxer_profile.dart';
import '../services/boxer_service.dart';

class BoxerHomeScreen extends StatefulWidget {
  const BoxerHomeScreen({
    required this.initialProfile,
    super.key,
  });

  final BoxerProfile initialProfile;

  @override
  State<BoxerHomeScreen> createState() {
    return _BoxerHomeScreenState();
  }
}

class _BoxerHomeScreenState extends State<BoxerHomeScreen> {
  late BoxerProfile _profile;
  late final BoxerService _boxerService;

  int _selectedIndex = 0;
  int _requestsInitialTab = 0;

  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();

    _profile = widget.initialProfile;
    _boxerService = BoxerService();
  }

  @override
  void dispose() {
    _boxerService.dispose();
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
      final updatedProfile =
          await _boxerService.getMyProfile();

      if (!mounted) {
        return;
      }

      setState(() {
        _profile = updatedProfile;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }

      _showMessage(
        'Your boxer profile could not be refreshed.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshing = false;
        });
      }
    }
  }

  void _openExplore({
    int tab = 0,
  }) {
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
      _selectedIndex = 3;
    });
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
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
        ),
      );
  }

  Widget _currentPage() {
    switch (_selectedIndex) {
      case 1:
        return const ExploreBoxersScreen();

      case 2:
        return _RequestsHub(
          key: ValueKey<int>(
            _requestsInitialTab,
          ),
          initialTab: _requestsInitialTab,
        );

      case 3:
        return _ProfilePage(
          profile: _profile,
          onSignOut: _signOut,
        );

      default:
        return _HomePage(
          profile: _profile,
          isRefreshing: _isRefreshing,
          onRefresh: _refreshProfile,
          onExploreOpponents: () {
            _openExplore(tab: 0);
          },
          onFindTrainers: () {
            _openExplore(tab: 1);
          },
          onMatchRequests: _openMatchRequests,
          onTrainerRelationship:
              _openTrainerRelationships,
          onProfile: _openProfile,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: _currentPage(),
      ),
      bottomNavigationBar: NavigationBar(
        height: 70,
        selectedIndex: _selectedIndex,
        backgroundColor: AppColors.background,
        indicatorColor: AppColors.goldSoft,
        labelBehavior:
            NavigationDestinationLabelBehavior
                .alwaysShow,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(
              Icons.home_outlined,
            ),
            selectedIcon: Icon(
              Icons.home_rounded,
              color: AppColors.goldDark,
            ),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(
              Icons.search_rounded,
            ),
            selectedIcon: Icon(
              Icons.manage_search_rounded,
              color: AppColors.goldDark,
            ),
            label: 'Explore',
          ),
          NavigationDestination(
            icon: Icon(
              Icons.forum_outlined,
            ),
            selectedIcon: Icon(
              Icons.forum_rounded,
              color: AppColors.goldDark,
            ),
            label: 'Requests',
          ),
          NavigationDestination(
            icon: Icon(
              Icons.person_outline_rounded,
            ),
            selectedIcon: Icon(
              Icons.person_rounded,
              color: AppColors.goldDark,
            ),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class _HomePage extends StatelessWidget {
  const _HomePage({
    required this.profile,
    required this.isRefreshing,
    required this.onRefresh,
    required this.onExploreOpponents,
    required this.onFindTrainers,
    required this.onMatchRequests,
    required this.onTrainerRelationship,
    required this.onProfile,
  });

  final BoxerProfile profile;
  final bool isRefreshing;

  final Future<void> Function() onRefresh;
  final VoidCallback onExploreOpponents;
  final VoidCallback onFindTrainers;
  final VoidCallback onMatchRequests;
  final VoidCallback onTrainerRelationship;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);

    final screenWidth = mediaQuery.size.width;
    final screenHeight = mediaQuery.size.height;

    final compactScreen = screenHeight < 720;

    final horizontalPadding =
        screenWidth < 370 ? 15.0 : 20.0;

    final sectionSpacing =
        compactScreen ? 20.0 : 25.0;

    final actionGap =
        screenWidth < 370 ? 7.0 : 10.0;

    return RefreshIndicator(
      onRefresh: onRefresh,
      color: AppColors.gold,
      child: ListView(
        physics:
            const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          horizontalPadding,
          compactScreen ? 16 : 20,
          horizontalPadding,
          30,
        ),
        children: [
          _HomeHeader(
            profile: profile,
            isRefreshing: isRefreshing,
            onRefresh: onRefresh,
          ),

          SizedBox(height: sectionSpacing),

          _CompactProfileCard(
            profile: profile,
            onTap: onProfile,
          ),

          SizedBox(height: sectionSpacing),

          const _SectionTitle(
            title: 'Quick actions',
          ),

          const SizedBox(height: 12),

          Row(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _QuickAction(
                  icon:
                      Icons.groups_2_outlined,
                  title: 'Explore',
                  subtitle: 'Opponents',
                  emphasized: true,
                  onTap: onExploreOpponents,
                ),
              ),

              SizedBox(width: actionGap),

              Expanded(
                child: _QuickAction(
                  icon: Icons
                      .fitness_center_rounded,
                  title: 'Find',
                  subtitle: 'Trainers',
                  onTap: onFindTrainers,
                ),
              ),

              SizedBox(width: actionGap),

              Expanded(
                child: _QuickAction(
                  icon:
                      Icons.forum_outlined,
                  title: 'My',
                  subtitle: 'Requests',
                  onTap: onMatchRequests,
                ),
              ),

              SizedBox(width: actionGap),

              Expanded(
                child: _QuickAction(
                  icon: Icons
                      .calendar_month_outlined,
                  title: 'Events',
                  subtitle: 'Soon',
                  enabled: false,
                  onTap: () {},
                ),
              ),
            ],
          ),

          SizedBox(height: sectionSpacing),

          _SectionHeader(
            title: 'Your activity',
            action: 'View all',
            onAction: onMatchRequests,
          ),

          const SizedBox(height: 12),

          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 345) {
                return Column(
                  children: [
                    _ActivityCard(
                      icon: Icons
                          .sports_mma_outlined,
                      title: 'Match requests',
                      status: 'View requests',
                      buttonText:
                          'View requests',
                      onTap:
                          onMatchRequests,
                    ),

                    const SizedBox(height: 12),

                    _ActivityCard(
                      icon: Icons
                          .fitness_center_rounded,
                      title: 'Trainer status',
                      status: 'View status',
                      buttonText:
                          'Find trainers',
                      goldAccent: true,
                      onTap:
                          onFindTrainers,
                    ),
                  ],
                );
              }

              return Row(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _ActivityCard(
                      icon: Icons
                          .sports_mma_outlined,
                      title: 'Match requests',
                      status: 'View requests',
                      buttonText:
                          'View requests',
                      onTap:
                          onMatchRequests,
                    ),
                  ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: _ActivityCard(
                      icon: Icons
                          .fitness_center_rounded,
                      title: 'Trainer status',
                      status: 'View status',
                      buttonText:
                          'Find trainers',
                      goldAccent: true,
                      onTap:
                          onFindTrainers,
                    ),
                  ),
                ],
              );
            },
          ),

          SizedBox(height: sectionSpacing),

          _EventsPlaceholder(),
        ],
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.profile,
    required this.isRefreshing,
    required this.onRefresh,
  });

  final BoxerProfile profile;
  final bool isRefreshing;

  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final width =
        MediaQuery.sizeOf(context).width;

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              const Text(
                'Welcome back,',
                style: TextStyle(
                  color:
                      AppColors.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),

              const SizedBox(height: 4),

              Text(
                profile.displayName,
                maxLines: 1,
                overflow:
                    TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(
                      color:
                          AppColors.textPrimary,
                      fontSize:
                          width < 370
                              ? 21
                              : 24,
                      fontWeight:
                          FontWeight.w700,
                      letterSpacing: -0.6,
                    ),
              ),
            ],
          ),
        ),

        IconButton(
          tooltip: 'Refresh',
          onPressed:
              isRefreshing ? null : onRefresh,
          icon: isRefreshing
              ? const SizedBox(
                  width: 19,
                  height: 19,
                  child:
                      CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.gold,
                  ),
                )
              : const Icon(
                  Icons.refresh_rounded,
                  size: 24,
                ),
        ),

        IconButton(
          tooltip: 'Notifications',
          onPressed: () {},
          icon: Stack(
            clipBehavior: Clip.none,
            children: [
              const Icon(
                Icons
                    .notifications_none_rounded,
                size: 26,
              ),
              Positioned(
                right: 1,
                top: 1,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration:
                      const BoxDecoration(
                    color: AppColors.gold,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CompactProfileCard extends StatelessWidget {
  const _CompactProfileCard({
    required this.profile,
    required this.onTap,
  });

  final BoxerProfile profile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final width =
        MediaQuery.sizeOf(context).width;

    final details = <String>[
      if (_hasValue(
        profile.experienceLevel,
      ))
        profile.experienceLevel,
      if (_hasValue(profile.stance))
        profile.stance,
      if (_hasValue(profile.weightClass))
        profile.weightClass,
    ].join('  •  ');

    return Material(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius:
                BorderRadius.circular(18),
            border: Border.all(
              color: AppColors.border,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary
                    .withValues(
                  alpha: 0.035,
                ),
                blurRadius: 18,
                offset:
                    const Offset(0, 7),
              ),
            ],
          ),
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.all(
                  width < 370 ? 13 : 16,
                ),
                child: Row(
                  children: [
                    _ProfileAvatar(
                      profile: profile,
                      size:
                          width < 370
                              ? 56
                              : 64,
                    ),

                    const SizedBox(width: 14),

                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment
                                .start,
                        children: [
                          Text(
                            profile.displayName,
                            maxLines: 1,
                            overflow:
                                TextOverflow
                                    .ellipsis,
                            style: Theme.of(
                              context,
                            )
                                .textTheme
                                .titleLarge
                                ?.copyWith(
                                  fontSize:
                                      width < 370
                                          ? 16
                                          : 18,
                                  fontWeight:
                                      FontWeight
                                          .w700,
                                ),
                          ),

                          if (details
                              .isNotEmpty) ...[
                            const SizedBox(
                              height: 5,
                            ),
                            Text(
                              details,
                              maxLines: 1,
                              overflow:
                                  TextOverflow
                                      .ellipsis,
                              style:
                                  const TextStyle(
                                color: AppColors
                                    .textSecondary,
                                fontSize: 11.5,
                              ),
                            ),
                          ],

                          if (_hasValue(
                            profile.location,
                          )) ...[
                            const SizedBox(
                              height: 8,
                            ),
                            Row(
                              children: [
                                const Icon(
                                  Icons
                                      .location_on_outlined,
                                  size: 15,
                                  color: AppColors
                                      .textSecondary,
                                ),
                                const SizedBox(
                                  width: 4,
                                ),
                                Expanded(
                                  child: Text(
                                    profile
                                        .location,
                                    maxLines: 1,
                                    overflow:
                                        TextOverflow
                                            .ellipsis,
                                    style:
                                        const TextStyle(
                                      color: AppColors
                                          .textSecondary,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(width: 8),

                    Column(
                      mainAxisSize:
                          MainAxisSize.min,
                      children: [
                        _AvailabilityBadge(
                          isAvailable:
                              profile
                                  .isAvailable,
                        ),
                        const SizedBox(
                          height: 15,
                        ),
                        const Icon(
                          Icons
                              .arrow_forward_ios_rounded,
                          size: 14,
                          color: AppColors
                              .textSecondary,
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const Divider(height: 1),

              Padding(
                padding:
                    const EdgeInsets.symmetric(
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _RecordValue(
                        value:
                            '${profile.wins}',
                        label: 'Wins',
                      ),
                    ),
                    const _RecordDivider(),
                    Expanded(
                      child: _RecordValue(
                        value:
                            '${profile.losses}',
                        label: 'Losses',
                      ),
                    ),
                    const _RecordDivider(),
                    Expanded(
                      child: _RecordValue(
                        value:
                            '${profile.draws}',
                        label: 'Draws',
                      ),
                    ),
                    const _RecordDivider(),
                    Expanded(
                      child: _RecordValue(
                        value:
                            '${profile.knockouts}',
                        label: 'KOs',
                        highlighted: true,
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
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.emphasized = false,
    this.enabled = true,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  final bool emphasized;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final width =
        MediaQuery.sizeOf(context).width;

    final compact = width < 390;

    final foreground = emphasized
        ? AppColors.white
        : enabled
            ? AppColors.textPrimary
            : AppColors.textMuted;

    return Material(
      color: emphasized
          ? AppColors.primary
          : enabled
              ? AppColors.background
              : AppColors.surface,
      borderRadius:
          BorderRadius.circular(16),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius:
            BorderRadius.circular(16),
        child: Container(
          height: compact ? 104 : 116,
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 4 : 7,
            vertical: 11,
          ),
          decoration: BoxDecoration(
            borderRadius:
                BorderRadius.circular(16),
            border: Border.all(
              color: emphasized
                  ? AppColors.primary
                  : AppColors.border,
            ),
          ),
          child: Column(
            mainAxisAlignment:
                MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: enabled
                    ? AppColors.gold
                    : AppColors.textMuted,
                size: compact ? 23 : 27,
              ),

              SizedBox(
                height: compact ? 8 : 11,
              ),

              Text(
                title,
                maxLines: 1,
                overflow:
                    TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: foreground,
                  fontSize:
                      compact ? 10.5 : 12,
                  fontWeight: FontWeight.w700,
                ),
              ),

              const SizedBox(height: 3),

              Text(
                subtitle,
                maxLines: 1,
                overflow:
                    TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: emphasized
                      ? const Color(
                          0xFFD9DAE1,
                        )
                      : enabled
                          ? AppColors
                              .textSecondary
                          : AppColors
                              .textMuted,
                  fontSize:
                      compact ? 8.2 : 9.8,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({
    required this.icon,
    required this.title,
    required this.status,
    required this.buttonText,
    required this.onTap,
    this.goldAccent = false,
  });

  final IconData icon;
  final String title;
  final String status;
  final String buttonText;
  final VoidCallback onTap;

  final bool goldAccent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: goldAccent
            ? AppColors.surfaceWarm
            : AppColors.background,
        borderRadius:
            BorderRadius.circular(17),
        border: Border.all(
          color: goldAccent
              ? AppColors.goldBorder
              : AppColors.border,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 35,
                height: 35,
                decoration: BoxDecoration(
                  color:
                      AppColors.goldSoft,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color:
                        AppColors.goldBorder,
                  ),
                ),
                child: Icon(
                  icon,
                  size: 17,
                  color:
                      AppColors.goldDark,
                ),
              ),

              const Spacer(),

              const Icon(
                Icons
                    .arrow_forward_ios_rounded,
                size: 13,
                color:
                    AppColors.textMuted,
              ),
            ],
          ),

          const SizedBox(height: 16),

          Text(
            title,
            maxLines: 1,
            overflow:
                TextOverflow.ellipsis,
            style: const TextStyle(
              color:
                  AppColors.textPrimary,
              fontSize: 13.5,
              fontWeight:
                  FontWeight.w700,
            ),
          ),

          const SizedBox(height: 7),

          Text(
            status,
            style: const TextStyle(
              color: AppColors.goldDark,
              fontSize: 11,
              fontWeight:
                  FontWeight.w700,
            ),
          ),

          const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,
            height: 39,
            child: ElevatedButton(
              onPressed: onTap,
              style:
                  ElevatedButton.styleFrom(
                backgroundColor:
                    AppColors.primary,
                foregroundColor:
                    AppColors.white,
                elevation: 0,
                padding:
                    const EdgeInsets
                        .symmetric(
                  horizontal: 8,
                ),
              ),
              child: Text(
                buttonText,
                maxLines: 1,
                overflow:
                    TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight:
                      FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
  });

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(context)
          .textTheme
          .titleLarge
          ?.copyWith(
            color:
                AppColors.textPrimary,
            fontSize: 18,
            fontWeight:
                FontWeight.w700,
            letterSpacing: -0.3,
          ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.action,
    required this.onAction,
  });

  final String title;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _SectionTitle(
            title: title,
          ),
        ),

        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(
            foregroundColor:
                AppColors.goldDark,
            padding:
                const EdgeInsets.symmetric(
              horizontal: 5,
            ),
          ),
          child: Row(
            mainAxisSize:
                MainAxisSize.min,
            children: [
              Text(
                action,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight:
                      FontWeight.w700,
                ),
              ),
              const SizedBox(width: 3),
              const Icon(
                Icons
                    .arrow_forward_ios_rounded,
                size: 12,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EventsPlaceholder extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius:
            BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.border,
        ),
      ),
      child: const Row(
        children: [
          _SmallIconBox(
            icon: Icons
                .calendar_month_outlined,
          ),

          SizedBox(width: 13),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  'Upcoming events',
                  style: TextStyle(
                    color: AppColors
                        .textPrimary,
                    fontSize: 13.5,
                    fontWeight:
                        FontWeight.w700,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Events will appear here soon.',
                  style: TextStyle(
                    color: AppColors
                        .textSecondary,
                    fontSize: 11.5,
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

class _SmallIconBox extends StatelessWidget {
  const _SmallIconBox({
    required this.icon,
  });

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 45,
      height: 45,
      decoration: BoxDecoration(
        color: AppColors.goldSoft,
        borderRadius:
            BorderRadius.circular(13),
        border: Border.all(
          color: AppColors.goldBorder,
        ),
      ),
      child: Icon(
        icon,
        color: AppColors.goldDark,
        size: 22,
      ),
    );
  }
}

class _RequestsHub extends StatelessWidget {
  const _RequestsHub({
    required this.initialTab,
    super.key,
  });

  final int initialTab;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: initialTab,
      child: Column(
        children: [
          Padding(
            padding:
                const EdgeInsets.fromLTRB(
              20,
              22,
              20,
              0,
            ),
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  'Requests',
                  style: Theme.of(context)
                      .textTheme
                      .headlineLarge,
                ),

                const SizedBox(height: 8),

                Text(
                  'Manage opponent and trainer requests.',
                  style: Theme.of(context)
                      .textTheme
                      .bodyLarge
                      ?.copyWith(
                        color: AppColors
                            .textSecondary,
                      ),
                ),

                const SizedBox(height: 20),

                const TabBar(
                  labelColor:
                      AppColors.textPrimary,
                  unselectedLabelColor:
                      AppColors.textSecondary,
                  indicatorColor:
                      AppColors.gold,
                  indicatorWeight: 3,
                  indicatorSize:
                      TabBarIndicatorSize.tab,
                  dividerColor:
                      AppColors.divider,
                  tabs: [
                    Tab(
                      text: 'Matches',
                    ),
                    Tab(
                      text: 'Trainer',
                    ),
                  ],
                ),
              ],
            ),
          ),

          const Expanded(
            child: TabBarView(
              children: [
                MatchRequestsScreen(),
                TrainerRelationshipsScreen(
                  viewerRole: 'boxer',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfilePage extends StatelessWidget {
  const _ProfilePage({
    required this.profile,
    required this.onSignOut,
  });

  final BoxerProfile profile;
  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        22,
        24,
        22,
        34,
      ),
      children: [
        Row(
          children: [
            _ProfileAvatar(
              profile: profile,
              size: 72,
              darkFallback: true,
            ),

            const SizedBox(width: 16),

            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Text(
                    profile.displayName,
                    maxLines: 1,
                    overflow:
                        TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(
                          fontWeight:
                              FontWeight.w700,
                        ),
                  ),

                  if (profile
                      .email.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      profile.email,
                      maxLines: 1,
                      overflow:
                          TextOverflow.ellipsis,
                      style:
                          const TextStyle(
                        color: AppColors
                            .textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 28),

        const Divider(height: 1),

        _ProfileRow(
          label: 'Weight class',
          value: profile.weightClass,
        ),

        const Divider(height: 1),

        _ProfileRow(
          label: 'Stance',
          value: profile.stance,
        ),

        const Divider(height: 1),

        _ProfileRow(
          label: 'Experience',
          value: profile.experienceLevel,
        ),

        const Divider(height: 1),

        _ProfileRow(
          label: 'Record',
          value: profile.formattedRecord,
        ),

        const Divider(height: 1),

        _ProfileRow(
          label: 'Location',
          value: profile.location,
        ),

        const Divider(height: 1),

        const SizedBox(height: 28),

        OutlinedButton.icon(
          onPressed: onSignOut,
          icon: const Icon(
            Icons.logout_rounded,
          ),
          label: const Text(
            'Sign out',
          ),
        ),
      ],
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final displayValue = _hasValue(value)
        ? value
        : 'Not set';

    return Padding(
      padding:
          const EdgeInsets.symmetric(
        vertical: 16,
      ),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(
              color:
                  AppColors.textSecondary,
              fontSize: 12.5,
            ),
          ),

          const Spacer(),

          Flexible(
            child: Text(
              displayValue,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color:
                    AppColors.textPrimary,
                fontSize: 12.5,
                fontWeight:
                    FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordValue extends StatelessWidget {
  const _RecordValue({
    required this.value,
    required this.label,
    this.highlighted = false,
  });

  final String value;
  final String label;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            color: highlighted
                ? AppColors.goldDark
                : AppColors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),

        const SizedBox(height: 4),

        Text(
          label,
          style: const TextStyle(
            color:
                AppColors.textSecondary,
            fontSize: 10,
          ),
        ),
      ],
    );
  }
}

class _RecordDivider extends StatelessWidget {
  const _RecordDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 34,
      color: AppColors.divider,
    );
  }
}

class _AvailabilityBadge extends StatelessWidget {
  const _AvailabilityBadge({
    required this.isAvailable,
  });

  final bool isAvailable;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: isAvailable
            ? AppColors.successSoft
            : AppColors.surfaceMuted,
        borderRadius:
            BorderRadius.circular(100),
      ),
      child: Text(
        isAvailable
            ? 'Available'
            : 'Unavailable',
        style: TextStyle(
          color: isAvailable
              ? const Color(0xFF27764B)
              : AppColors.textSecondary,
          fontSize: 9,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ProfileAvatar extends StatelessWidget {
  const _ProfileAvatar({
    required this.profile,
    required this.size,
    this.darkFallback = false,
  });

  final BoxerProfile profile;
  final double size;
  final bool darkFallback;

  @override
  Widget build(BuildContext context) {
    final imageUrl =
        profile.profileImageUrl;

    if (imageUrl != null &&
        imageUrl.trim().isNotEmpty) {
      return ClipOval(
        child: Image.network(
          imageUrl,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) {
            return _InitialsAvatar(
              initials: profile.initials,
              size: size,
              dark: darkFallback,
            );
          },
        ),
      );
    }

    return _InitialsAvatar(
      initials: profile.initials,
      size: size,
      dark: darkFallback,
    );
  }
}

class _InitialsAvatar extends StatelessWidget {
  const _InitialsAvatar({
    required this.initials,
    required this.size,
    required this.dark,
  });

  final String initials;
  final double size;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: dark
            ? AppColors.primary
            : AppColors.goldSoft,
        shape: BoxShape.circle,
        border: dark
            ? null
            : Border.all(
                color:
                    AppColors.goldBorder,
              ),
      ),
      child: Text(
        initials,
        style: TextStyle(
          color: dark
              ? AppColors.white
              : AppColors.textPrimary,
          fontSize: size * 0.31,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

bool _hasValue(String value) {
  final normalized =
      value.trim().toLowerCase();

  return normalized.isNotEmpty &&
      normalized != 'not set' &&
      normalized != 'not provided' &&
      normalized != 'location not set';
}