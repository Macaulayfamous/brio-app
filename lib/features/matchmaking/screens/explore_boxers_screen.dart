import '../../../core/ui/brio_ui.dart';
import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../trainer_relationships/services/trainer_relationship_service.dart';

class ExploreBoxersScreen extends StatefulWidget {
  const ExploreBoxersScreen({super.key});

  static int requestedInitialTab = 0;

  @override
  State<ExploreBoxersScreen> createState() {
    return _ExploreBoxersScreenState();
  }
}

class _ExploreBoxersScreenState extends State<ExploreBoxersScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final ApiClient _apiClient;
  late final TrainerRelationshipService _trainerRelationshipService;

  final TextEditingController _searchController = TextEditingController();

  List<_OpponentProfile> _opponents = const <_OpponentProfile>[];

  List<_TrainerProfile> _trainers = const <_TrainerProfile>[];

  Set<String> _pendingOpponentIds = const <String>{};

  Set<String> _acceptedOpponentIds = const <String>{};

  Set<String> _pendingTrainerIds = const <String>{};

  Set<String> _connectedTrainerIds = const <String>{};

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

    final initialTab = ExploreBoxersScreen.requestedInitialTab == 1 ? 1 : 0;

    ExploreBoxersScreen.requestedInitialTab = 0;

    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: initialTab,
    );

    _apiClient = ApiClient();

    _trainerRelationshipService = TrainerRelationshipService();

    _searchController.addListener(_onSearchChanged);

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
    final token = await SessionService.getIdToken();

    if (token == null || token.trim().isEmpty) {
      throw const ApiException(
        message: 'Your session has expired. Please sign in again.',
        statusCode: 401,
      );
    }

    return token.trim();
  }

  Future<void> _loadEverything({bool refresh = false}) async {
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

      final items = _extractList(response, const [
        'opponents',
        'profiles',
        'items',
        'results',
      ]);

      final opponents = items
          .map(_OpponentProfile.fromJson)
          .where((opponent) => opponent.userId.isNotEmpty)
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
        _opponentsError = 'Opponents could not be loaded.';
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

      final items = _extractList(response, const [
        'trainers',
        'profiles',
        'items',
        'results',
      ]);

      final trainers = items
          .map(_TrainerProfile.fromJson)
          .where((trainer) => trainer.userId.isNotEmpty)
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
        _trainersError = 'Trainers could not be loaded.';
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

      final sent = _extractList(response, const [
        'sent',
        'sentRequests',
        'outgoing',
        'outgoingRequests',
      ]);

      final pendingIds = <String>{};
      final acceptedIds = <String>{};

      for (final request in sent) {
        final defender = _mapValue(request['defender']);

        final opponentId = _stringValue(
          request['defenderUserId'] ?? defender['userId'],
        );

        if (opponentId.isEmpty) {
          continue;
        }

        final status = _stringValue(
          request['status'],
          fallback: 'PENDING',
        ).toUpperCase();

        if (<String>{
          'PENDING',
          'PENDING_TRAINER_APPROVAL',
          'TRAINER_CHANGES_REQUESTED',
        }.contains(status)) {
          pendingIds.add(opponentId);
        } else if (status == 'MATCH_READY') {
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

  Future<void> _loadTrainerRelationshipStatuses() async {
    try {
      final response = await _trainerRelationshipService.getMyRelationships();

      final pendingIds = response.outgoingRequests
          .map((relationship) => relationship.trainerUserId)
          .where((id) => id.isNotEmpty)
          .toSet();

      final connectedIds = response.acceptedRelationships
          .map((relationship) => relationship.trainerUserId)
          .where((id) => id.isNotEmpty)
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
    final containers = <Map<String, dynamic>>[response];

    final data = response['data'];

    if (data is Map) {
      containers.add(Map<String, dynamic>.from(data));
    }

    for (final container in containers) {
      for (final key in keys) {
        final value = container[key];

        if (value is List) {
          return value
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList();
        }
      }
    }

    return const <Map<String, dynamic>>[];
  }

  Future<void> _requestMatch(_OpponentProfile opponent) async {
    if (_requestingOpponentId != null) {
      return;
    }

    final state = _opponentRequestState(opponent.userId);

    if (state == _OpponentRequestState.pending) {
      _showMessage('A pending request already exists.');
      return;
    }

    if (state == _OpponentRequestState.accepted) {
      _showMessage('You already matched with this boxer.');
      return;
    }

    final proposal = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => _CreateMatchProposalScreen(
          opponentName: opponent.displayName,
          isRecommended: opponent.isRecommended,
          suggestedPrice: opponent.sparringPrice,
          suggestedCurrency: opponent.sparringCurrency,
          suggestedRounds: opponent.sparringRoundsIncluded,
        ),
      ),
    );

    if (proposal == null || !mounted) {
      return;
    }

    setState(() {
      _requestingOpponentId = opponent.userId;
    });

    try {
      final token = await _requireIdToken();

      await _apiClient.post(
        ApiEndpoints.matchRequests,
        accessToken: token,
        body: <String, dynamic>{'opponentUserId': opponent.userId, ...proposal},
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _pendingOpponentIds = {..._pendingOpponentIds, opponent.userId};
      });

      _showMessage('Match request sent successfully.');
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

      _showMessage('The match request could not be sent.');
    } finally {
      if (mounted) {
        setState(() {
          _requestingOpponentId = null;
        });
      }
    }
  }

  Future<void> _requestTrainer(_TrainerProfile trainer) async {
    if (_requestingTrainerId != null) {
      return;
    }

    if (_connectedTrainerIds.isNotEmpty) {
      _showMessage('You are already connected to a trainer.');
      return;
    }

    if (_pendingTrainerIds.isNotEmpty) {
      _showMessage('You already have a pending trainer request.');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.background,
          surfaceTintColor: Colors.transparent,
          title: const BrioText('Request this trainer?'),
          content: BrioText(
            tr(
              'Send a coaching request to ${trainer.displayName}?',
              '¿Enviar una solicitud de entrenamiento a ${trainer.displayName}?',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const BrioText('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              child: const BrioText('Send request'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() {
      _requestingTrainerId = trainer.userId;
    });

    try {
      final relationship = await _trainerRelationshipService.requestTrainer(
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

      _showMessage('Trainer request sent successfully.');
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

      _showMessage('The trainer request could not be sent.');
    } finally {
      if (mounted) {
        setState(() {
          _requestingTrainerId = null;
        });
      }
    }
  }

  void _requestPaidSparring(_OpponentProfile opponent) {
    AppSnackbar.info(
      context,
      title: 'Paid sparring',
      message: tr(
        'Sparring requests are the next step to connect. This offer is ${opponent.sparringPriceLabel}${opponent.sparringRoundsIncluded > 0 ? ' for ${opponent.sparringRoundsIncluded} rounds' : ''}.',
        'Las solicitudes de sparring son el siguiente paso para conectar. Esta oferta es de ${opponent.sparringPriceLabel}${opponent.sparringRoundsIncluded > 0 ? ' por ${opponent.sparringRoundsIncluded} rounds' : ''}.',
      ),
    );
  }

  void _showOpponentProfile(_OpponentProfile opponent) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      builder: (sheetContext) {
        return _OpponentProfileSheet(
          opponent: opponent,
          state: _opponentRequestState(opponent.userId),
          isRequesting: _requestingOpponentId == opponent.userId,
          onRequestMatch: () {
            Navigator.of(sheetContext).pop();

            _requestMatch(opponent);
          },
          onRequestSparring: () {
            Navigator.of(sheetContext).pop();

            _requestPaidSparring(opponent);
          },
        );
      },
    );
  }

  void _showTrainerProfile(_TrainerProfile trainer) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      builder: (sheetContext) {
        return _TrainerProfileSheet(
          trainer: trainer,
          state: _trainerRequestState(trainer.userId),
          isRequesting: _requestingTrainerId == trainer.userId,
          onRequest: () {
            Navigator.of(sheetContext).pop();

            _requestTrainer(trainer);
          },
        );
      },
    );
  }

  _OpponentRequestState _opponentRequestState(String userId) {
    if (_acceptedOpponentIds.contains(userId)) {
      return _OpponentRequestState.accepted;
    }

    if (_pendingOpponentIds.contains(userId)) {
      return _OpponentRequestState.pending;
    }

    return _OpponentRequestState.available;
  }

  _TrainerRequestState _trainerRequestState(String userId) {
    if (_connectedTrainerIds.contains(userId)) {
      return _TrainerRequestState.connected;
    }

    if (_pendingTrainerIds.contains(userId)) {
      return _TrainerRequestState.pending;
    }

    return _TrainerRequestState.available;
  }

  List<_OpponentProfile> get _visibleOpponents {
    final query = _searchController.text.trim().toLowerCase();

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
    final query = _searchController.text.trim().toLowerCase();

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
        .where((opponent) => opponent.isRecommended)
        .toList();
  }

  List<_OpponentProfile> get _others {
    return _visibleOpponents
        .where((opponent) => !opponent.isRecommended)
        .toList();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: BrioText(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _ExploreHeader(
          searchController: _searchController,
          tabController: _tabController,
          isRefreshing: _isRefreshing,
          onRefresh: () {
            _loadEverything(refresh: true);
          },
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [_buildOpponentsTab(), _buildTrainersTab()],
          ),
        ),
      ],
    );
  }

  Widget _buildOpponentsTab() {
    if (_isLoadingOpponents) {
      return const _LoadingState();
    }

    if (_opponentsError != null && _opponents.isEmpty) {
      return _ErrorState(message: _opponentsError!, onRetry: _loadOpponents);
    }

    if (_opponents.isEmpty) {
      return _EmptyState(
        icon: Icons.sports_mma_outlined,
        title: 'No boxers available',
        description: 'Active boxer profiles will appear here.',
        onRefresh: () {
          return _loadEverything(refresh: true);
        },
      );
    }

    if (_visibleOpponents.isEmpty) {
      return const _NoSearchResults(subject: 'boxers');
    }

    final recommended = _recommended;
    final others = _others;

    return RefreshIndicator(
      onRefresh: () {
        return _loadEverything(refresh: true);
      },
      color: AppColors.primary,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 34),
        children: [
          if (recommended.isNotEmpty) ...[
            _SectionHeader(
              title: 'Recommended for you',
              subtitle: tr(
                '${recommended.length} strong ${recommended.length == 1 ? 'match' : 'matches'}',
                '${recommended.length} ${recommended.length == 1 ? 'opción muy compatible' : 'opciones muy compatibles'}',
              ),
            ),
            const SizedBox(height: 12),
            for (var index = 0; index < recommended.length; index++) ...[
              _OpponentCard(
                opponent: recommended[index],
                state: _opponentRequestState(recommended[index].userId),
                isRequesting:
                    _requestingOpponentId == recommended[index].userId,
                onViewProfile: () {
                  _showOpponentProfile(recommended[index]);
                },
                onRequestMatch: () {
                  _requestMatch(recommended[index]);
                },
                onRequestSparring: () {
                  _requestPaidSparring(recommended[index]);
                },
              ),
              if (index < recommended.length - 1) const SizedBox(height: 12),
            ],
          ],
          if (recommended.isNotEmpty && others.isNotEmpty)
            const SizedBox(height: 28),
          if (others.isNotEmpty) ...[
            _SectionHeader(
              title: 'Other boxers',
              subtitle: tr(
                '${others.length} more ${others.length == 1 ? 'profile' : 'profiles'}',
                '${others.length} ${others.length == 1 ? 'perfil más' : 'perfiles más'}',
              ),
            ),
            const SizedBox(height: 12),
            for (var index = 0; index < others.length; index++) ...[
              _OpponentCard(
                opponent: others[index],
                state: _opponentRequestState(others[index].userId),
                isRequesting: _requestingOpponentId == others[index].userId,
                onViewProfile: () {
                  _showOpponentProfile(others[index]);
                },
                onRequestMatch: () {
                  _requestMatch(others[index]);
                },
                onRequestSparring: () {
                  _requestPaidSparring(others[index]);
                },
              ),
              if (index < others.length - 1) const SizedBox(height: 12),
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

    if (_trainersError != null && _trainers.isEmpty) {
      return _ErrorState(message: _trainersError!, onRetry: _loadTrainers);
    }

    if (_trainers.isEmpty) {
      return _EmptyState(
        icon: Icons.fitness_center_rounded,
        title: 'No trainers available',
        description: 'Active trainers will appear here.',
        onRefresh: () {
          return _loadEverything(refresh: true);
        },
      );
    }

    final trainers = _visibleTrainers;

    if (trainers.isEmpty) {
      return const _NoSearchResults(subject: 'trainers');
    }

    return RefreshIndicator(
      onRefresh: () {
        return _loadEverything(refresh: true);
      },
      color: AppColors.primary,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 34),
        itemCount: trainers.length,
        separatorBuilder: (_, __) {
          return const SizedBox(height: 12);
        },
        itemBuilder: (context, index) {
          final trainer = trainers[index];

          return _TrainerCard(
            trainer: trainer,
            state: _trainerRequestState(trainer.userId),
            isRequesting: _requestingTrainerId == trainer.userId,
            onViewProfile: () {
              _showTrainerProfile(trainer);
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

  final TextEditingController searchController;

  final TabController tabController;
  final bool isRefreshing;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;

    final horizontalPadding = width < 370 ? 14.0 : 20.0;

    return Container(
      padding: EdgeInsets.fromLTRB(horizontalPadding, 14, horizontalPadding, 0),
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: BrioText(
                  'Explore',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.4,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              IconButton(
                onPressed: isRefreshing ? null : onRefresh,
                icon: isRefreshing
                    ? const SizedBox(
                        width: 19,
                        height: 19,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.primary,
                        ),
                      )
                    : const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: searchController,
            decoration: InputDecoration(
              hintText: translateUi('Search name, gym or location'),
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 14),
          TabBar(
            controller: tabController,
            labelColor: AppColors.textPrimary,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.brandGold,
            indicatorWeight: 2,
            indicatorSize: TabBarIndicatorSize.label,
            dividerColor: Colors.transparent,
            tabs: [
              Tab(text: tr('Boxers', 'Boxeadores')),
              Tab(text: tr('Trainers', 'Entrenadores')),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: BrioText(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontSize: 16),
          ),
        ),
        Flexible(
          child: BrioText(
            subtitle,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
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
    required this.onRequestMatch,
    required this.onRequestSparring,
  });

  final _OpponentProfile opponent;
  final _OpponentRequestState state;
  final bool isRequesting;

  final VoidCallback onViewProfile;
  final VoidCallback onRequestMatch;
  final VoidCallback onRequestSparring;

  @override
  Widget build(BuildContext context) {
    final details = <String>[
      opponent.weightClass,
      opponent.boxingLevel,
      opponent.record,
    ].where((value) => value.isNotEmpty).join(' • ');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _NetworkAvatar(
                imageUrl: opponent.profilePhotoUrl,
                initials: opponent.initials,
                size: 52,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: BrioText(
                            opponent.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        _CompatibilityBadge(
                          score: opponent.compatibilityScore,
                          level: opponent.recommendationLevel,
                        ),
                      ],
                    ),
                    if (opponent.fullName.isNotEmpty &&
                        opponent.fullName != opponent.displayName) ...[
                      const SizedBox(height: 4),
                      BrioText(
                        opponent.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                    if (details.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      BrioText(
                        details,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                    if (opponent.location.isNotEmpty) ...[
                      const SizedBox(height: 7),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 14,
                            color: AppColors.textMuted,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: BrioText(
                              opponent.location,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textMuted,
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

          if (opponent.hasPaidSparring) ...[
            const SizedBox(height: 14),
            _PaidSparringCompactOffer(opponent: opponent),
          ],

          if (opponent.reasons.isNotEmpty) ...[
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 7,
                runSpacing: 7,
                children: opponent.reasons
                    .take(3)
                    .map((reason) => _SmallChip(text: reason))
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
                    child: const BrioText('View profile'),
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
                    paidSparring: opponent.hasPaidSparring,
                    onPressed: opponent.hasPaidSparring
                        ? onRequestSparring
                        : onRequestMatch,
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

class _PaidSparringCompactOffer extends StatelessWidget {
  const _PaidSparringCompactOffer({required this.opponent});

  final _OpponentProfile opponent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.goldSoft,
              borderRadius: BorderRadius.circular(9),
            ),
            child: const Icon(
              Icons.sports_mma_rounded,
              size: 17,
              color: AppColors.goldDark,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const BrioText(
                  'Paid sparring available',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                BrioText(
                  '${opponent.sparringPriceLabel}'
                  '${opponent.sparringRoundsIncluded > 0 ? ' • ${opponent.sparringRoundsIncluded} rounds' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.goldDark,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: AppColors.textMuted,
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
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _NetworkAvatar(
                imageUrl: trainer.profilePhotoUrl,
                initials: trainer.initials,
                size: 62,
                goldFallback: true,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: BrioText(
                            trainer.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (trainer.isVerified)
                          const Icon(
                            Icons.verified_rounded,
                            color: AppColors.primary,
                            size: 18,
                          ),
                      ],
                    ),
                    if (trainer.gym.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      BrioText(
                        trainer.gym,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                    if (trainer.yearsExperience > 0) ...[
                      const SizedBox(height: 7),
                      BrioText(
                        tr(
                          '${trainer.yearsExperience} years experience',
                          '${trainer.yearsExperience} años de experiencia',
                        ),
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 10.8,
                        ),
                      ),
                    ],
                    if (trainer.location.isNotEmpty) ...[
                      const SizedBox(height: 7),
                      BrioText(
                        trainer.location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 10.8,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (trainer.specializations.isNotEmpty) ...[
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 7,
                runSpacing: 7,
                children: trainer.specializations
                    .take(3)
                    .map((item) => _SmallChip(text: item, gold: true))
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
                    child: const BrioText('View profile'),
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
    required this.paidSparring,
    required this.onPressed,
  });

  final _OpponentRequestState state;
  final bool isLoading;
  final bool paidSparring;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (!paidSparring && state == _OpponentRequestState.accepted) {
      return const _StateButton(text: 'Matched', success: true);
    }

    if (!paidSparring && state == _OpponentRequestState.pending) {
      return const _StateButton(text: 'Pending');
    }

    return ElevatedButton(
      onPressed: isLoading ? null : onPressed,
      child: isLoading
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.white,
              ),
            )
          : BrioText(
              paidSparring ? 'Request sparring' : 'Request match',
              style: const TextStyle(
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
    if (state == _TrainerRequestState.connected) {
      return const _StateButton(text: 'Connected', success: true);
    }

    if (state == _TrainerRequestState.pending) {
      return const _StateButton(text: 'Pending');
    }

    return ElevatedButton(
      onPressed: isLoading ? null : onPressed,
      child: isLoading
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.white,
              ),
            )
          : const BrioText('Request'),
    );
  }
}

class _StateButton extends StatelessWidget {
  const _StateButton({required this.text, this.success = false});

  final String text;
  final bool success;

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: success ? AppColors.successSoft : AppColors.goldSoft,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: success ? const Color(0xFFB9DFC9) : AppColors.goldBorder,
        ),
      ),
      child: BrioText(
        text,
        style: TextStyle(
          color: success ? AppColors.success : AppColors.goldDark,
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
    required this.onRequestMatch,
    required this.onRequestSparring,
  });

  final _OpponentProfile opponent;
  final _OpponentRequestState state;
  final bool isRequesting;
  final VoidCallback onRequestMatch;
  final VoidCallback onRequestSparring;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 30),
        child: Column(
          children: [
            const _SheetHandle(),
            const SizedBox(height: 24),
            _NetworkAvatar(
              imageUrl: opponent.profilePhotoUrl,
              initials: opponent.initials,
              size: 92,
            ),
            const SizedBox(height: 14),
            BrioText(
              opponent.displayName,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            if (opponent.fullName.isNotEmpty &&
                opponent.fullName != opponent.displayName) ...[
              const SizedBox(height: 5),
              BrioText(
                opponent.fullName,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ],
            const SizedBox(height: 12),
            _CompatibilityBadge(
              score: opponent.compatibilityScore,
              level: opponent.recommendationLevel,
            ),
            const SizedBox(height: 24),
            _InformationGroup(
              rows: [
                _InformationData('Boxing level', opponent.boxingLevel),
                _InformationData('Weight class', opponent.weightClass),
                _InformationData('Record', opponent.record),
                _InformationData('Stance', opponent.stance),
                _InformationData('Gym', opponent.gym),
                _InformationData('Location', opponent.location),
              ],
            ),

            if (opponent.hasPaidSparring) ...[
              const SizedBox(height: 24),
              _PaidSparringProfileOffer(opponent: opponent),
            ],

            if (opponent.reasons.isNotEmpty) ...[
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: BrioText(
                  'Why you match',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: 11),
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: opponent.reasons
                      .map((reason) => _SmallChip(text: reason))
                      .toList(),
                ),
              ),
            ],
            if (opponent.cautions.isNotEmpty) ...[
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: BrioText(
                  'Review before requesting',
                  style: Theme.of(context).textTheme.titleLarge,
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
                        (caution) => _SmallChip(text: caution, warning: true),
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
                paidSparring: opponent.hasPaidSparring,
                onPressed: opponent.hasPaidSparring
                    ? onRequestSparring
                    : onRequestMatch,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaidSparringProfileOffer extends StatelessWidget {
  const _PaidSparringProfileOffer({required this.opponent});

  final _OpponentProfile opponent;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 3,
              height: 17,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: BrioText(
                'Paid sparring',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontSize: 16),
              ),
            ),
          ],
        ),
        const SizedBox(height: 11),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surfaceWarm,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.goldBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.goldSoft,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.sports_mma_rounded,
                      size: 20,
                      color: AppColors.goldDark,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const BrioText(
                          'Sparring offer',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 4),
                        BrioText(
                          opponent.sparringPriceLabel,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.goldSoft,
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: const BrioText(
                      'AVAILABLE',
                      style: TextStyle(
                        color: AppColors.goldDark,
                        fontSize: 8.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                ],
              ),
              if (opponent.sparringRoundsIncluded > 0) ...[
                const SizedBox(height: 14),
                const Divider(height: 1, color: AppColors.goldBorder),
                const SizedBox(height: 13),
                Row(
                  children: [
                    const Icon(
                      Icons.repeat_rounded,
                      size: 17,
                      color: AppColors.blueDark,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: BrioText(
                        tr(
                          '${opponent.sparringRoundsIncluded} rounds included',
                          '${opponent.sparringRoundsIncluded} rounds incluidos',
                        ),
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (opponent.sparringDetails.isNotEmpty) ...[
                const SizedBox(height: 13),
                BrioText(
                  opponent.sparringDetails,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    height: 1.45,
                  ),
                ),
              ],
              const SizedBox(height: 13),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.blueSoft,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 16,
                      color: AppColors.blueDark,
                    ),
                    SizedBox(width: 7),
                    Expanded(
                      child: BrioText(
                        'Review the price, rounds and session details before requesting sparring.',
                        style: TextStyle(
                          color: AppColors.blueDark,
                          fontSize: 9.8,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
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
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 30),
        child: Column(
          children: [
            const _SheetHandle(),
            const SizedBox(height: 24),
            _NetworkAvatar(
              imageUrl: trainer.profilePhotoUrl,
              initials: trainer.initials,
              size: 92,
              goldFallback: true,
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: BrioText(
                    trainer.displayName,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
                if (trainer.isVerified) ...[
                  const SizedBox(width: 7),
                  const Icon(
                    Icons.verified_rounded,
                    color: AppColors.primary,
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
                _InformationData('Gym', trainer.gym),
                _InformationData('Location', trainer.location),
                _InformationData(
                  'Verification',
                  trainer.isVerified ? 'Verified' : 'Unverified',
                ),
              ],
            ),
            if (trainer.specializations.isNotEmpty) ...[
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: BrioText(
                  'Specializations',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: 11),
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: trainer.specializations
                      .map((item) => _SmallChip(text: item, gold: true))
                      .toList(),
                ),
              ),
            ],
            if (trainer.bio.isNotEmpty) ...[
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: BrioText(
                  'About',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: 8),
              BrioText(
                trainer.bio,
                style: const TextStyle(
                  color: AppColors.textSecondary,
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
  const _InformationGroup({required this.rows});

  final List<_InformationData> rows;

  @override
  Widget build(BuildContext context) {
    final visibleRows = rows
        .where((row) => row.value.trim().isNotEmpty)
        .toList();

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          for (var index = 0; index < visibleRows.length; index++) ...[
            _InformationRow(
              label: visibleRows[index].label,
              value: visibleRows[index].value,
            ),
            if (index < visibleRows.length - 1) const Divider(height: 1),
          ],
        ],
      ),
    );
  }
}

class _InformationData {
  const _InformationData(this.label, this.value);

  final String label;
  final String value;
}

class _InformationRow extends StatelessWidget {
  const _InformationRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => BrioInfoRow(
    label: label,
    value: value,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
  );
}

class _CompatibilityBadge extends StatelessWidget {
  const _CompatibilityBadge({required this.score, required this.level});

  final int score;
  final String level;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.successSoft,
        borderRadius: BorderRadius.circular(100),
      ),
      child: BrioText(
        tr('$score% match', '$score% compatible'),
        style: const TextStyle(
          color: AppColors.success,
          fontSize: 10.5,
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
        : AppColors.background;

    final border = warning || gold ? AppColors.goldBorder : AppColors.divider;

    final foreground = warning || gold
        ? AppColors.goldDark
        : AppColors.textSecondary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: border),
      ),
      child: BrioText(
        text,
        style: TextStyle(
          color: foreground,
          fontSize: 10.5,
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

    return _FallbackAvatar(initials: initials, size: size, gold: goldFallback);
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
        color: gold ? AppColors.goldSoft : AppColors.accentBlue,
        shape: BoxShape.circle,
      ),
      child: BrioText(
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
        borderRadius: BorderRadius.circular(100),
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
        color: AppColors.primary,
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
      color: AppColors.primary,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(28, 78, 28, 30),
        children: [
          Icon(icon, color: AppColors.goldDark, size: 42),
          const SizedBox(height: 20),
          BrioText(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          BrioText(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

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
            BrioText(message, textAlign: TextAlign.center),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: onRetry,
              child: const BrioText('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoSearchResults extends StatelessWidget {
  const _NoSearchResults({required this.subject});

  final String subject;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: BrioText(
        tr(
          'No matching $subject',
          'Sin ${translateUi(subject).toLowerCase()} compatibles',
        ),
        style: const TextStyle(
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _CreateMatchProposalScreen extends StatefulWidget {
  const _CreateMatchProposalScreen({
    required this.opponentName,
    required this.isRecommended,
    required this.suggestedPrice,
    required this.suggestedCurrency,
    required this.suggestedRounds,
  });

  final String opponentName;
  final bool isRecommended;
  final double suggestedPrice;
  final String suggestedCurrency;
  final int suggestedRounds;

  @override
  State<_CreateMatchProposalScreen> createState() =>
      _CreateMatchProposalScreenState();
}

class _CreateMatchProposalScreenState
    extends State<_CreateMatchProposalScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _dateController;
  late final TextEditingController _timeController;
  late final TextEditingController _venueController;
  late final TextEditingController _cityController;
  late final TextEditingController _stateController;
  late final TextEditingController _roundsController;
  late final TextEditingController _roundDurationController;
  late final TextEditingController _restDurationController;
  late final TextEditingController _priceController;
  late final TextEditingController _currencyController;
  late final TextEditingController _messageController;

  String _matchType = 'SPARRING';

  @override
  void initState() {
    super.initState();

    final rounds = widget.suggestedRounds > 0 ? widget.suggestedRounds : 3;

    final price = widget.suggestedPrice > 0
        ? _formatPrice(widget.suggestedPrice)
        : '0';

    _dateController = TextEditingController();
    _timeController = TextEditingController();
    _venueController = TextEditingController();
    _cityController = TextEditingController();
    _stateController = TextEditingController();
    _roundsController = TextEditingController(text: rounds.toString());
    _roundDurationController = TextEditingController(text: '180');
    _restDurationController = TextEditingController(text: '60');
    _priceController = TextEditingController(text: price);
    _currencyController = TextEditingController(
      text: widget.suggestedCurrency.trim().toUpperCase() == 'USD'
          ? 'USD'
          : 'MXN',
    );
    _messageController = TextEditingController();
  }

  @override
  void dispose() {
    _dateController.dispose();
    _timeController.dispose();
    _venueController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _roundsController.dispose();
    _roundDurationController.dispose();
    _restDurationController.dispose();
    _priceController.dispose();
    _currencyController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  String _formatPrice(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }

    return value.toStringAsFixed(2);
  }

  Future<void> _chooseDate() async {
    final now = DateTime.now();

    final selected = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 1)),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 3),
    );

    if (selected == null || !mounted) {
      return;
    }

    _dateController.text =
        '${selected.year.toString().padLeft(4, '0')}-'
        '${selected.month.toString().padLeft(2, '0')}-'
        '${selected.day.toString().padLeft(2, '0')}';
  }

  Future<void> _chooseTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 18, minute: 0),
    );

    if (selected == null || !mounted) {
      return;
    }

    _timeController.text =
        '${selected.hour.toString().padLeft(2, '0')}:'
        '${selected.minute.toString().padLeft(2, '0')}';
  }

  String? _requiredText(String? value, String label) {
    if (value == null || value.trim().isEmpty) {
      return tr('$label is required.', '${translateUi(label)} es obligatorio.');
    }

    return null;
  }

  String? _integerBetween(
    String? value,
    String label,
    int minimum,
    int maximum,
  ) {
    final parsed = int.tryParse(value?.trim() ?? '');

    if (parsed == null || parsed < minimum || parsed > maximum) {
      return tr(
        '$label must be between $minimum and $maximum.',
        '${translateUi(label)} debe estar entre $minimum y $maximum.',
      );
    }

    return null;
  }

  String? _validatePrice(String? value) {
    final parsed = double.tryParse(value?.trim() ?? '');

    if (parsed == null || parsed < 0) {
      return translateUi('Enter a valid price of 0 or more.');
    }

    return null;
  }

  void _submit() {
    FocusScope.of(context).unfocus();

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    Navigator.of(context).pop(<String, dynamic>{
      'matchType': _matchType,
      'proposedDate': _dateController.text.trim(),
      'proposedTime': _timeController.text.trim(),
      'proposedVenue': _venueController.text.trim(),
      'city': _cityController.text.trim(),
      'state': _stateController.text.trim(),
      'numberOfRounds': int.parse(_roundsController.text.trim()),
      'roundDurationSeconds': int.parse(_roundDurationController.text.trim()),
      'restDurationSeconds': int.parse(_restDurationController.text.trim()),
      'sparringPrice': double.parse(_priceController.text.trim()),
      'currency': _currencyController.text.trim().toUpperCase(),
      'message': _messageController.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: const BrioText('Create match proposal'),
      ),
      body: SafeArea(
        top: false,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
            children: [
              _ProposalIntroCard(
                opponentName: widget.opponentName,
                isRecommended: widget.isRecommended,
              ),
              const SizedBox(height: 18),
              const _ProposalSectionTitle(
                title: 'Match details',
                subtitle: 'Choose the type, date and time.',
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _matchType,
                decoration: InputDecoration(
                  labelText: translateUi('Match type'),
                  prefixIcon: Icon(Icons.sports_mma_rounded),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'SPARRING',
                    child: BrioText('Sparring'),
                  ),
                  DropdownMenuItem(
                    value: 'EXHIBITION',
                    child: BrioText('Exhibition'),
                  ),
                  DropdownMenuItem(
                    value: 'COMPETITIVE_BOUT',
                    child: BrioText('Competitive bout'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _matchType = value);
                  }
                },
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _dateController,
                      readOnly: true,
                      onTap: _chooseDate,
                      validator: (value) => _requiredText(value, 'Date'),
                      decoration: InputDecoration(
                        labelText: translateUi('Proposed date'),
                        hintText: translateUi('YYYY-MM-DD'),
                        prefixIcon: Icon(Icons.calendar_today_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _timeController,
                      readOnly: true,
                      onTap: _chooseTime,
                      validator: (value) => _requiredText(value, 'Time'),
                      decoration: InputDecoration(
                        labelText: translateUi('Proposed time'),
                        hintText: translateUi('HH:mm'),
                        prefixIcon: Icon(Icons.schedule_outlined),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              const _ProposalSectionTitle(
                title: 'Venue',
                subtitle: 'Tell both teams where to meet.',
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _venueController,
                textCapitalization: TextCapitalization.words,
                validator: (value) => _requiredText(value, 'Venue'),
                decoration: InputDecoration(
                  labelText: translateUi('Proposed venue'),
                  hintText: translateUi('Gym or venue name'),
                  prefixIcon: Icon(Icons.location_on_outlined),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _cityController,
                      textCapitalization: TextCapitalization.words,
                      validator: (value) => _requiredText(value, 'City'),
                      decoration: InputDecoration(
                        labelText: translateUi('City'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _stateController,
                      textCapitalization: TextCapitalization.words,
                      validator: (value) => _requiredText(value, 'State'),
                      decoration: InputDecoration(
                        labelText: translateUi('State'),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              const _ProposalSectionTitle(
                title: 'Rounds and timing',
                subtitle: 'Durations are entered in seconds.',
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _roundsController,
                keyboardType: TextInputType.number,
                validator: (value) => _integerBetween(value, 'Rounds', 1, 12),
                decoration: InputDecoration(
                  labelText: translateUi('Number of rounds'),
                  prefixIcon: Icon(Icons.repeat_rounded),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _roundDurationController,
                      keyboardType: TextInputType.number,
                      validator: (value) =>
                          _integerBetween(value, 'Round duration', 30, 300),
                      decoration: InputDecoration(
                        labelText: translateUi('Round seconds'),
                        hintText: translateUi('180'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _restDurationController,
                      keyboardType: TextInputType.number,
                      validator: (value) =>
                          _integerBetween(value, 'Rest duration', 0, 300),
                      decoration: InputDecoration(
                        labelText: translateUi('Rest seconds'),
                        hintText: translateUi('60'),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              const _ProposalSectionTitle(
                title: 'Price',
                subtitle: 'Use 0 when no payment is required.',
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _priceController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: _validatePrice,
                      decoration: InputDecoration(
                        labelText: translateUi('Sparring price'),
                        prefixIcon: Icon(Icons.payments_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _currencyController.text == 'USD'
                          ? 'USD'
                          : 'MXN',
                      decoration: InputDecoration(
                        labelText: translateUi('Currency'),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'MXN', child: BrioText('MXN')),
                        DropdownMenuItem(value: 'USD', child: BrioText('USD')),
                      ],
                      onChanged: (value) =>
                          _currencyController.text = value ?? 'MXN',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              const _ProposalSectionTitle(
                title: 'Message',
                subtitle: 'Add any important conditions or notes.',
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _messageController,
                minLines: 3,
                maxLines: 6,
                maxLength: 500,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: translateUi('Additional message'),
                  hintText: translateUi(
                    'Share any details the opponent and trainers should know.',
                  ),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _submit,
                  icon: const Icon(Icons.send_rounded),
                  label: const BrioOneLine('Review and send proposal'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProposalIntroCard extends StatelessWidget {
  const _ProposalIntroCard({
    required this.opponentName,
    required this.isRecommended,
  });

  final String opponentName;
  final bool isRecommended;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: isRecommended ? AppColors.primarySoft : AppColors.goldSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isRecommended ? AppColors.primary : AppColors.goldBorder,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isRecommended
                ? Icons.verified_outlined
                : Icons.info_outline_rounded,
            color: isRecommended ? AppColors.primary : AppColors.goldDark,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: BrioText(
              isRecommended
                  ? tr(
                      'Create a complete proposal for $opponentName. The opponent must accept it before trainer approval begins.',
                      'Crea una propuesta completa para $opponentName. El rival debe aceptarla antes de la aprobación de los entrenadores.',
                    )
                  : tr(
                      '$opponentName is outside your recommended criteria. Review the boxer profile and proposal carefully.',
                      '$opponentName está fuera de tus criterios recomendados. Revisa con cuidado el perfil y la propuesta.',
                    ),
              style: TextStyle(
                color: isRecommended
                    ? AppColors.textPrimary
                    : AppColors.goldDark,
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProposalSectionTitle extends StatelessWidget {
  const _ProposalSectionTitle({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BrioText(
          title,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 3),
        BrioText(
          subtitle,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11.5,
          ),
        ),
      ],
    );
  }
}

enum _OpponentRequestState { available, pending, accepted }

enum _TrainerRequestState { available, pending, connected }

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
    required this.paidSparringEnabled,
    required this.sparringPrice,
    required this.sparringCurrency,
    required this.sparringRoundsIncluded,
    required this.sparringDetails,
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

  final bool paidSparringEnabled;
  final double sparringPrice;
  final String sparringCurrency;
  final int sparringRoundsIncluded;
  final String sparringDetails;

  bool get hasPaidSparring {
    return paidSparringEnabled && sparringPrice > 0;
  }

  String get sparringPriceLabel {
    final currency = sparringCurrency.toUpperCase() == 'USD' ? 'USD' : 'MXN';

    final amount = sparringPrice == sparringPrice.roundToDouble()
        ? sparringPrice.toInt().toString()
        : sparringPrice.toStringAsFixed(2);

    return '\$$amount $currency';
  }

  String get displayName {
    if (ringName.isNotEmpty) {
      return ringName;
    }

    return fullName.isEmpty ? 'Boxer' : fullName;
  }

  String get initials {
    return _initials(displayName);
  }

  factory _OpponentProfile.fromJson(Map<String, dynamic> json) {
    final boxer = _mapValue(json['boxer'] ?? json['profile'] ?? json);

    final boxingLevel = _stringValue(
      boxer['boxingLevel'] ?? boxer['experienceLevel'],
    );

    final professional = boxingLevel.toLowerCase().contains('professional');

    final recordMap = _mapValue(
      professional ? boxer['professionalRecord'] : boxer['amateurRecord'],
    );

    final wins = _intValue(recordMap['wins'] ?? boxer['wins']);

    final losses = _intValue(recordMap['losses'] ?? boxer['losses']);

    final draws = _intValue(recordMap['draws'] ?? boxer['draws']);

    final paidSparring = _mapValue(boxer['paidSparring']);

    return _OpponentProfile(
      userId: _stringValue(boxer['userId']),
      fullName: _stringValue(boxer['fullName']),
      ringName: _stringValue(boxer['ringName']),
      weightClass: _stringValue(boxer['weightClass']),
      boxingLevel: boxingLevel,
      stance: _stringValue(boxer['stance']),
      record: '$wins-$losses-$draws',
      gym: _stringValue(boxer['gym']),
      location: _locationFromJson(boxer),
      profilePhotoUrl: _stringValue(
        boxer['profilePhotoUrl'] ?? boxer['profileImageUrl'],
      ),
      compatibilityScore: _intValue(json['compatibilityScore']),
      recommendationLevel: _stringValue(
        json['recommendationLevel'],
        fallback: 'LOW',
      ).toUpperCase(),
      isRecommended: _boolValue(json['isRecommended']),
      reasons: _stringList(json['reasons']),
      cautions: _stringList(json['cautions']),
      paidSparringEnabled: _boolValue(paidSparring['enabled']),
      sparringPrice: _doubleValue(paidSparring['price']),
      sparringCurrency: _stringValue(paidSparring['currency'], fallback: 'MXN'),
      sparringRoundsIncluded: _intValue(paidSparring['roundsIncluded']),
      sparringDetails: _stringValue(paidSparring['details']),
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
    return fullName.isEmpty ? 'Trainer' : fullName;
  }

  String get location {
    return <String>[
      city,
      state,
      country,
    ].where((value) => value.isNotEmpty).join(', ');
  }

  String get initials {
    return _initials(displayName);
  }

  bool get isVerified {
    return verificationStatus.toUpperCase() == 'VERIFIED';
  }

  factory _TrainerProfile.fromJson(Map<String, dynamic> json) {
    return _TrainerProfile(
      userId: _stringValue(json['userId']),
      fullName: _stringValue(json['fullName']),
      bio: _stringValue(json['bio']),
      gym: _stringValue(json['gym']),
      city: _stringValue(json['city']),
      state: _stringValue(json['state']),
      country: _stringValue(json['country']),
      yearsExperience: _intValue(json['yearsExperience']),
      specializations: _stringList(json['specializations']),
      profilePhotoUrl: _stringValue(json['profilePhotoUrl']),
      verificationStatus: _stringValue(
        json['verificationStatus'],
        fallback: 'UNVERIFIED',
      ),
    );
  }
}

Map<String, dynamic> _mapValue(dynamic value) {
  if (value is Map<String, dynamic>) {
    return value;
  }

  if (value is Map) {
    return Map<String, dynamic>.from(value);
  }

  return <String, dynamic>{};
}

String _stringValue(dynamic value, {String fallback = ''}) {
  final parsed = value?.toString().trim() ?? '';

  return parsed.isEmpty ? fallback : parsed;
}

int _intValue(dynamic value) {
  if (value is int) {
    return value;
  }

  if (value is num) {
    return value.round();
  }

  return int.tryParse(value?.toString().trim() ?? '') ?? 0;
}

double _doubleValue(dynamic value) {
  if (value is double) {
    return value;
  }

  if (value is num) {
    return value.toDouble();
  }

  return double.tryParse(value?.toString().trim() ?? '') ?? 0;
}

bool _boolValue(dynamic value) {
  if (value is bool) {
    return value;
  }

  return value?.toString().trim().toLowerCase() == 'true';
}

List<String> _stringList(dynamic value) {
  if (value is! List) {
    return const <String>[];
  }

  return value.map(_stringValue).where((value) => value.isNotEmpty).toList();
}

String _locationFromJson(Map<String, dynamic> json) {
  return <String>[
    _stringValue(json['city']),
    _stringValue(json['state']),
    _stringValue(json['country']),
  ].where((value) => value.isNotEmpty).join(', ');
}

String _initials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();

  if (parts.isEmpty) {
    return 'BR';
  }

  if (parts.length == 1) {
    return parts.first.substring(0, 1).toUpperCase();
  }

  return '${parts.first.substring(0, 1)}'
          '${parts.last.substring(0, 1)}'
      .toUpperCase();
}
