import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../trainer/widgets/approval_widgets.dart';
import 'match_request_detail_screen.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../../core/utils/brio_links.dart';

class MatchRequestsScreen extends StatefulWidget {
  const MatchRequestsScreen({super.key});

  @override
  State<MatchRequestsScreen> createState() {
    return _MatchRequestsScreenState();
  }
}

class _MatchRequestsScreenState extends State<MatchRequestsScreen> {
  late final ApiClient _apiClient;

  List<_MatchRequest> _receivedPending = const <_MatchRequest>[];

  List<_MatchRequest> _sentPending = const <_MatchRequest>[];

  List<_MatchRequest> _previous = const <_MatchRequest>[];

  bool _isLoading = true;
  bool _isRefreshing = false;

  String? _errorMessage;
  String? _updatingRequestId;

  @override
  void initState() {
    super.initState();

    _apiClient = ApiClient();
    _loadRequests();
  }

  @override
  void dispose() {
    _apiClient.close();
    super.dispose();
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

  Future<void> _loadRequests({bool refresh = false}) async {
    if (refresh && mounted) {
      setState(() {
        _isRefreshing = true;
      });
    } else if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final token = await _requireIdToken();

      final response = await _apiClient.get(
        ApiEndpoints.matchRequests,
        accessToken: token,
      );

      final received = _readRequests(response, const [
        'received',
        'receivedRequests',
        'incoming',
        'incomingRequests',
      ], direction: _RequestDirection.received);

      final sent = _readRequests(response, const [
        'sent',
        'sentRequests',
        'outgoing',
        'outgoingRequests',
      ], direction: _RequestDirection.sent);

      final receivedPending = received
          .where((request) => request.isPending)
          .toList();

      final sentPending = sent.where((request) => request.isActive).toList();

      final previous =
          <_MatchRequest>[
            ...received.where((request) => !request.isPending),
            ...sent.where((request) => !request.isActive),
          ]..sort(
            (first, second) => second.createdDate.compareTo(first.createdDate),
          );

      if (!mounted) {
        return;
      }

      setState(() {
        _receivedPending = receivedPending;

        _sentPending = sentPending;
        _previous = previous;

        _errorMessage = null;
      });
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = error.message;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = 'Match requests could not be loaded.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isRefreshing = false;
        });
      }
    }
  }

  List<_MatchRequest> _readRequests(
    Map<String, dynamic> response,
    List<String> keys, {
    required _RequestDirection direction,
  }) {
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
              .map(
                (item) => _MatchRequest.fromJson(
                  Map<String, dynamic>.from(item),
                  direction: direction,
                ),
              )
              .where((request) => request.matchRequestId.isNotEmpty)
              .toList();
        }
      }
    }

    return const <_MatchRequest>[];
  }

  Future<void> _respond({
    required _MatchRequest request,
    required bool accept,
  }) async {
    if (_updatingRequestId != null) {
      return;
    }

    // BR-UAT-V6-005: rejecting needs a reason, shared with everyone involved.
    String reason = '';
    if (!accept) {
      final typed = await askRejectionReason(
        context,
        title: tr('Reject sparring request', 'Rechazar solicitud de sparring'),
      );
      if (typed == null || typed.trim().isEmpty || !mounted) return;
      reason = typed.trim();
    }

    setState(() {
      _updatingRequestId = request.matchRequestId;
    });

    try {
      final token = await _requireIdToken();

      await _apiClient.put(
        ApiEndpoints.respondToMatchRequest,
        accessToken: token,
        body: <String, dynamic>{
          'matchRequestId': request.matchRequestId,
          'action': accept ? 'ACCEPTED' : 'DECLINED',
          if (reason.isNotEmpty) 'reason': reason,
        },
      );

      if (!mounted) {
        return;
      }

      _showMessage(
        accept
            ? tr('Match request accepted.', 'Solicitud aceptada.')
            : tr('Match request rejected.', 'Solicitud rechazada.'),
      );

      await _loadRequests(refresh: true);
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }

      _showMessage(error.message);
    } catch (_) {
      if (!mounted) {
        return;
      }

      _showMessage('The request could not be updated.');
    } finally {
      if (mounted) {
        setState(() {
          _updatingRequestId = null;
        });
      }
    }
  }

  Future<void> _openDetails(_MatchRequest request) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) {
          return MatchRequestDetailScreen(request: request.toDetailData());
        },
      ),
    );

    if (mounted) {
      await _loadRequests(refresh: true);
    }
  }

  void _showMessage(String message) {
    AppSnackbar.auto(context, message: message);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          strokeWidth: 2.3,
          color: AppColors.primary,
        ),
      );
    }

    if (_errorMessage != null &&
        _receivedPending.isEmpty &&
        _sentPending.isEmpty &&
        _previous.isEmpty) {
      return _ErrorState(message: _errorMessage!, onRetry: _loadRequests);
    }

    final hasRequests =
        _receivedPending.isNotEmpty ||
        _sentPending.isNotEmpty ||
        _previous.isNotEmpty;

    return RefreshIndicator(
      onRefresh: () {
        return _loadRequests(refresh: true);
      },
      color: AppColors.primary,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 34),
        children: [
          if (_isRefreshing)
            const Align(
              alignment: Alignment.centerRight,
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              ),
            ),
          if (!hasRequests)
            const _EmptyRequestsState()
          else ...[
            if (_receivedPending.isNotEmpty) ...[
              _SectionTitle(title: 'Received', count: _receivedPending.length),
              const SizedBox(height: 12),
              ..._receivedPending.map(
                (request) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _MatchRequestCard(
                    request: request,
                    showActions: true,
                    isUpdating: _updatingRequestId == request.matchRequestId,
                    onTap: () {
                      _openDetails(request);
                    },
                    onAccept: () {
                      _respond(request: request, accept: true);
                    },
                    onDecline: () {
                      _respond(request: request, accept: false);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
            if (_sentPending.isNotEmpty) ...[
              _SectionTitle(title: 'Sent', count: _sentPending.length),
              const SizedBox(height: 12),
              ..._sentPending.map(
                (request) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _MatchRequestCard(
                    request: request,
                    showActions: false,
                    isUpdating: false,
                    onTap: () {
                      _openDetails(request);
                    },
                    onAccept: null,
                    onDecline: null,
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
            if (_previous.isNotEmpty) ...[
              _SectionTitle(title: 'Previous', count: _previous.length),
              const SizedBox(height: 12),
              ..._previous.map(
                (request) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _MatchRequestCard(
                    request: request,
                    showActions: false,
                    isUpdating: false,
                    onTap: () {
                      _openDetails(request);
                    },
                    onAccept: null,
                    onDecline: null,
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _MatchRequestCard extends StatelessWidget {
  const _MatchRequestCard({
    required this.request,
    required this.showActions,
    required this.isUpdating,
    required this.onTap,
    required this.onAccept,
    required this.onDecline,
  });

  final _MatchRequest request;
  final bool showActions;
  final bool isUpdating;

  final VoidCallback onTap;
  final VoidCallback? onAccept;
  final VoidCallback? onDecline;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: request.isAccepted
                  ? const Color(0xFFCFE3D7)
                  : AppColors.divider,
            ),
          ),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // BR-UAT-V9-001: photo and name open the other boxer's
                  // profile; the rest of the card opens the request.
                  Semantics(
                    button: true,
                    label: tr('View profile', 'Ver perfil'),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => openBrioUser(context, request.otherBoxer.userId),
                      child: _RequestAvatar(request: request),
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(6),
                                  onTap: () => openBrioUser(context, request.otherBoxer.userId),
                                  child: Text(
                                    request.displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      decoration: TextDecoration.underline,
                                      decorationColor: AppColors.border,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            _StatusBadge(status: request.status),
                          ],
                        ),
                        if (request.fullName.isNotEmpty &&
                            request.fullName != request.displayName) ...[
                          const SizedBox(height: 4),
                          BrioText(
                            request.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                        if (request.details.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          BrioText(
                            request.details,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                        SparringAffiliation(
                          gym: request.otherBoxer.affiliatedGym,
                          trainer: request.otherBoxer.affiliatedTrainer,
                          topSpacing: 7,
                        ),
                        if (request.location.isNotEmpty) ...[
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
                                  request.location,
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
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textMuted,
                    size: 21,
                  ),
                ],
              ),
              if (request.proposalSummary.isNotEmpty) ...[
                const SizedBox(height: 15),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.calendar_month_outlined,
                        size: 17,
                        color: AppColors.goldDark,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: BrioText(
                          request.proposalSummary,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.goldDark,
                            fontSize: 11.5,
                            height: 1.4,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (request.message.isNotEmpty) ...[
                const SizedBox(height: 15),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: BrioText(
                    request.message,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
              if (showActions) ...[
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 15),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 43,
                        child: OutlinedButton(
                          onPressed: isUpdating ? null : onDecline,
                          child: const BrioText('Decline'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 43,
                        child: ElevatedButton(
                          onPressed: isUpdating ? null : onAccept,
                          child: isUpdating
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.white,
                                  ),
                                )
                              : const BrioText('Accept'),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RequestAvatar extends StatelessWidget {
  const _RequestAvatar({required this.request});

  final _MatchRequest request;

  @override
  Widget build(BuildContext context) {
    if (request.profilePhotoUrl.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          request.profilePhotoUrl,
          width: 48,
          height: 48,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) {
            return _InitialsAvatar(initials: request.initials);
          },
        ),
      );
    }

    return _InitialsAvatar(initials: request.initials);
  }
}

class _InitialsAvatar extends StatelessWidget {
  const _InitialsAvatar({required this.initials});

  final String initials;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AppColors.accentBlue,
        shape: BoxShape.circle,
      ),
      child: BrioText(
        initials,
        style: const TextStyle(
          color: AppColors.primary,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final normalized = status.toUpperCase();

    final Color background;
    final Color foreground;
    final String label;

    if (normalized == 'MATCH_READY') {
      background = const Color(0xFFE1F3E8);

      foreground = const Color(0xFF276B45);

      label = tr('Confirmed', 'Confirmado');
    } else if (normalized == 'DECLINED' ||
        normalized == 'TRAINER_DECLINED' ||
        normalized == 'CANCELLED') {
      background = const Color(0xFFF0F0F2);

      foreground = AppColors.textSecondary;

      label = normalized == 'CANCELLED'
          ? tr('Withdrawn', 'Retirado')
          : tr('Rejected', 'Rechazado');
    } else if (normalized == 'PENDING_TRAINER_APPROVAL') {
      background = AppColors.goldSoft;
      foreground = AppColors.goldDark;
      label = tr('Pending trainer approval', 'Pendiente de aprobación del entrenador');
    } else if (normalized == 'TRAINER_CHANGES_REQUESTED') {
      background = AppColors.goldSoft;
      foreground = AppColors.goldDark;
      label = 'Changes requested';
    } else {
      background = AppColors.goldSoft;

      foreground = AppColors.goldDark;

      label = normalized == 'PENDING'
          ? tr('Pending opponent acceptance', 'Pendiente de aceptación del oponente')
          : _friendlyStatus(normalized);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(100),
      ),
      child: BrioText(
        label,
        style: TextStyle(
          color: foreground,
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: BrioText(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontSize: 16),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius: BorderRadius.circular(99),
          ),
          child: BrioText(
            '$count',
            style: const TextStyle(
              color: AppColors.primary,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyRequestsState extends StatelessWidget {
  const _EmptyRequestsState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 70),
      child: Column(
        children: [
          const Icon(
            Icons.sports_mma_outlined,
            color: AppColors.goldDark,
            size: 44,
          ),
          const SizedBox(height: 18),
          BrioText(
            'No match requests',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          const BrioText(
            'Your sent and received requests will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary),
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
            const SizedBox(height: 15),
            BrioText(message, textAlign: TextAlign.center),
            const SizedBox(height: 20),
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

enum _RequestDirection { received, sent }

class _MatchRequest {
  const _MatchRequest({
    required this.matchRequestId,
    required this.status,
    required this.direction,
    required this.challenger,
    required this.defender,
    required this.message,
    required this.createdAt,
    required this.respondedAt,
    required this.matchType,
    required this.proposedDate,
    required this.proposedTime,
    required this.proposedVenue,
    required this.city,
    required this.state,
    required this.numberOfRounds,
    required this.roundDurationSeconds,
    required this.restDurationSeconds,
    required this.sparringPrice,
    required this.currency,
    required this.trainerApprovals,
    this.opponentAcceptance = '',
    this.rejectionReason = '',
  });

  final String opponentAcceptance;
  final String rejectionReason;

  final String matchRequestId;
  final String status;
  final _RequestDirection direction;

  final _BoxerSnapshot challenger;
  final _BoxerSnapshot defender;

  final String message;
  final String createdAt;
  final String respondedAt;

  final String matchType;
  final String proposedDate;
  final String proposedTime;
  final String proposedVenue;
  final String city;
  final String state;
  final int numberOfRounds;
  final int roundDurationSeconds;
  final int restDurationSeconds;
  final double sparringPrice;
  final String currency;
  final List<_TrainerApprovalSnapshot> trainerApprovals;

  bool get isPending {
    return status == 'PENDING';
  }

  bool get isAccepted {
    return status == 'MATCH_READY';
  }

  bool get isActive {
    return <String>{
      'PENDING',
      'PENDING_TRAINER_APPROVAL',
      'TRAINER_CHANGES_REQUESTED',
    }.contains(status);
  }

  _BoxerSnapshot get otherBoxer {
    return direction == _RequestDirection.received ? challenger : defender;
  }

  String get displayName {
    return otherBoxer.displayName;
  }

  String get fullName {
    return otherBoxer.fullName;
  }

  String get profilePhotoUrl {
    return otherBoxer.profilePhotoUrl;
  }

  String get location {
    return otherBoxer.location;
  }

  String get details {
    return <String>[
      otherBoxer.weightClass,
      otherBoxer.boxingLevel,
      otherBoxer.record,
    ].where((value) => value.isNotEmpty).join(' • ');
  }

  String get initials {
    return otherBoxer.initials;
  }

  String get proposalSummary {
    final schedule = <String>[
      proposedDate,
      proposedTime,
    ].where((value) => value.isNotEmpty).join(' • ');

    return <String>[
      _friendlyStatus(matchType),
      schedule,
      proposedVenue,
      if (numberOfRounds > 0) '$numberOfRounds rounds',
    ].where((value) => value.isNotEmpty).join(' • ');
  }

  DateTime get createdDate {
    return DateTime.tryParse(createdAt) ??
        DateTime.fromMillisecondsSinceEpoch(0);
  }

  MatchRequestDetailData toDetailData() {
    return MatchRequestDetailData(
      matchRequestId: matchRequestId,
      status: status,
      direction: direction == _RequestDirection.received ? 'RECEIVED' : 'SENT',
      challenger: challenger.toDetailData(),
      defender: defender.toDetailData(),
      message: message,
      createdAt: createdAt,
      respondedAt: respondedAt,
      matchType: matchType,
      proposedDate: proposedDate,
      proposedTime: proposedTime,
      proposedVenue: proposedVenue,
      city: city,
      state: state,
      numberOfRounds: numberOfRounds,
      roundDurationSeconds: roundDurationSeconds,
      restDurationSeconds: restDurationSeconds,
      sparringPrice: sparringPrice,
      currency: currency,
      trainerApprovals: trainerApprovals
          .map((approval) => approval.toDetailData())
          .toList(),
      opponentAcceptance: opponentAcceptance,
      rejectionReason: rejectionReason,
    );
  }

  factory _MatchRequest.fromJson(
    Map<String, dynamic> json, {
    required _RequestDirection direction,
  }) {
    return _MatchRequest(
      matchRequestId: _stringValue(json['matchRequestId'] ?? json['id']),
      status: _stringValue(json['status'], fallback: 'PENDING').toUpperCase(),
      direction: direction,
      challenger: _BoxerSnapshot.fromJson(_mapValue(json['challenger'])),
      defender: _BoxerSnapshot.fromJson(_mapValue(json['defender'])),
      message: _stringValue(json['message']),
      createdAt: _stringValue(json['createdAt']),
      respondedAt: _stringValue(json['respondedAt']),
      matchType: _stringValue(json['matchType']),
      proposedDate: _stringValue(json['proposedDate']),
      proposedTime: _stringValue(json['proposedTime']),
      proposedVenue: _stringValue(json['proposedVenue']),
      city: _stringValue(json['city']),
      state: _stringValue(json['state']),
      numberOfRounds: _intValue(json['numberOfRounds']),
      roundDurationSeconds: _intValue(json['roundDurationSeconds']),
      restDurationSeconds: _intValue(json['restDurationSeconds']),
      sparringPrice: _doubleValue(json['sparringPrice']),
      currency: _stringValue(json['currency'], fallback: 'MXN').toUpperCase(),
      trainerApprovals: _trainerApprovalList(json['trainerApprovals']),
      opponentAcceptance: _stringValue(json['opponentAcceptance']).toUpperCase(),
      rejectionReason: _stringValue(json['rejectionReason']),
    );
  }
}

class _TrainerApprovalSnapshot {
  const _TrainerApprovalSnapshot({
    required this.trainerUserId,
    required this.boxerUserId,
    required this.boxerSide,
    required this.status,
    required this.responseMessage,
    required this.respondedAt,
  });

  final String trainerUserId;
  final String boxerUserId;
  final String boxerSide;
  final String status;
  final String responseMessage;
  final String respondedAt;

  MatchTrainerApprovalData toDetailData() {
    return MatchTrainerApprovalData(
      trainerUserId: trainerUserId,
      boxerUserId: boxerUserId,
      boxerSide: boxerSide,
      status: status,
      responseMessage: responseMessage,
      respondedAt: respondedAt,
    );
  }

  factory _TrainerApprovalSnapshot.fromJson(Map<String, dynamic> json) {
    return _TrainerApprovalSnapshot(
      trainerUserId: _stringValue(json['trainerUserId']),
      boxerUserId: _stringValue(json['boxerUserId']),
      boxerSide: _stringValue(json['boxerSide']),
      status: _stringValue(json['status'], fallback: 'PENDING').toUpperCase(),
      responseMessage: _stringValue(
        json['responseMessage'] ??
            _mapValue(json['suggestedChanges'])['message'],
      ),
      respondedAt: _stringValue(json['respondedAt']),
    );
  }
}

List<_TrainerApprovalSnapshot> _trainerApprovalList(dynamic value) {
  if (value is! List) {
    return const <_TrainerApprovalSnapshot>[];
  }

  return value
      .whereType<Map>()
      .map(
        (item) =>
            _TrainerApprovalSnapshot.fromJson(Map<String, dynamic>.from(item)),
      )
      .toList();
}

class _BoxerSnapshot {
  const _BoxerSnapshot({
    required this.userId,
    required this.fullName,
    required this.ringName,
    required this.age,
    required this.ageDivision,
    required this.weight,
    required this.weightClass,
    required this.boxingLevel,
    required this.gym,
    required this.city,
    required this.state,
    required this.country,
    required this.profilePhotoUrl,
    required this.fights,
    required this.wins,
    required this.losses,
    required this.draws,
    required this.kos,
    this.affiliatedGym = '',
    this.affiliatedTrainer = '',
  });

  final String userId;
  final String fullName;
  final String ringName;

  /// BR-UAT-V9-002: confirmed Gym / Trainer from the server ('' if none).
  final String affiliatedGym;
  final String affiliatedTrainer;

  final int age;
  final String ageDivision;

  final double weight;
  final String weightClass;
  final String boxingLevel;

  final String gym;
  final String city;
  final String state;
  final String country;

  final String profilePhotoUrl;

  final int fights;
  final int wins;
  final int losses;
  final int draws;
  final int kos;

  String get displayName {
    if (ringName.isNotEmpty) {
      return ringName;
    }

    if (fullName.isNotEmpty) {
      return fullName;
    }

    return 'Boxer';
  }

  String get location {
    return <String>[
      city,
      state,
      country,
    ].where((value) => value.isNotEmpty).join(', ');
  }

  String get record {
    return '$wins-$losses-$draws';
  }

  String get initials {
    final parts = displayName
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

  MatchRequestBoxerData toDetailData() {
    return MatchRequestBoxerData(
      userId: userId,
      fullName: fullName,
      ringName: ringName,
      age: age,
      ageDivision: ageDivision,
      weight: weight,
      weightClass: weightClass,
      boxingLevel: boxingLevel,
      gym: gym,
      city: city,
      state: state,
      country: country,
      profilePhotoUrl: profilePhotoUrl,
      fights: fights,
      wins: wins,
      losses: losses,
      draws: draws,
      kos: kos,
      affiliatedGym: affiliatedGym,
      affiliatedTrainer: affiliatedTrainer,
    );
  }

  factory _BoxerSnapshot.fromJson(Map<String, dynamic> json) {
    final record = _mapValue(json['record']);
    final affiliation = _mapValue(json['affiliation']);
    final confirmed = affiliation['confirmed'] == true;

    return _BoxerSnapshot(
      userId: _stringValue(json['userId']),
      fullName: _stringValue(json['fullName']),
      ringName: _stringValue(json['ringName']),
      age: _intValue(json['age']),
      ageDivision: _stringValue(json['ageDivision']),
      weight: _doubleValue(json['weight']),
      weightClass: _stringValue(json['weightClass']),
      boxingLevel: _stringValue(json['boxingLevel']),
      gym: _stringValue(json['gym']),
      city: _stringValue(json['city']),
      state: _stringValue(json['state']),
      country: _stringValue(json['country']),
      profilePhotoUrl: _stringValue(json['profilePhotoUrl']),
      fights: _intValue(record['fights']),
      wins: _intValue(record['wins']),
      losses: _intValue(record['losses']),
      draws: _intValue(record['draws']),
      kos: _intValue(record['kos']),
      affiliatedGym: confirmed ? _stringValue(affiliation['gymName']) : '',
      affiliatedTrainer: confirmed ? _stringValue(affiliation['trainerName']) : '',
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
  final result = value?.toString().trim() ?? '';

  return result.isEmpty ? fallback : result;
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

  final parsed = value?.toString().replaceAll(RegExp(r'[^0-9.-]'), '').trim();

  return double.tryParse(parsed ?? '') ?? 0;
}

String _friendlyStatus(String value) {
  final normalized = value.trim().replaceAll('_', ' ').toLowerCase();

  if (normalized.isEmpty) {
    return '';
  }

  return normalized
      .split(RegExp(r'\s+'))
      .map(
        (word) => word.isEmpty
            ? word
            : '${word[0].toUpperCase()}${word.substring(1)}',
      )
      .join(' ');
}
