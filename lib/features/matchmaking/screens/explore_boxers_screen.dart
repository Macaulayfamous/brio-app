import 'package:flutter/material.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../trainer_relationships/services/trainer_relationship_service.dart';

class ExploreBoxersScreen extends StatefulWidget {
  const ExploreBoxersScreen({
    super.key,
  });

  static int requestedInitialTab = 0;

  @override
  State<ExploreBoxersScreen> createState() {
    return _ExploreBoxersScreenState();
  }
}

class _ExploreBoxersScreenState
    extends State<ExploreBoxersScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final ApiClient _apiClient;
  late final TrainerRelationshipService
      _trainerRelationshipService;

  final TextEditingController _searchController =
      TextEditingController();

  List<_OpponentProfile> _opponents =
      const <_OpponentProfile>[];

  List<_TrainerProfile> _trainers =
      const <_TrainerProfile>[];

  Set<String> _pendingOpponentIds =
      const <String>{};

  Set<String> _acceptedOpponentIds =
      const <String>{};

  Set<String> _pendingTrainerIds =
      const <String>{};

  Set<String> _connectedTrainerIds =
      const <String>{};

  bool _isLoadingOpponents = true;
  bool _isLoadingTrainers = true;
  bool _isRefreshing = false;

  String? _opponentsError;
  String? _trainersError;

  String? _requestingOpponentId;
  String? _requestingTrainerId;

  @override
  void initState() {
    super.initState();

    final initialTab =
        ExploreBoxersScreen.requestedInitialTab == 1
            ? 1
            : 0;

    ExploreBoxersScreen.requestedInitialTab = 0;

    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: initialTab,
    );

    _apiClient = ApiClient();

    _trainerRelationshipService =
        TrainerRelationshipService();

    _searchController.addListener(
      _onSearchChanged,
    );

    _loadEverything();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    _apiClient.close();
    _trainerRelationshipService.dispose();

    super.dispose();
  }

  void _onSearchChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<String> _requireIdToken() async {
    final token =
        await SessionService.getIdToken();

    if (token == null ||
        token.trim().isEmpty) {
      throw const ApiException(
        message:
            'Your session has expired. Please sign in again.',
        statusCode: 401,
      );
    }

    return token.trim();
  }

  Future<void> _loadEverything({
    bool refresh = false,
  }) async {
    if (refresh && mounted) {
      setState(() {
        _isRefreshing = true;
      });
    }

    await Future.wait([
      _loadOpponents(),
      _loadTrainers(),
      _loadMatchRequestStatuses(),
      _loadTrainerRelationshipStatuses(),
    ]);

    if (mounted) {
      setState(() {
        _isRefreshing = false;
      });
    }
  }

  Future<void> _loadOpponents() async {
    if (!_isRefreshing && mounted) {
      setState(() {
        _isLoadingOpponents = true;
        _opponentsError = null;
      });
    }

    try {
      final token = await _requireIdToken();

      final response = await _apiClient.get(
        ApiEndpoints.exploreOpponents,
        accessToken: token,
      );

      final items = _extractList(
        response,
        const [
          'opponents',
          'profiles',
          'items',
          'results',
        ],
      );

      final opponents = items
          .map(_OpponentProfile.fromJson)
          .where(
            (opponent) =>
                opponent.userId.isNotEmpty,
          )
          .toList();

      if (!mounted) {
        return;
      }

      setState(() {
        _opponents = opponents;
        _opponentsError = null;
      });
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _opponentsError = error.message;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _opponentsError =
            'Opponents could not be loaded.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingOpponents = false;
        });
      }
    }
  }

  Future<void> _loadTrainers() async {
    if (!_isRefreshing && mounted) {
      setState(() {
        _isLoadingTrainers = true;
        _trainersError = null;
      });
    }

    try {
      final token = await _requireIdToken();

      final response = await _apiClient.get(
        ApiEndpoints.exploreTrainers,
        accessToken: token,
      );

      final items = _extractList(
        response,
        const [
          'trainers',
          'profiles',
          'items',
          'results',
        ],
      );

      final trainers = items
          .map(_TrainerProfile.fromJson)
          .where(
            (trainer) =>
                trainer.userId.isNotEmpty,
          )
          .toList();

      if (!mounted) {
        return;
      }

      setState(() {
        _trainers = trainers;
        _trainersError = null;
      });
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _trainersError = error.message;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _trainersError =
            'Trainers could not be loaded.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingTrainers = false;
        });
      }
    }
  }

  Future<void> _loadMatchRequestStatuses() async {
    try {
      final token = await _requireIdToken();

      final response = await _apiClient.get(
        ApiEndpoints.matchRequests,
        accessToken: token,
      );

      final sent = _extractList(
        response,
        const [
          'sent',
          'sentRequests',
          'outgoing',
          'outgoingRequests',
        ],
      );

      final pendingIds = <String>{};
      final acceptedIds = <String>{};

      for (final request in sent) {
        final defender = _mapValue(
          request['defender'],
        );

        final opponentId = _stringValue(
          request['defenderUserId'] ??
              defender['userId'],
        );

        if (opponentId.isEmpty) {
          continue;
        }

        final status = _stringValue(
          request['status'],
          fallback: 'PENDING',
        ).toUpperCase();

        if (status == 'PENDING') {
          pendingIds.add(opponentId);
        } else if (status == 'ACCEPTED') {
          acceptedIds.add(opponentId);
        }
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _pendingOpponentIds = pendingIds;
        _acceptedOpponentIds = acceptedIds;
      });
    } catch (_) {
      // Discovery still works if statuses fail to load.
    }
  }

  Future<void>
      _loadTrainerRelationshipStatuses() async {
    try {
      final response =
          await _trainerRelationshipService
              .getMyRelationships();

      final pendingIds = response
          .outgoingRequests
          .map(
            (relationship) =>
                relationship.trainerUserId,
          )
          .where(
            (id) => id.isNotEmpty,
          )
          .toSet();

      final connectedIds = response
          .acceptedRelationships
          .map(
            (relationship) =>
                relationship.trainerUserId,
          )
          .where(
            (id) => id.isNotEmpty,
          )
          .toSet();

      if (!mounted) {
        return;
      }

      setState(() {
        _pendingTrainerIds = pendingIds;
        _connectedTrainerIds = connectedIds;
      });
    } catch (_) {
      // Trainer discovery still works.
    }
  }

  List<Map<String, dynamic>> _extractList(
    Map<String, dynamic> response,
    List<String> keys,
  ) {
    final containers =
        <Map<String, dynamic>>[
      response,
    ];

    final data = response['data'];

    if (data is Map) {
      containers.add(
        Map<String, dynamic>.from(data),
      );
    }

    for (final container in containers) {
      for (final key in keys) {
        final value = container[key];

        if (value is List) {
          return value
              .whereType<Map>()
              .map(
                (item) =>
                    Map<String, dynamic>.from(
                  item,
                ),
              )
              .toList();
        }
      }
    }

    return const <Map<String, dynamic>>[];
  }

  Future<void> _requestMatch(
    _OpponentProfile opponent,
  ) async {
    if (_requestingOpponentId != null) {
      return;
    }

    final state = _opponentRequestState(
      opponent.userId,
    );

    if (state ==
        _OpponentRequestState.pending) {
      _showMessage(
        'A pending request already exists.',
      );
      return;
    }

    if (state ==
        _OpponentRequestState.accepted) {
      _showMessage(
        'You already matched with this boxer.',
      );
      return;
    }

    final message =
        await _openMatchRequestDialog(
      opponent,
    );

    if (message == null || !mounted) {
      return;
    }

    setState(() {
      _requestingOpponentId =
          opponent.userId;
    });

    try {
      final token = await _requireIdToken();

      await _apiClient.post(
        ApiEndpoints.matchRequests,
        accessToken: token,
        body: <String, dynamic>{
          'opponentUserId': opponent.userId,
          'message': message.trim(),
        },
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _pendingOpponentIds = {
          ..._pendingOpponentIds,
          opponent.userId,
        };
      });

      _showMessage(
        'Match request sent successfully.',
      );
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }

      _showMessage(error.message);
      await _loadMatchRequestStatuses();
    } catch (_) {
      if (!mounted) {
        return;
      }

      _showMessage(
        'The match request could not be sent.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _requestingOpponentId = null;
        });
      }
    }
  }

  Future<String?> _openMatchRequestDialog(
    _OpponentProfile opponent,
  ) async {
    final controller =
        TextEditingController();

    try {
      return await showDialog<String?>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            backgroundColor:
                AppColors.background,
            surfaceTintColor:
                Colors.transparent,
            title: Text(
              'Request ${opponent.displayName}?',
            ),
            content: Column(
              mainAxisSize:
                  MainAxisSize.min,
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                if (!opponent.isRecommended)
                  Container(
                    width: double.infinity,
                    margin:
                        const EdgeInsets.only(
                      bottom: 14,
                    ),
                    padding:
                        const EdgeInsets.all(
                      12,
                    ),
                    decoration: BoxDecoration(
                      color:
                          AppColors.goldSoft,
                      borderRadius:
                          BorderRadius.circular(
                        10,
                      ),
                      border: Border.all(
                        color:
                            AppColors.goldBorder,
                      ),
                    ),
                    child: const Text(
                      'This boxer is outside your recommended criteria. Review the profile carefully before continuing.',
                      style: TextStyle(
                        color:
                            AppColors.goldDark,
                        fontSize: 11.5,
                        height: 1.4,
                      ),
                    ),
                  ),
                const Text(
                  'Add a short message or leave it blank.',
                  style: TextStyle(
                    color:
                        AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: controller,
                  maxLength: 300,
                  minLines: 2,
                  maxLines: 4,
                  textCapitalization:
                      TextCapitalization.sentences,
                  decoration:
                      const InputDecoration(
                    hintText:
                        'Would you like to arrange a match?',
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(
                    dialogContext,
                  ).pop(null);
                },
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(
                    dialogContext,
                  ).pop(controller.text);
                },
                child: const Text(
                  'Send request',
                ),
              ),
            ],
          );
        },
      );
    } finally {
      controller.dispose();
    }
  }

  Future<void> _requestTrainer(
    _TrainerProfile trainer,
  ) async {
    if (_requestingTrainerId != null) {
      return;
    }

    if (_connectedTrainerIds.isNotEmpty) {
      _showMessage(
        'You are already connected to a trainer.',
      );
      return;
    }

    if (_pendingTrainerIds.isNotEmpty) {
      _showMessage(
        'You already have a pending trainer request.',
      );
      return;
    }

    final confirmed =
        await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor:
              AppColors.background,
          surfaceTintColor:
              Colors.transparent,
          title: const Text(
            'Request this trainer?',
          ),
          content: Text(
            'Send a coaching request to '
            '${trainer.displayName}?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(
                  dialogContext,
                ).pop(false);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(
                  dialogContext,
                ).pop(true);
              },
              child: const Text(
                'Send request',
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() {
      _requestingTrainerId =
          trainer.userId;
    });

    try {
      final relationship =
          await _trainerRelationshipService
              .requestTrainer(
        trainerUserId: trainer.userId,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _pendingTrainerIds = {
          ..._pendingTrainerIds,
          relationship.trainerUserId,
        };
      });

      _showMessage(
        'Trainer request sent successfully.',
      );
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }

      _showMessage(error.message);
      await _loadTrainerRelationshipStatuses();
    } catch (_) {
      if (!mounted) {
        return;
      }

      _showMessage(
        'The trainer request could not be sent.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _requestingTrainerId = null;
        });
      }
    }
  }

  void _showOpponentProfile(
    _OpponentProfile opponent,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor:
          AppColors.background,
      builder: (sheetContext) {
        return _OpponentProfileSheet(
          opponent: opponent,
          state: _opponentRequestState(
            opponent.userId,
          ),
          isRequesting:
              _requestingOpponentId ==
                  opponent.userId,
          onRequest: () {
            Navigator.of(
              sheetContext,
            ).pop();

            _requestMatch(opponent);
          },
        );
      },
    );
  }

  void _showTrainerProfile(
    _TrainerProfile trainer,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor:
          AppColors.background,
      builder: (sheetContext) {
        return _TrainerProfileSheet(
          trainer: trainer,
          state: _trainerRequestState(
            trainer.userId,
          ),
          isRequesting:
              _requestingTrainerId ==
                  trainer.userId,
          onRequest: () {
            Navigator.of(
              sheetContext,
            ).pop();

            _requestTrainer(trainer);
          },
        );
      },
    );
  }

  _OpponentRequestState _opponentRequestState(
    String userId,
  ) {
    if (_acceptedOpponentIds.contains(
      userId,
    )) {
      return _OpponentRequestState.accepted;
    }

    if (_pendingOpponentIds.contains(
      userId,
    )) {
      return _OpponentRequestState.pending;
    }

    return _OpponentRequestState.available;
  }

  _TrainerRequestState _trainerRequestState(
    String userId,
  ) {
    if (_connectedTrainerIds.contains(
      userId,
    )) {
      return _TrainerRequestState.connected;
    }

    if (_pendingTrainerIds.contains(
      userId,
    )) {
      return _TrainerRequestState.pending;
    }

    return _TrainerRequestState.available;
  }

  List<_OpponentProfile> get _visibleOpponents {
    final query = _searchController.text
        .trim()
        .toLowerCase();

    if (query.isEmpty) {
      return _opponents;
    }

    return _opponents.where((opponent) {
      final searchText = <String>[
        opponent.displayName,
        opponent.fullName,
        opponent.weightClass,
        opponent.boxingLevel,
        opponent.stance,
        opponent.location,
        opponent.gym,
      ].join(' ').toLowerCase();

      return searchText.contains(query);
    }).toList();
  }

  List<_TrainerProfile> get _visibleTrainers {
    final query = _searchController.text
        .trim()
        .toLowerCase();

    if (query.isEmpty) {
      return _trainers;
    }

    return _trainers.where((trainer) {
      final searchText = <String>[
        trainer.displayName,
        trainer.gym,
        trainer.location,
        trainer.bio,
        ...trainer.specializations,
      ].join(' ').toLowerCase();

      return searchText.contains(query);
    }).toList();
  }

  List<_OpponentProfile> get _recommended {
    return _visibleOpponents
        .where(
          (opponent) =>
              opponent.isRecommended,
        )
        .toList();
  }

  List<_OpponentProfile> get _others {
    return _visibleOpponents
        .where(
          (opponent) =>
              !opponent.isRecommended,
        )
        .toList();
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

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _ExploreHeader(
          searchController:
              _searchController,
          tabController: _tabController,
          isRefreshing: _isRefreshing,
          onRefresh: () {
            _loadEverything(
              refresh: true,
            );
          },
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildOpponentsTab(),
              _buildTrainersTab(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOpponentsTab() {
    if (_isLoadingOpponents) {
      return const _LoadingState();
    }

    if (_opponentsError != null &&
        _opponents.isEmpty) {
      return _ErrorState(
        message: _opponentsError!,
        onRetry: _loadOpponents,
      );
    }

    if (_opponents.isEmpty) {
      return _EmptyState(
        icon: Icons.sports_mma_outlined,
        title: 'No boxers available',
        description:
            'Active boxer profiles will appear here.',
        onRefresh: () {
          return _loadEverything(
            refresh: true,
          );
        },
      );
    }

    if (_visibleOpponents.isEmpty) {
      return const _NoSearchResults(
        subject: 'boxers',
      );
    }

    final recommended = _recommended;
    final others = _others;

    return RefreshIndicator(
      onRefresh: () {
        return _loadEverything(
          refresh: true,
        );
      },
      color: AppColors.gold,
      child: ListView(
        physics:
            const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          20,
          20,
          20,
          34,
        ),
        children: [
          if (recommended.isNotEmpty) ...[
            _SectionHeader(
              title: 'Recommended for you',
              subtitle:
                  '${recommended.length} strong ${recommended.length == 1 ? 'match' : 'matches'}',
            ),
            const SizedBox(height: 12),
            for (var index = 0;
                index < recommended.length;
                index++) ...[
              _OpponentCard(
                opponent:
                    recommended[index],
                state:
                    _opponentRequestState(
                  recommended[index].userId,
                ),
                isRequesting:
                    _requestingOpponentId ==
                        recommended[index]
                            .userId,
                onViewProfile: () {
                  _showOpponentProfile(
                    recommended[index],
                  );
                },
                onRequest: () {
                  _requestMatch(
                    recommended[index],
                  );
                },
              ),
              if (index <
                  recommended.length - 1)
                const SizedBox(height: 12),
            ],
          ],
          if (recommended.isNotEmpty &&
              others.isNotEmpty)
            const SizedBox(height: 28),
          if (others.isNotEmpty) ...[
            _SectionHeader(
              title: 'Other boxers',
              subtitle:
                  '${others.length} more ${others.length == 1 ? 'profile' : 'profiles'}',
            ),
            const SizedBox(height: 12),
            for (var index = 0;
                index < others.length;
                index++) ...[
              _OpponentCard(
                opponent: others[index],
                state:
                    _opponentRequestState(
                  others[index].userId,
                ),
                isRequesting:
                    _requestingOpponentId ==
                        others[index].userId,
                onViewProfile: () {
                  _showOpponentProfile(
                    others[index],
                  );
                },
                onRequest: () {
                  _requestMatch(
                    others[index],
                  );
                },
              ),
              if (index < others.length - 1)
                const SizedBox(height: 12),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildTrainersTab() {
    if (_isLoadingTrainers) {
      return const _LoadingState();
    }

    if (_trainersError != null &&
        _trainers.isEmpty) {
      return _ErrorState(
        message: _trainersError!,
        onRetry: _loadTrainers,
      );
    }

    if (_trainers.isEmpty) {
      return _EmptyState(
        icon:
            Icons.fitness_center_rounded,
        title: 'No trainers available',
        description:
            'Active trainers will appear here.',
        onRefresh: () {
          return _loadEverything(
            refresh: true,
          );
        },
      );
    }

    final trainers = _visibleTrainers;

    if (trainers.isEmpty) {
      return const _NoSearchResults(
        subject: 'trainers',
      );
    }

    return RefreshIndicator(
      onRefresh: () {
        return _loadEverything(
          refresh: true,
        );
      },
      color: AppColors.gold,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(
          20,
          20,
          20,
          34,
        ),
        itemCount: trainers.length,
        separatorBuilder: (_, __) {
          return const SizedBox(height: 12);
        },
        itemBuilder: (context, index) {
          final trainer =
              trainers[index];

          return _TrainerCard(
            trainer: trainer,
            state: _trainerRequestState(
              trainer.userId,
            ),
            isRequesting:
                _requestingTrainerId ==
                    trainer.userId,
            onViewProfile: () {
              _showTrainerProfile(
                trainer,
              );
            },
            onRequest: () {
              _requestTrainer(trainer);
            },
          );
        },
      ),
    );
  }
}

class _ExploreHeader extends StatelessWidget {
  const _ExploreHeader({
    required this.searchController,
    required this.tabController,
    required this.isRefreshing,
    required this.onRefresh,
  });

  final TextEditingController
      searchController;

  final TabController tabController;
  final bool isRefreshing;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final width =
        MediaQuery.sizeOf(context).width;

    final horizontalPadding =
        width < 370 ? 14.0 : 20.0;

    return Container(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        20,
        horizontalPadding,
        0,
      ),
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(
          bottom: BorderSide(
            color: AppColors.divider,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Explore',
                  style: Theme.of(context)
                      .textTheme
                      .headlineLarge,
                ),
              ),
              IconButton(
                onPressed: isRefreshing
                    ? null
                    : onRefresh,
                icon: isRefreshing
                    ? const SizedBox(
                        width: 19,
                        height: 19,
                        child:
                            CircularProgressIndicator(
                          strokeWidth: 2,
                          color:
                              AppColors.gold,
                        ),
                      )
                    : const Icon(
                        Icons.refresh_rounded,
                      ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          const Text(
            'Discover every boxer and see your strongest matches first.',
            style: TextStyle(
              color:
                  AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: searchController,
            decoration:
                const InputDecoration(
              hintText:
                  'Search name, gym or location',
              prefixIcon: Icon(
                Icons.search_rounded,
              ),
            ),
          ),
          const SizedBox(height: 14),
          TabBar(
            controller: tabController,
            labelColor: AppColors.primary,
            unselectedLabelColor:
                AppColors.textSecondary,
            indicatorColor: AppColors.gold,
            indicatorWeight: 3,
            indicatorSize:
                TabBarIndicatorSize.tab,
            dividerColor: AppColors.divider,
            tabs: const [
              Tab(text: 'Boxers'),
              Tab(text: 'Trainers'),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment:
          CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(
                  fontSize: 19,
                ),
          ),
        ),
        Text(
          subtitle,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _OpponentCard extends StatelessWidget {
  const _OpponentCard({
    required this.opponent,
    required this.state,
    required this.isRequesting,
    required this.onViewProfile,
    required this.onRequest,
  });

  final _OpponentProfile opponent;
  final _OpponentRequestState state;
  final bool isRequesting;

  final VoidCallback onViewProfile;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    final details = <String>[
      opponent.weightClass,
      opponent.boxingLevel,
      opponent.record,
    ].where(
      (value) => value.isNotEmpty,
    ).join(' • ');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius:
            BorderRadius.circular(15),
        border: Border.all(
          color: opponent.isRecommended
              ? AppColors.goldBorder
              : AppColors.border,
        ),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              _NetworkAvatar(
                imageUrl:
                    opponent.profilePhotoUrl,
                initials: opponent.initials,
                size: 62,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            opponent.displayName,
                            maxLines: 1,
                            overflow:
                                TextOverflow.ellipsis,
                            style: const TextStyle(
                              color:
                                  AppColors.textPrimary,
                              fontSize: 15,
                              fontWeight:
                                  FontWeight.w700,
                            ),
                          ),
                        ),
                        _CompatibilityBadge(
                          score: opponent
                              .compatibilityScore,
                          level: opponent
                              .recommendationLevel,
                        ),
                      ],
                    ),
                    if (opponent.fullName.isNotEmpty &&
                        opponent.fullName !=
                            opponent.displayName) ...[
                      const SizedBox(height: 4),
                      Text(
                        opponent.fullName,
                        maxLines: 1,
                        overflow:
                            TextOverflow.ellipsis,
                        style: const TextStyle(
                          color:
                              AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                    if (details.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        details,
                        maxLines: 1,
                        overflow:
                            TextOverflow.ellipsis,
                        style: const TextStyle(
                          color:
                              AppColors.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                    if (opponent.location.isNotEmpty) ...[
                      const SizedBox(height: 7),
                      Row(
                        children: [
                          const Icon(
                            Icons
                                .location_on_outlined,
                            size: 14,
                            color:
                                AppColors.textMuted,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              opponent.location,
                              maxLines: 1,
                              overflow:
                                  TextOverflow.ellipsis,
                              style: const TextStyle(
                                color:
                                    AppColors.textMuted,
                                fontSize: 10.8,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (opponent.reasons.isNotEmpty) ...[
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 7,
                runSpacing: 7,
                children: opponent.reasons
                    .take(3)
                    .map(
                      (reason) =>
                          _SmallChip(
                        text: reason,
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
          const SizedBox(height: 15),
          const Divider(height: 1),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 42,
                  child: OutlinedButton(
                    onPressed: onViewProfile,
                    child: const Text(
                      'View profile',
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 42,
                  child: _OpponentButton(
                    state: state,
                    isLoading: isRequesting,
                    onPressed: onRequest,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TrainerCard extends StatelessWidget {
  const _TrainerCard({
    required this.trainer,
    required this.state,
    required this.isRequesting,
    required this.onViewProfile,
    required this.onRequest,
  });

  final _TrainerProfile trainer;
  final _TrainerRequestState state;
  final bool isRequesting;

  final VoidCallback onViewProfile;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius:
            BorderRadius.circular(15),
        border: Border.all(
          color: trainer.isVerified
              ? AppColors.goldBorder
              : AppColors.border,
        ),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              _NetworkAvatar(
                imageUrl:
                    trainer.profilePhotoUrl,
                initials: trainer.initials,
                size: 62,
                goldFallback: true,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            trainer.displayName,
                            maxLines: 1,
                            overflow:
                                TextOverflow.ellipsis,
                            style: const TextStyle(
                              color:
                                  AppColors.textPrimary,
                              fontSize: 15,
                              fontWeight:
                                  FontWeight.w700,
                            ),
                          ),
                        ),
                        if (trainer.isVerified)
                          const Icon(
                            Icons.verified_rounded,
                            color: AppColors.gold,
                            size: 18,
                          ),
                      ],
                    ),
                    if (trainer.gym.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        trainer.gym,
                        style: const TextStyle(
                          color:
                              AppColors.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                    if (trainer.yearsExperience >
                        0) ...[
                      const SizedBox(height: 7),
                      Text(
                        '${trainer.yearsExperience} years experience',
                        style: const TextStyle(
                          color:
                              AppColors.textSecondary,
                          fontSize: 10.8,
                        ),
                      ),
                    ],
                    if (trainer.location.isNotEmpty) ...[
                      const SizedBox(height: 7),
                      Text(
                        trainer.location,
                        maxLines: 1,
                        overflow:
                            TextOverflow.ellipsis,
                        style: const TextStyle(
                          color:
                              AppColors.textMuted,
                          fontSize: 10.8,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (trainer
              .specializations.isNotEmpty) ...[
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 7,
                runSpacing: 7,
                children: trainer.specializations
                    .take(3)
                    .map(
                      (item) => _SmallChip(
                        text: item,
                        gold: true,
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
          const SizedBox(height: 15),
          const Divider(height: 1),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 42,
                  child: OutlinedButton(
                    onPressed: onViewProfile,
                    child: const Text(
                      'View profile',
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 42,
                  child: _TrainerButton(
                    state: state,
                    isLoading: isRequesting,
                    onPressed: onRequest,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OpponentButton extends StatelessWidget {
  const _OpponentButton({
    required this.state,
    required this.isLoading,
    required this.onPressed,
  });

  final _OpponentRequestState state;
  final bool isLoading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (state ==
        _OpponentRequestState.accepted) {
      return const _StateButton(
        text: 'Matched',
        success: true,
      );
    }

    if (state ==
        _OpponentRequestState.pending) {
      return const _StateButton(
        text: 'Pending',
      );
    }

    return ElevatedButton(
      onPressed:
          isLoading ? null : onPressed,
      child: isLoading
          ? const SizedBox(
              width: 18,
              height: 18,
              child:
                  CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.gold,
              ),
            )
          : const Text(
              'Request match',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
    );
  }
}

class _TrainerButton extends StatelessWidget {
  const _TrainerButton({
    required this.state,
    required this.isLoading,
    required this.onPressed,
  });

  final _TrainerRequestState state;
  final bool isLoading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (state ==
        _TrainerRequestState.connected) {
      return const _StateButton(
        text: 'Connected',
        success: true,
      );
    }

    if (state ==
        _TrainerRequestState.pending) {
      return const _StateButton(
        text: 'Pending',
      );
    }

    return ElevatedButton(
      onPressed:
          isLoading ? null : onPressed,
      child: isLoading
          ? const SizedBox(
              width: 18,
              height: 18,
              child:
                  CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.gold,
              ),
            )
          : const Text(
              'Request',
            ),
    );
  }
}

class _StateButton extends StatelessWidget {
  const _StateButton({
    required this.text,
    this.success = false,
  });

  final String text;
  final bool success;

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: success
            ? AppColors.successSoft
            : AppColors.goldSoft,
        borderRadius:
            BorderRadius.circular(7),
        border: Border.all(
          color: success
              ? const Color(0xFFB9DFC9)
              : AppColors.goldBorder,
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: success
              ? AppColors.success
              : AppColors.goldDark,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _OpponentProfileSheet extends StatelessWidget {
  const _OpponentProfileSheet({
    required this.opponent,
    required this.state,
    required this.isRequesting,
    required this.onRequest,
  });

  final _OpponentProfile opponent;
  final _OpponentRequestState state;
  final bool isRequesting;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          22,
          12,
          22,
          30,
        ),
        child: Column(
          children: [
            const _SheetHandle(),
            const SizedBox(height: 24),
            _NetworkAvatar(
              imageUrl:
                  opponent.profilePhotoUrl,
              initials: opponent.initials,
              size: 92,
            ),
            const SizedBox(height: 14),
            Text(
              opponent.displayName,
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .headlineMedium,
            ),
            if (opponent.fullName.isNotEmpty &&
                opponent.fullName !=
                    opponent.displayName) ...[
              const SizedBox(height: 5),
              Text(
                opponent.fullName,
                style: const TextStyle(
                  color:
                      AppColors.textSecondary,
                ),
              ),
            ],
            const SizedBox(height: 12),
            _CompatibilityBadge(
              score:
                  opponent.compatibilityScore,
              level:
                  opponent.recommendationLevel,
            ),
            const SizedBox(height: 24),
            _InformationGroup(
              rows: [
                _InformationData(
                  'Boxing level',
                  opponent.boxingLevel,
                ),
                _InformationData(
                  'Weight class',
                  opponent.weightClass,
                ),
                _InformationData(
                  'Record',
                  opponent.record,
                ),
                _InformationData(
                  'Stance',
                  opponent.stance,
                ),
                _InformationData(
                  'Gym',
                  opponent.gym,
                ),
                _InformationData(
                  'Location',
                  opponent.location,
                ),
              ],
            ),
            if (opponent.reasons.isNotEmpty) ...[
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Why you match',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge,
                ),
              ),
              const SizedBox(height: 11),
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: opponent.reasons
                      .map(
                        (reason) =>
                            _SmallChip(
                          text: reason,
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
            if (opponent.cautions.isNotEmpty) ...[
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Review before requesting',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge,
                ),
              ),
              const SizedBox(height: 11),
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: opponent.cautions
                      .map(
                        (caution) =>
                            _SmallChip(
                          text: caution,
                          warning: true,
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: _OpponentButton(
                state: state,
                isLoading: isRequesting,
                onPressed: onRequest,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrainerProfileSheet extends StatelessWidget {
  const _TrainerProfileSheet({
    required this.trainer,
    required this.state,
    required this.isRequesting,
    required this.onRequest,
  });

  final _TrainerProfile trainer;
  final _TrainerRequestState state;
  final bool isRequesting;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          22,
          12,
          22,
          30,
        ),
        child: Column(
          children: [
            const _SheetHandle(),
            const SizedBox(height: 24),
            _NetworkAvatar(
              imageUrl:
                  trainer.profilePhotoUrl,
              initials: trainer.initials,
              size: 92,
              goldFallback: true,
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment:
                  MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    trainer.displayName,
                    textAlign:
                        TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .headlineMedium,
                  ),
                ),
                if (trainer.isVerified) ...[
                  const SizedBox(width: 7),
                  const Icon(
                    Icons.verified_rounded,
                    color: AppColors.gold,
                    size: 21,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 24),
            _InformationGroup(
              rows: [
                _InformationData(
                  'Experience',
                  trainer.yearsExperience > 0
                      ? '${trainer.yearsExperience} years'
                      : '',
                ),
                _InformationData(
                  'Gym',
                  trainer.gym,
                ),
                _InformationData(
                  'Location',
                  trainer.location,
                ),
                _InformationData(
                  'Verification',
                  trainer.isVerified
                      ? 'Verified'
                      : 'Unverified',
                ),
              ],
            ),
            if (trainer
                .specializations.isNotEmpty) ...[
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Specializations',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge,
                ),
              ),
              const SizedBox(height: 11),
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children:
                      trainer.specializations
                          .map(
                            (item) =>
                                _SmallChip(
                              text: item,
                              gold: true,
                            ),
                          )
                          .toList(),
                ),
              ),
            ],
            if (trainer.bio.isNotEmpty) ...[
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'About',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                trainer.bio,
                style: const TextStyle(
                  color:
                      AppColors.textSecondary,
                  height: 1.5,
                ),
              ),
            ],
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: _TrainerButton(
                state: state,
                isLoading: isRequesting,
                onPressed: onRequest,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InformationGroup extends StatelessWidget {
  const _InformationGroup({
    required this.rows,
  });

  final List<_InformationData> rows;

  @override
  Widget build(BuildContext context) {
    final visibleRows = rows
        .where(
          (row) =>
              row.value.trim().isNotEmpty,
        )
        .toList();

    return Container(
      decoration: BoxDecoration(
        borderRadius:
            BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.border,
        ),
      ),
      child: Column(
        children: [
          for (var index = 0;
              index < visibleRows.length;
              index++) ...[
            _InformationRow(
              label:
                  visibleRows[index].label,
              value:
                  visibleRows[index].value,
            ),
            if (index <
                visibleRows.length - 1)
              const Divider(height: 1),
          ],
        ],
      ),
    );
  }
}

class _InformationData {
  const _InformationData(
    this.label,
    this.value,
  );

  final String label;
  final String value;
}

class _InformationRow extends StatelessWidget {
  const _InformationRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 14,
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
              value,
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

class _CompatibilityBadge extends StatelessWidget {
  const _CompatibilityBadge({
    required this.score,
    required this.level,
  });

  final int score;
  final String level;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: AppColors.goldSoft,
        borderRadius:
            BorderRadius.circular(100),
        border: Border.all(
          color: AppColors.goldBorder,
        ),
      ),
      child: Text(
        '$score% match',
        style: const TextStyle(
          color: AppColors.goldDark,
          fontSize: 9,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _SmallChip extends StatelessWidget {
  const _SmallChip({
    required this.text,
    this.gold = false,
    this.warning = false,
  });

  final String text;
  final bool gold;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final background = warning
        ? AppColors.goldSoft
        : gold
            ? AppColors.goldSoft
            : AppColors.surface;

    final border = warning || gold
        ? AppColors.goldBorder
        : AppColors.border;

    final foreground = warning || gold
        ? AppColors.goldDark
        : AppColors.textSecondary;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius:
            BorderRadius.circular(100),
        border: Border.all(
          color: border,
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: foreground,
          fontSize: 9.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _NetworkAvatar extends StatelessWidget {
  const _NetworkAvatar({
    required this.imageUrl,
    required this.initials,
    required this.size,
    this.goldFallback = false,
  });

  final String imageUrl;
  final String initials;
  final double size;
  final bool goldFallback;

  @override
  Widget build(BuildContext context) {
    if (imageUrl.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          imageUrl,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) {
            return _FallbackAvatar(
              initials: initials,
              size: size,
              gold: goldFallback,
            );
          },
        ),
      );
    }

    return _FallbackAvatar(
      initials: initials,
      size: size,
      gold: goldFallback,
    );
  }
}

class _FallbackAvatar extends StatelessWidget {
  const _FallbackAvatar({
    required this.initials,
    required this.size,
    required this.gold,
  });

  final String initials;
  final double size;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: gold
            ? AppColors.goldSoft
            : AppColors.accentBlue,
        shape: BoxShape.circle,
      ),
      child: Text(
        initials,
        style: TextStyle(
          color: AppColors.primary,
          fontSize: size * 0.27,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 4,
      decoration: BoxDecoration(
        color: AppColors.border,
        borderRadius:
            BorderRadius.circular(100),
      ),
    );
  }
}

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: CircularProgressIndicator(
        strokeWidth: 2.3,
        color: AppColors.gold,
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.description,
    required this.onRefresh,
  });

  final IconData icon;
  final String title;
  final String description;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      color: AppColors.gold,
      child: ListView(
        physics:
            const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          28,
          78,
          28,
          30,
        ),
        children: [
          Icon(
            icon,
            color: AppColors.goldDark,
            size: 42,
          ),
          const SizedBox(height: 20),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color:
                  AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 42,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: onRetry,
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoSearchResults extends StatelessWidget {
  const _NoSearchResults({
    required this.subject,
  });

  final String subject;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        'No matching $subject',
        style: const TextStyle(
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

enum _OpponentRequestState {
  available,
  pending,
  accepted,
}

enum _TrainerRequestState {
  available,
  pending,
  connected,
}

class _OpponentProfile {
  const _OpponentProfile({
    required this.userId,
    required this.fullName,
    required this.ringName,
    required this.weightClass,
    required this.boxingLevel,
    required this.stance,
    required this.record,
    required this.gym,
    required this.location,
    required this.profilePhotoUrl,
    required this.compatibilityScore,
    required this.recommendationLevel,
    required this.isRecommended,
    required this.reasons,
    required this.cautions,
  });

  final String userId;
  final String fullName;
  final String ringName;

  final String weightClass;
  final String boxingLevel;
  final String stance;
  final String record;
  final String gym;
  final String location;
  final String profilePhotoUrl;

  final int compatibilityScore;
  final String recommendationLevel;
  final bool isRecommended;

  final List<String> reasons;
  final List<String> cautions;

  String get displayName {
    if (ringName.isNotEmpty) {
      return ringName;
    }

    return fullName.isEmpty
        ? 'Boxer'
        : fullName;
  }

  String get initials {
    return _initials(displayName);
  }

  factory _OpponentProfile.fromJson(
    Map<String, dynamic> json,
  ) {
    final boxer = _mapValue(
      json['boxer'] ??
          json['profile'] ??
          json,
    );

    final boxingLevel = _stringValue(
      boxer['boxingLevel'] ??
          boxer['experienceLevel'],
    );

    final professional = boxingLevel
        .toLowerCase()
        .contains('professional');

    final recordMap = _mapValue(
      professional
          ? boxer['professionalRecord']
          : boxer['amateurRecord'],
    );

    final wins = _intValue(
      recordMap['wins'] ??
          boxer['wins'],
    );

    final losses = _intValue(
      recordMap['losses'] ??
          boxer['losses'],
    );

    final draws = _intValue(
      recordMap['draws'] ??
          boxer['draws'],
    );

    return _OpponentProfile(
      userId: _stringValue(
        boxer['userId'],
      ),
      fullName: _stringValue(
        boxer['fullName'],
      ),
      ringName: _stringValue(
        boxer['ringName'],
      ),
      weightClass: _stringValue(
        boxer['weightClass'],
      ),
      boxingLevel: boxingLevel,
      stance: _stringValue(
        boxer['stance'],
      ),
      record: '$wins-$losses-$draws',
      gym: _stringValue(
        boxer['gym'],
      ),
      location: _locationFromJson(
        boxer,
      ),
      profilePhotoUrl: _stringValue(
        boxer['profilePhotoUrl'] ??
            boxer['profileImageUrl'],
      ),
      compatibilityScore: _intValue(
        json['compatibilityScore'],
      ),
      recommendationLevel: _stringValue(
        json['recommendationLevel'],
        fallback: 'LOW',
      ).toUpperCase(),
      isRecommended: _boolValue(
        json['isRecommended'],
      ),
      reasons: _stringList(
        json['reasons'],
      ),
      cautions: _stringList(
        json['cautions'],
      ),
    );
  }
}

class _TrainerProfile {
  const _TrainerProfile({
    required this.userId,
    required this.fullName,
    required this.bio,
    required this.gym,
    required this.city,
    required this.state,
    required this.country,
    required this.yearsExperience,
    required this.specializations,
    required this.profilePhotoUrl,
    required this.verificationStatus,
  });

  final String userId;
  final String fullName;
  final String bio;
  final String gym;

  final String city;
  final String state;
  final String country;

  final int yearsExperience;
  final List<String> specializations;

  final String profilePhotoUrl;
  final String verificationStatus;

  String get displayName {
    return fullName.isEmpty
        ? 'Trainer'
        : fullName;
  }

  String get location {
    return <String>[
      city,
      state,
      country,
    ].where(
      (value) => value.isNotEmpty,
    ).join(', ');
  }

  String get initials {
    return _initials(displayName);
  }

  bool get isVerified {
    return verificationStatus.toUpperCase() ==
        'VERIFIED';
  }

  factory _TrainerProfile.fromJson(
    Map<String, dynamic> json,
  ) {
    return _TrainerProfile(
      userId: _stringValue(
        json['userId'],
      ),
      fullName: _stringValue(
        json['fullName'],
      ),
      bio: _stringValue(
        json['bio'],
      ),
      gym: _stringValue(
        json['gym'],
      ),
      city: _stringValue(
        json['city'],
      ),
      state: _stringValue(
        json['state'],
      ),
      country: _stringValue(
        json['country'],
      ),
      yearsExperience: _intValue(
        json['yearsExperience'],
      ),
      specializations: _stringList(
        json['specializations'],
      ),
      profilePhotoUrl: _stringValue(
        json['profilePhotoUrl'],
      ),
      verificationStatus: _stringValue(
        json['verificationStatus'],
        fallback: 'UNVERIFIED',
      ),
    );
  }
}

Map<String, dynamic> _mapValue(
  dynamic value,
) {
  if (value is Map<String, dynamic>) {
    return value;
  }

  if (value is Map) {
    return Map<String, dynamic>.from(
      value,
    );
  }

  return <String, dynamic>{};
}

String _stringValue(
  dynamic value, {
  String fallback = '',
}) {
  final parsed =
      value?.toString().trim() ?? '';

  return parsed.isEmpty
      ? fallback
      : parsed;
}

int _intValue(dynamic value) {
  if (value is int) {
    return value;
  }

  if (value is num) {
    return value.round();
  }

  return int.tryParse(
        value?.toString().trim() ?? '',
      ) ??
      0;
}

bool _boolValue(dynamic value) {
  if (value is bool) {
    return value;
  }

  return value
          ?.toString()
          .trim()
          .toLowerCase() ==
      'true';
}

List<String> _stringList(dynamic value) {
  if (value is! List) {
    return const <String>[];
  }

  return value
      .map(_stringValue)
      .where(
        (value) => value.isNotEmpty,
      )
      .toList();
}

String _locationFromJson(
  Map<String, dynamic> json,
) {
  return <String>[
    _stringValue(json['city']),
    _stringValue(json['state']),
    _stringValue(json['country']),
  ].where(
    (value) => value.isNotEmpty,
  ).join(', ');
}

String _initials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where(
        (part) => part.isNotEmpty,
      )
      .toList();

  if (parts.isEmpty) {
    return 'BR';
  }

  if (parts.length == 1) {
    return parts.first
        .substring(0, 1)
        .toUpperCase();
  }

  return '${parts.first.substring(0, 1)}'
          '${parts.last.substring(0, 1)}'
      .toUpperCase();
}