import '../../../core/ui/brio_ui.dart';
import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../trainer/models/trainer_registration_approval.dart'
    show decisionLabel;
import '../../trainer/widgets/approval_widgets.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../../core/utils/brio_links.dart';

class MatchRequestDetailData {
  const MatchRequestDetailData({
    required this.matchRequestId,
    required this.status,
    required this.direction,
    required this.challenger,
    required this.defender,
    required this.message,
    required this.createdAt,
    this.respondedAt = '',
    this.matchType = '',
    this.proposedDate = '',
    this.proposedTime = '',
    this.proposedVenue = '',
    this.city = '',
    this.state = '',
    this.numberOfRounds = 0,
    this.roundDurationSeconds = 0,
    this.restDurationSeconds = 0,
    this.sparringPrice = 0,
    this.currency = '',
    this.trainerApprovals = const [],
    this.opponentAcceptance = '',
    this.rejectionReason = '',
  });

  // BR-UAT-V6-005
  final String opponentAcceptance;
  final String rejectionReason;

  final String matchRequestId;
  final String status;
  final String direction;

  final MatchRequestBoxerData challenger;
  final MatchRequestBoxerData defender;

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
  final List<MatchTrainerApprovalData> trainerApprovals;

  bool get isReceived {
    return direction.toUpperCase() == 'RECEIVED';
  }

  bool get isPending {
    return status.toUpperCase() == 'PENDING';
  }

  bool get hasProposal {
    return matchType.isNotEmpty ||
        proposedDate.isNotEmpty ||
        proposedVenue.isNotEmpty ||
        numberOfRounds > 0;
  }

  MatchRequestBoxerData get currentUserSide {
    return isReceived ? defender : challenger;
  }

  MatchRequestBoxerData get otherBoxer {
    return isReceived ? challenger : defender;
  }

  /// BR-UAT-V8-003: a confirmed session whose date has passed (or that has
  /// no date) counts as completed.
  bool get isCompleted {
    final s = status.toUpperCase();
    if (s == 'COMPLETED') return true;
    if (s != 'MATCH_READY') return false;
    final date = DateTime.tryParse(proposedDate.trim());
    if (date == null) return proposedDate.trim().isEmpty;
    final today = DateUtils.dateOnly(DateTime.now());
    return DateUtils.dateOnly(date).isBefore(today);
  }

  /// BR-UAT-V8-003: who may send a new request from this record.
  /// Rejected / withdrawn: the boxer who sent it. Completed: either boxer.
  bool get canSendNewRequest {
    final s = status.toUpperCase();
    if (s == 'DECLINED' || s == 'TRAINER_DECLINED' || s == 'CANCELLED') {
      return !isReceived;
    }
    return isCompleted;
  }
}

class MatchTrainerApprovalData {
  const MatchTrainerApprovalData({
    required this.trainerUserId,
    required this.boxerUserId,
    required this.boxerSide,
    required this.status,
    this.responseMessage = '',
    this.respondedAt = '',
  });

  final String trainerUserId;
  final String boxerUserId;
  final String boxerSide;
  final String status;
  final String responseMessage;
  final String respondedAt;
}

class MatchRequestBoxerData {
  const MatchRequestBoxerData({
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

  /// BR-UAT-V9-002: this boxer's own confirmed Gym / Trainer ('' if none).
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
    if (ringName.trim().isNotEmpty) {
      return ringName.trim();
    }

    if (fullName.trim().isNotEmpty) {
      return fullName.trim();
    }

    return 'Boxer';
  }

  String get location {
    return <String>[
      city,
      state,
      country,
    ].where((value) => value.trim().isNotEmpty).join(', ');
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
}

class MatchRequestDetailScreen extends StatefulWidget {
  const MatchRequestDetailScreen({super.key, required this.request});

  final MatchRequestDetailData request;

  @override
  State<MatchRequestDetailScreen> createState() {
    return _MatchRequestDetailScreenState();
  }
}

class _MatchRequestDetailScreenState extends State<MatchRequestDetailScreen> {
  late final ApiClient _apiClient;

  late String _status;
  late String _rejectionReason;
  late String _opponentAcceptance;
  bool _isUpdating = false;

  @override
  void initState() {
    super.initState();

    _apiClient = ApiClient();
    _status = widget.request.status.toUpperCase();
    _rejectionReason = widget.request.rejectionReason;
    _opponentAcceptance = widget.request.opponentAcceptance;
  }

  String get _opponentDecision {
    if (_opponentAcceptance.isNotEmpty) return _opponentAcceptance;
    if (_status == 'PENDING') return 'PENDING';
    if (_status == 'DECLINED') return 'REJECTED';
    if (_status == 'CANCELLED') return 'PENDING';
    return 'ACCEPTED';
  }

  /// BR-UAT-V6-005 / V8-003: after a rejection, a withdrawal or a completed
  /// session a fresh request can go to the same opponent. It gets a new ID,
  /// new acceptance and new trainer approvals; this record never changes.
  Future<void> _sendNewRequest() async {
    if (_isUpdating) return;
    final proposal = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => _ReviseMatchProposalScreen(
          request: widget.request,
          newRequest: true,
        ),
      ),
    );
    if (proposal == null || !mounted) return;
    setState(() => _isUpdating = true);
    try {
      final token = await _requireIdToken();
      await _apiClient.post(
        ApiEndpoints.matchRequests,
        accessToken: token,
        body: <String, dynamic>{
          'opponentUserId': widget.request.otherBoxer.userId,
          ...proposal,
          'previousMatchRequestId': widget.request.matchRequestId,
        },
      );
      if (!mounted) return;
      AppSnackbar.success(context, message: tr('New request sent.', 'Nueva solicitud enviada.'));
      Navigator.of(context).maybePop();
    } on ApiException catch (error) {
      if (!mounted) return;
      AppSnackbar.error(context, message: error.message);
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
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

  Future<void> _respond({required bool accept}) async {
    if (_isUpdating || _status != 'PENDING') {
      return;
    }

    // BR-UAT-V6-005: a rejection needs a reason.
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
      _isUpdating = true;
    });

    try {
      final token = await _requireIdToken();

      final response = await _apiClient.put(
        ApiEndpoints.respondToMatchRequest,
        accessToken: token,
        body: <String, dynamic>{
          'matchRequestId': widget.request.matchRequestId,
          'action': accept ? 'ACCEPTED' : 'DECLINED',
          if (reason.isNotEmpty) 'reason': reason,
        },
      );

      if (!mounted) {
        return;
      }

      // The server decides the next status (confirmed or waiting for
      // trainers), so show what it saved.
      final saved = response['matchRequest'] ??
          (response['data'] is Map ? (response['data'] as Map)['matchRequest'] : null);
      final savedStatus = saved is Map
          ? (saved['status'] ?? '').toString().toUpperCase()
          : '';

      setState(() {
        _status = savedStatus.isNotEmpty
            ? savedStatus
            : accept
                ? 'PENDING_TRAINER_APPROVAL'
                : 'DECLINED';
        if (!accept) _rejectionReason = reason;
        _opponentAcceptance = accept ? 'ACCEPTED' : 'REJECTED';
      });

      AppSnackbar.auto(context, message: accept
                  ? tr('Match request accepted.', 'Solicitud aceptada.')
                  : tr('Match request rejected.', 'Solicitud rechazada.'));
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }

      AppSnackbar.error(context, message: error.message);
    } catch (_) {
      if (!mounted) {
        return;
      }

      AppSnackbar.error(context, message: 'The match request could not be updated.');
    } finally {
      if (mounted) {
        setState(() {
          _isUpdating = false;
        });
      }
    }
  }

  Future<void> _cancelRequest() async {
    if (_isUpdating) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const BrioText('Cancel match request?'),
        content: const BrioText(
          'This will stop the current proposal and it cannot continue through trainer approval.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const BrioText('Keep request'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const BrioText('Cancel request'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() => _isUpdating = true);

    try {
      final token = await _requireIdToken();

      await _apiClient.put(
        ApiEndpoints.cancelMatchRequest,
        accessToken: token,
        body: <String, dynamic>{
          'matchRequestId': widget.request.matchRequestId,
        },
      );

      if (!mounted) {
        return;
      }

      setState(() => _status = 'CANCELLED');
      _showMessage('Match request cancelled.');
    } on ApiException catch (error) {
      if (mounted) {
        _showMessage(error.message);
      }
    } catch (_) {
      if (mounted) {
        _showMessage('The match request could not be cancelled.');
      }
    } finally {
      if (mounted) {
        setState(() => _isUpdating = false);
      }
    }
  }

  Future<void> _reviseRequest() async {
    if (_isUpdating) {
      return;
    }

    final proposal = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => _ReviseMatchProposalScreen(request: widget.request),
      ),
    );

    if (proposal == null || !mounted) {
      return;
    }

    setState(() => _isUpdating = true);

    try {
      final token = await _requireIdToken();

      await _apiClient.put(
        ApiEndpoints.reviseMatchRequest,
        accessToken: token,
        body: <String, dynamic>{
          'matchRequestId': widget.request.matchRequestId,
          ...proposal,
        },
      );

      if (!mounted) {
        return;
      }

      _showMessage('Proposal revised and sent back to the opponent.');
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (mounted) {
        _showMessage(error.message);
      }
    } catch (_) {
      if (mounted) {
        _showMessage('The proposal could not be revised.');
      }
    } finally {
      if (mounted) {
        setState(() => _isUpdating = false);
      }
    }
  }

  void _showMessage(String message) {
    AppSnackbar.auto(context, message: message);
  }

  @override
  Widget build(BuildContext context) {
    final challenger = widget.request.challenger;

    final defender = widget.request.defender;

    final ageDifference = (challenger.age - defender.age).abs();

    final weightDifference = (challenger.weight - defender.weight).abs();

    final fightDifference = (challenger.fights - defender.fights).abs();

    final sameAgeDivision =
        challenger.ageDivision.trim().toLowerCase() ==
        defender.ageDivision.trim().toLowerCase();

    final canRespond = widget.request.isReceived && _status == 'PENDING';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const BrioText(
          'Match request',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: _StatusBadge(status: _status),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
                children: [
                  _BoxerComparisonCard(
                    challenger: challenger,
                    defender: defender,
                  ),
                  const SizedBox(height: 14),
                  _ComparisonSummaryCard(
                    ageDifference: ageDifference,
                    weightDifference: weightDifference,
                    fightDifference: fightDifference,
                    sameAgeDivision: sameAgeDivision,
                  ),
                  const SizedBox(height: 14),
                  if (widget.request.message.isNotEmpty)
                    _InformationCard(
                      title: 'Request message',
                      child: BrioText(
                        widget.request.message,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                    ),
                  if (widget.request.message.isNotEmpty)
                    const SizedBox(height: 14),
                  _InformationCard(
                    title: 'Proposed event',
                    child: widget.request.hasProposal
                        ? _ProposalDetails(request: widget.request)
                        : const _EmptyFeatureRow(
                            icon: Icons.calendar_month_outlined,
                            title: 'No proposal information',
                            description:
                                'This older request does not contain complete match terms.',
                          ),
                  ),
                  const SizedBox(height: 14),
                  _InformationCard(
                    title: tr('Approvals', 'Aprobaciones'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DecisionRow(
                          label: tr(
                            'Opponent (${defender.displayName})',
                            'Oponente (${defender.displayName})',
                          ),
                          value: decisionLabel(_opponentDecision),
                          tone: toneForDecision(_opponentDecision),
                        ),
                        if (widget.request.trainerApprovals.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              tr(
                                'No trainer approval is required.',
                                'No se requiere aprobación de entrenador.',
                              ),
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 11.5,
                              ),
                            ),
                          )
                        else ...[
                          const SizedBox(height: 10),
                          _TrainerApprovalList(
                            approvals: widget.request.trainerApprovals,
                            challengerName: challenger.displayName,
                            defenderName: defender.displayName,
                          ),
                        ],
                        if (_rejectionReason.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(
                              tr(
                                'Rejection reason: $_rejectionReason',
                                'Motivo del rechazo: $_rejectionReason',
                              ),
                              style: const TextStyle(
                                color: Color(0xFFC62828),
                                fontSize: 12,
                                height: 1.4,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _InformationCard(
                    title: 'Rules and safety',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SafetyRow(
                          icon: sameAgeDivision
                              ? Icons.verified_user_outlined
                              : Icons.warning_amber_rounded,
                          title: sameAgeDivision
                              ? 'Same age division'
                              : 'Different age divisions',
                          description: sameAgeDivision
                              ? 'Both boxer profiles use the same age division.'
                              : 'A qualified coach or organiser should review eligibility before any bout.',
                        ),
                        const SizedBox(height: 14),
                        _SafetyRow(
                          icon: Icons.scale_outlined,
                          title: tr(
                            '${_formatNumber(weightDifference)} weight difference',
                            '${_formatNumber(weightDifference)} de diferencia de peso',
                          ),
                          description:
                              'Weight and weight-class rules should be confirmed before sparring or competition.',
                        ),
                        const SizedBox(height: 14),
                        _SafetyRow(
                          icon: Icons.sports_mma_outlined,
                          title: tr(
                            '$fightDifference fight experience difference',
                            '$fightDifference combates de diferencia de experiencia',
                          ),
                          description:
                              'Coaches should confirm that both boxers have suitable experience.',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _InformationCard(
                    title: 'Request information',
                    child: Column(
                      children: [
                        _DetailRow(
                          label: 'Created',
                          value: _formatDate(widget.request.createdAt),
                        ),
                        const Divider(height: 24),
                        _DetailRow(
                          label: 'Request ID',
                          value: widget.request.matchRequestId,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            _BottomActions(
              canRespond: canRespond,
              isUpdating: _isUpdating,
              status: _status,
              isSent: !widget.request.isReceived,
              canSendNew: _status == widget.request.status.toUpperCase() &&
                  widget.request.canSendNewRequest,
              completed: _status == widget.request.status.toUpperCase() &&
                  widget.request.isCompleted,
              onAccept: () {
                _respond(accept: true);
              },
              onDecline: () {
                _respond(accept: false);
              },
              onCancel: _cancelRequest,
              onRevise: _reviseRequest,
              onSendNew: _sendNewRequest,
            ),
          ],
        ),
      ),
    );
  }
}

class _BoxerComparisonCard extends StatelessWidget {
  const _BoxerComparisonCard({
    required this.challenger,
    required this.defender,
  });

  final MatchRequestBoxerData challenger;
  final MatchRequestBoxerData defender;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          _BoxerSide(boxer: challenger, label: 'Challenger', darkLabel: false),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Row(
              children: [
                Expanded(child: Divider()),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: BrioText(
                    'VS',
                    style: TextStyle(
                      color: AppColors.goldDark,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Expanded(child: Divider()),
              ],
            ),
          ),
          _BoxerSide(boxer: defender, label: 'Defender', darkLabel: true),
        ],
      ),
    );
  }
}

class _BoxerSide extends StatelessWidget {
  const _BoxerSide({
    required this.boxer,
    required this.label,
    required this.darkLabel,
  });

  final MatchRequestBoxerData boxer;
  final String label;
  final bool darkLabel;

  @override
  Widget build(BuildContext context) {
    // BR-UAT-V9-001: photo and name open this boxer's own profile (by ID).
    void open() => openBrioUser(context, boxer.userId);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          label: tr('View profile', 'Ver perfil'),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: open,
            child: _BoxerAvatar(boxer: boxer, size: 62),
          ),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: open,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      boxer.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (boxer.fullName.isNotEmpty &&
                        boxer.fullName != boxer.displayName) ...[
                      const SizedBox(height: 3),
                      Text(
                        boxer.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                    const SizedBox(height: 3),
                    const SparringProfileLink(),
                  ],
                ),
              ),
              SparringAffiliation(
                gym: boxer.affiliatedGym,
                trainer: boxer.affiliatedTrainer,
                topSpacing: 6,
              ),
              if (boxer.boxingLevel.isNotEmpty) ...[
                const SizedBox(height: 6),
                BrioText(
                  boxer.boxingLevel,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  _CompactStat(
                    label: 'Age',
                    value: boxer.age > 0 ? '${boxer.age}' : '—',
                  ),
                  _CompactStat(
                    label: 'Weight',
                    value: boxer.weight > 0 ? _formatNumber(boxer.weight) : '—',
                  ),
                  _CompactStat(label: 'Record', value: boxer.record),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          decoration: BoxDecoration(
            color: darkLabel ? AppColors.primary : AppColors.goldSoft,
            borderRadius: BorderRadius.circular(5),
          ),
          child: BrioText(
            label,
            style: TextStyle(
              color: darkLabel ? AppColors.white : AppColors.goldDark,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

/// "View profile ›" under a boxer's name (BR-UAT-V9-001).
class SparringProfileLink extends StatelessWidget {
  const SparringProfileLink({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          tr('View profile', 'Ver perfil'),
          style: const TextStyle(
            color: AppColors.primary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 2),
        const Icon(Icons.chevron_right_rounded, size: 15, color: AppColors.primary),
      ],
    );
  }
}

/// BR-UAT-V9-002: the boxer's confirmed Gym and / or Trainer. Shows only
/// the rows that exist; with neither, nothing at all (no placeholder).
class SparringAffiliation extends StatelessWidget {
  const SparringAffiliation({
    super.key,
    required this.gym,
    required this.trainer,
    this.topSpacing = 0,
  });

  final String gym;
  final String trainer;
  final double topSpacing;

  @override
  Widget build(BuildContext context) {
    final hasGym = gym.trim().isNotEmpty;
    final hasTrainer = trainer.trim().isNotEmpty;
    if (!hasGym && !hasTrainer) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: topSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasGym) _row(Icons.fitness_center_rounded, '${tr('Gym', 'Gimnasio')}: ${gym.trim()}'),
          if (hasGym && hasTrainer) const SizedBox(height: 3),
          if (hasTrainer) _row(Icons.sports_rounded, '${tr('Trainer', 'Entrenador')}: ${trainer.trim()}'),
        ],
      ),
    );
  }

  Widget _row(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 13, color: AppColors.textSecondary),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 10.8,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _CompactStat extends StatelessWidget {
  const _CompactStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BrioText(
            label,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 9.5),
          ),
          const SizedBox(height: 3),
          BrioText(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ComparisonSummaryCard extends StatelessWidget {
  const _ComparisonSummaryCard({
    required this.ageDifference,
    required this.weightDifference,
    required this.fightDifference,
    required this.sameAgeDivision,
  });

  final int ageDifference;
  final double weightDifference;
  final int fightDifference;
  final bool sameAgeDivision;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: sameAgeDivision ? AppColors.surface : AppColors.goldSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: sameAgeDivision ? AppColors.border : AppColors.goldBorder,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(
                Icons.balance_outlined,
                color: AppColors.goldDark,
                size: 20,
              ),
              const SizedBox(width: 9),
              const Expanded(
                child: BrioText(
                  'Match comparison',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(100),
                  border: Border.all(color: AppColors.goldBorder),
                ),
                child: BrioText(
                  tr(
                    '$ageDifference ${ageDifference == 1 ? 'year' : 'years'} age gap',
                    '$ageDifference ${ageDifference == 1 ? 'año' : 'años'} de diferencia de edad',
                  ),
                  style: const TextStyle(
                    color: AppColors.goldDark,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _ComparisonTile(
                label: 'Weight gap',
                value: _formatNumber(weightDifference),
              ),
              const SizedBox(width: 10),
              _ComparisonTile(
                label: 'Experience gap',
                value: tr(
                  '$fightDifference ${fightDifference == 1 ? 'fight' : 'fights'}',
                  '$fightDifference ${fightDifference == 1 ? 'combate' : 'combates'}',
                ),
              ),
            ],
          ),
          if (!sameAgeDivision) ...[
            const SizedBox(height: 14),
            const BrioText(
              'Age divisions differ. This discovery result is not an eligibility approval.',
              style: TextStyle(
                color: AppColors.goldDark,
                fontSize: 11,
                height: 1.45,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ComparisonTile extends StatelessWidget {
  const _ComparisonTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BrioText(
              label,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 10),
            ),
            const SizedBox(height: 5),
            BrioText(
              value,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InformationCard extends StatelessWidget {
  const _InformationCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BrioText(
            title,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _EmptyFeatureRow extends StatelessWidget {
  const _EmptyFeatureRow({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.goldSoft,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: AppColors.goldDark, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BrioText(
                title,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              BrioText(
                description,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SafetyRow extends StatelessWidget {
  const _SafetyRow({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.goldDark, size: 19),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BrioText(
                title,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              BrioText(
                description,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10.8,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) =>
      BrioInfoRow(label: label, value: value, dense: true);
}

class _ProposalDetails extends StatelessWidget {
  const _ProposalDetails({required this.request});

  final MatchRequestDetailData request;

  @override
  Widget build(BuildContext context) {
    final location = <String>[
      request.proposedVenue,
      request.city,
      request.state,
    ].where((value) => value.trim().isNotEmpty).join(', ');

    return Column(
      children: [
        _DetailRow(
          label: 'Match type',
          value: _friendlyStatus(request.matchType),
        ),
        const Divider(height: 24),
        _DetailRow(
          label: 'Date and time',
          value: <String>[
            request.proposedDate,
            request.proposedTime,
          ].where((value) => value.isNotEmpty).join(' at '),
        ),
        const Divider(height: 24),
        _DetailRow(label: 'Venue', value: location),
        const Divider(height: 24),
        _DetailRow(
          label: 'Rounds',
          value: request.numberOfRounds > 0
              ? '${request.numberOfRounds}'
              : tr('Not set', 'Sin definir'),
        ),
        const Divider(height: 24),
        _DetailRow(
          label: 'Round duration',
          value: _durationLabel(request.roundDurationSeconds),
        ),
        const Divider(height: 24),
        _DetailRow(
          label: 'Rest duration',
          value: _durationLabel(request.restDurationSeconds),
        ),
        const Divider(height: 24),
        _DetailRow(
          label: 'Price',
          value: request.sparringPrice > 0
              ? '${request.currency.toUpperCase()} '
                    '${_formatAmount(request.sparringPrice)}'
              : 'Free',
        ),
      ],
    );
  }
}

class _TrainerApprovalList extends StatelessWidget {
  const _TrainerApprovalList({
    required this.approvals,
    this.challengerName = '',
    this.defenderName = '',
  });

  final List<MatchTrainerApprovalData> approvals;
  final String challengerName;
  final String defenderName;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: approvals.asMap().entries.map((entry) {
        final approval = entry.value;
        final normalized = approval.status.toUpperCase();
        final approved = normalized == 'APPROVED';
        final rejected =
            normalized == 'DECLINED' || normalized == 'CHANGES_REQUESTED';
        final boxer = approval.boxerSide.toUpperCase() == 'CHALLENGER'
            ? challengerName
            : defenderName;

        return Padding(
          padding: EdgeInsets.only(
            bottom: entry.key == approvals.length - 1 ? 0 : 14,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                approved
                    ? Icons.check_circle_outline_rounded
                    : rejected
                    ? Icons.info_outline_rounded
                    : Icons.schedule_rounded,
                color: approved
                    ? AppColors.success
                    : rejected
                    ? AppColors.goldDark
                    : AppColors.textMuted,
                size: 21,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      boxer.isEmpty
                          ? '${tr('Trainer', 'Entrenador')}: ${decisionLabel(approval.status)}'
                          : tr(
                              'Trainer of $boxer: ${decisionLabel(approval.status)}',
                              'Entrenador de $boxer: ${decisionLabel(approval.status)}',
                            ),
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (approval.responseMessage.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      BrioText(
                        approval.responseMessage,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11.5,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _BottomActions extends StatelessWidget {
  const _BottomActions({
    required this.canRespond,
    required this.isUpdating,
    required this.status,
    required this.isSent,
    required this.onAccept,
    required this.onDecline,
    required this.onCancel,
    required this.onRevise,
    required this.onSendNew,
    this.canSendNew = false,
    this.completed = false,
  });

  final VoidCallback onSendNew;
  final bool canSendNew;
  final bool completed;

  final bool canRespond;
  final bool isUpdating;
  final String status;
  final bool isSent;

  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final VoidCallback onCancel;
  final VoidCallback onRevise;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (canRespond)
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: isUpdating ? null : onAccept,
                      icon: isUpdating
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.white,
                              ),
                            )
                          : const Icon(Icons.check_rounded, size: 18),
                      label: const BrioOneLine('Accept match'),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: isUpdating ? null : onDecline,
                      icon: const Icon(Icons.close_rounded, size: 18),
                      label: BrioOneLine(tr('Reject', 'Rechazar')),
                    ),
                  ),
                ),
              ],
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 13),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: status == 'MATCH_READY'
                    ? AppColors.successSoft
                    : AppColors.surface,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: status == 'MATCH_READY'
                      ? const Color(0xFFB9DFC9)
                      : AppColors.border,
                ),
              ),
              child: BrioText(
                completed
                    ? tr('Completed', 'Completado')
                    : _statusDescription(status),
                style: TextStyle(
                  color: status == 'MATCH_READY'
                      ? AppColors.success
                      : AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          if (isSent && status == 'TRAINER_CHANGES_REQUESTED') ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                onPressed: isUpdating ? null : onRevise,
                icon: const Icon(Icons.edit_outlined),
                label: const BrioOneLine('Revise proposal'),
              ),
            ),
          ],
          if (canSendNew) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                onPressed: isUpdating ? null : onSendNew,
                icon: const Icon(Icons.send_rounded),
                label: BrioOneLine(
                  status == 'DECLINED' || status == 'TRAINER_DECLINED'
                      ? tr('Resubmit request', 'Volver a solicitar')
                      : tr('New sparring request', 'Nueva solicitud de sparring'),
                ),
              ),
            ),
          ],
          if (isSent && _canCancelStatus(status)) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: OutlinedButton.icon(
                onPressed: isUpdating ? null : onCancel,
                icon: const Icon(Icons.cancel_outlined),
                label: const BrioOneLine('Cancel request'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReviseMatchProposalScreen extends StatefulWidget {
  const _ReviseMatchProposalScreen({
    required this.request,
    this.newRequest = false,
  });

  final MatchRequestDetailData request;

  /// V6-005: reused to send a fresh request after a rejection.
  final bool newRequest;

  @override
  State<_ReviseMatchProposalScreen> createState() =>
      _ReviseMatchProposalScreenState();
}

class _ReviseMatchProposalScreenState
    extends State<_ReviseMatchProposalScreen> {
  final _formKey = GlobalKey<FormState>();
  late String _matchType;
  late final List<TextEditingController> _controllers;

  TextEditingController get _date => _controllers[0];
  TextEditingController get _time => _controllers[1];
  TextEditingController get _venue => _controllers[2];
  TextEditingController get _city => _controllers[3];
  TextEditingController get _state => _controllers[4];
  TextEditingController get _rounds => _controllers[5];
  TextEditingController get _roundDuration => _controllers[6];
  TextEditingController get _restDuration => _controllers[7];
  TextEditingController get _price => _controllers[8];
  TextEditingController get _currency => _controllers[9];
  TextEditingController get _message => _controllers[10];

  @override
  void initState() {
    super.initState();
    final allowedTypes = <String>{'SPARRING', 'EXHIBITION', 'COMPETITIVE_BOUT'};
    final requestedType = widget.request.matchType.toUpperCase();
    _matchType = allowedTypes.contains(requestedType)
        ? requestedType
        : 'SPARRING';
    // V8-003: a new request picks a new date and time (same pickers and
    // rules as a first request); a revision keeps the current ones.
    _controllers = [
      TextEditingController(text: widget.newRequest ? '' : widget.request.proposedDate),
      TextEditingController(text: widget.newRequest ? '' : widget.request.proposedTime),
      TextEditingController(text: widget.request.proposedVenue),
      TextEditingController(text: widget.request.city),
      TextEditingController(text: widget.request.state),
      TextEditingController(text: widget.request.numberOfRounds.toString()),
      TextEditingController(
        text: widget.request.roundDurationSeconds.toString(),
      ),
      TextEditingController(
        text: widget.request.restDurationSeconds.toString(),
      ),
      TextEditingController(text: _formatAmount(widget.request.sparringPrice)),
      TextEditingController(text: 'MXN'),
      TextEditingController(text: widget.request.message),
    ];
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _required(String? value) {
    return value == null || value.trim().isEmpty ? 'Required' : null;
  }

  /// Same rule as a first request: a real date, today or later.
  String? _futureDate(String? value) {
    final missing = _required(value);
    if (missing != null) return missing;
    final date = DateTime.tryParse(value!.trim());
    if (date == null) return tr('Use YYYY-MM-DD', 'Usa AAAA-MM-DD');
    final today = DateUtils.dateOnly(DateTime.now());
    if (DateUtils.dateOnly(date).isBefore(today)) {
      return tr('Choose today or a later date', 'Elige hoy o una fecha posterior');
    }
    return null;
  }

  Future<void> _chooseDate() async {
    final now = DateTime.now();
    final current = DateTime.tryParse(_date.text.trim());
    final first = DateTime(now.year, now.month, now.day);
    final selected = await showDatePicker(
      context: context,
      initialDate: current != null && !current.isBefore(first) ? current : now.add(const Duration(days: 1)),
      firstDate: first,
      lastDate: DateTime(now.year + 3),
    );
    if (selected == null || !mounted) return;
    setState(() {
      _date.text = '${selected.year.toString().padLeft(4, '0')}-'
          '${selected.month.toString().padLeft(2, '0')}-'
          '${selected.day.toString().padLeft(2, '0')}';
    });
  }

  Future<void> _chooseTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 18, minute: 0),
    );
    if (selected == null || !mounted) return;
    setState(() {
      _time.text = '${selected.hour.toString().padLeft(2, '0')}:'
          '${selected.minute.toString().padLeft(2, '0')}';
    });
  }

  String? _integer(String? value, int minimum, int maximum) {
    final parsed = int.tryParse(value?.trim() ?? '');
    return parsed == null || parsed < minimum || parsed > maximum
        ? tr('Use $minimum–$maximum', 'Usa $minimum–$maximum')
        : null;
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    Navigator.of(context).pop(<String, dynamic>{
      'matchType': _matchType,
      'proposedDate': _date.text.trim(),
      'proposedTime': _time.text.trim(),
      'proposedVenue': _venue.text.trim(),
      'city': _city.text.trim(),
      'state': _state.text.trim(),
      'numberOfRounds': int.parse(_rounds.text.trim()),
      'roundDurationSeconds': int.parse(_roundDuration.text.trim()),
      'restDurationSeconds': int.parse(_restDuration.text.trim()),
      'sparringPrice': double.parse(_price.text.trim()),
      'currency': _currency.text.trim().toUpperCase(),
      'message': _message.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: BrioText(
          widget.newRequest
              ? tr('New request', 'Nueva solicitud')
              : tr('Revise proposal', 'Revisar propuesta'),
        ),
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
          children: [
            DropdownButtonFormField<String>(
              initialValue: _matchType,
              decoration: InputDecoration(labelText: translateUi('Match type')),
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
                    controller: _date,
                    readOnly: true,
                    onTap: _chooseDate,
                    validator: _futureDate,
                    decoration: InputDecoration(
                      labelText: translateUi('Date'),
                      hintText: translateUi('YYYY-MM-DD'),
                      prefixIcon: const Icon(Icons.calendar_today_outlined),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _time,
                    readOnly: true,
                    onTap: _chooseTime,
                    validator: _required,
                    decoration: InputDecoration(
                      labelText: translateUi('Time'),
                      hintText: translateUi('HH:mm'),
                      prefixIcon: const Icon(Icons.schedule_outlined),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _venue,
              validator: _required,
              decoration: InputDecoration(labelText: translateUi('Venue')),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _city,
                    validator: _required,
                    decoration: InputDecoration(labelText: translateUi('City')),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _state,
                    validator: _required,
                    decoration: InputDecoration(
                      labelText: translateUi('State'),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _rounds,
              keyboardType: TextInputType.number,
              validator: (value) => _integer(value, 1, 12),
              decoration: InputDecoration(
                labelText: translateUi('Number of rounds'),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _roundDuration,
                    keyboardType: TextInputType.number,
                    validator: (value) => _integer(value, 30, 300),
                    decoration: InputDecoration(
                      labelText: translateUi('Round seconds'),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _restDuration,
                    keyboardType: TextInputType.number,
                    validator: (value) => _integer(value, 0, 300),
                    decoration: InputDecoration(
                      labelText: translateUi('Rest seconds'),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: _price,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (value) {
                      final parsed = double.tryParse(value?.trim() ?? '');
                      return parsed == null || parsed < 0
                          ? 'Invalid price'
                          : null;
                    },
                    decoration: InputDecoration(
                      labelText: translateUi('Price'),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _currency,
                    maxLength: 3,
                    validator: (value) =>
                        RegExp(r'^[A-Za-z]{3}$').hasMatch(value?.trim() ?? '')
                        ? null
                        : 'Use 3 letters',
                    decoration: InputDecoration(
                      labelText: translateUi('Currency'),
                      counterText: '',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _message,
              maxLength: 500,
              minLines: 3,
              maxLines: 6,
              decoration: InputDecoration(
                labelText: translateUi('Additional message'),
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _submit,
                icon: const Icon(Icons.send_rounded),
                label: const BrioOneLine('Submit revision'),
              ),
            ),
          ],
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
    } else if (normalized == 'TRAINER_CHANGES_REQUESTED') {
      background = AppColors.goldSoft;
      foreground = AppColors.goldDark;
      label = 'Changes requested';
    } else if (normalized == 'PENDING_TRAINER_APPROVAL') {
      background = AppColors.goldSoft;
      foreground = AppColors.goldDark;
      label = tr('Trainer approval', 'Aprobación del entrenador');
    } else {
      background = AppColors.goldSoft;
      foreground = AppColors.goldDark;
      label = normalized == 'PENDING'
          ? tr('Opponent acceptance', 'Aceptación del oponente')
          : _friendlyStatus(normalized);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(100),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 150),
        child: BrioText(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: foreground,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _BoxerAvatar extends StatelessWidget {
  const _BoxerAvatar({required this.boxer, required this.size});

  final MatchRequestBoxerData boxer;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (boxer.profilePhotoUrl.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          boxer.profilePhotoUrl,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) {
            return _InitialsAvatar(initials: boxer.initials, size: size);
          },
        ),
      );
    }

    return _InitialsAvatar(initials: boxer.initials, size: size);
  }
}

class _InitialsAvatar extends StatelessWidget {
  const _InitialsAvatar({required this.initials, required this.size});

  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AppColors.goldSoft,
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

String _formatNumber(double value) {
  if (value == value.roundToDouble()) {
    return '${value.toInt()} kg';
  }

  return '${value.toStringAsFixed(1)} kg';
}

String _formatAmount(double value) {
  if (value == value.roundToDouble()) {
    return value.toInt().toString();
  }

  return value.toStringAsFixed(2);
}

String _durationLabel(int seconds) {
  if (seconds <= 0) {
    return seconds == 0 ? 'No rest' : 'Not set';
  }

  final minutes = seconds ~/ 60;
  final remaining = seconds % 60;

  if (minutes == 0) {
    return '${remaining}s';
  }

  if (remaining == 0) {
    return '${minutes}m';
  }

  return '${minutes}m ${remaining}s';
}

String _friendlyStatus(String value) {
  final normalized = value.trim().replaceAll('_', ' ').toLowerCase();

  if (normalized.isEmpty) {
    return translateUi('Not set');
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

String _statusDescription(String status) {
  switch (status.toUpperCase()) {
    case 'PENDING':
      return tr('Pending opponent acceptance', 'Pendiente de aceptación del oponente');
    case 'PENDING_TRAINER_APPROVAL':
      return translateUi('Awaiting trainer approval');
    case 'TRAINER_CHANGES_REQUESTED':
      return translateUi('A trainer requested proposal changes');
    case 'TRAINER_DECLINED':
      return tr('Rejected by a trainer', 'Rechazado por un entrenador');
    case 'MATCH_READY':
      return tr('Confirmed: all approvals received', 'Confirmado: se recibieron todas las aprobaciones');
    case 'DECLINED':
      return tr('Rejected by the opponent', 'Rechazado por el oponente');
    case 'CANCELLED':
      return tr('Withdrawn', 'Retirado');
    default:
      return _friendlyStatus(status);
  }
}

bool _canCancelStatus(String status) {
  return <String>{
    'PENDING',
    'PENDING_TRAINER_APPROVAL',
    'TRAINER_CHANGES_REQUESTED',
  }.contains(status.toUpperCase());
}

String _formatDate(String value) {
  final date = DateTime.tryParse(value);

  if (date == null) {
    return value.isEmpty ? tr('Not available', 'No disponible') : value;
  }

  final local = date.toLocal();

  final months = tr(
    'Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec',
    'Ene Feb Mar Abr May Jun Jul Ago Sep Oct Nov Dic',
  ).split(' ');

  final hour = local.hour == 0
      ? 12
      : local.hour > 12
      ? local.hour - 12
      : local.hour;

  final minute = local.minute.toString().padLeft(2, '0');

  final period = local.hour >= 12 ? 'PM' : 'AM';

  return '${months[local.month - 1]} '
      '${local.day}, ${local.year} • '
      '$hour:$minute $period';
}
