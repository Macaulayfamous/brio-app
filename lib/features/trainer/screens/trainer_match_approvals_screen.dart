import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';
import 'package:flutter/services.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../models/trainer_match_approval.dart';
import '../services/trainer_match_approval_service.dart';
import '../services/trainer_pending_counts.dart';
import '../models/trainer_registration_approval.dart' show decisionLabel;
import '../widgets/approval_widgets.dart';
import '../../../core/utils/brio_links.dart';
import '../../../core/widgets/app_snackbar.dart';

class TrainerMatchApprovalsScreen extends StatefulWidget {
  const TrainerMatchApprovalsScreen({super.key});

  @override
  State<TrainerMatchApprovalsScreen> createState() =>
      _TrainerMatchApprovalsScreenState();
}

class _TrainerMatchApprovalsScreenState
    extends State<TrainerMatchApprovalsScreen> {
  late final TrainerMatchApprovalService _service;

  List<TrainerMatchApproval> _approvals = const [];
  bool _isLoading = true;
  bool _isRefreshing = false;
  String? _errorMessage;
  String? _updatingId;

  // BR-UAT-V6-005: independent, combinable filters (empty = All / Todos).
  String _boxerFilter = '';
  String _sessionFilter = '';

  @override
  void initState() {
    super.initState();
    _service = TrainerMatchApprovalService();
    _loadApprovals();
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  Future<void> _loadApprovals({bool refresh = false}) async {
    setState(() {
      if (refresh) {
        _isRefreshing = true;
      } else {
        _isLoading = true;
        _errorMessage = null;
      }
    });

    try {
      final approvals = await _service.getAllApprovals();
      if (!mounted) return;
      setState(() {
        _approvals = approvals;
        _errorMessage = null;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Match approvals could not be loaded.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isRefreshing = false;
        });
      }
      TrainerPendingCounts.instance.refresh();
    }
  }

  List<ApprovalFilterOption> get _boxerOptions {
    final names = <String, String>{};
    for (final a in _approvals) {
      for (final b in a.reviewedBoxers) {
        names[b.userId] = b.displayName;
      }
    }
    return names.entries
        .map((e) => ApprovalFilterOption(e.key, e.value))
        .toList()
      ..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
  }

  List<ApprovalFilterOption> get _sessionOptions {
    return _approvals
        .map(
          (a) => ApprovalFilterOption(
            a.matchRequestId,
            '#${a.shortId} · ${a.challenger.displayName} vs '
            '${a.defender.displayName}'
            '${a.sessionLabel.isEmpty ? '' : ' · ${a.sessionLabel}'}',
          ),
        )
        .toList();
  }

  List<TrainerMatchApproval> get _visible {
    return _approvals.where((a) {
      if (_sessionFilter.isNotEmpty && a.matchRequestId != _sessionFilter) {
        return false;
      }
      if (_boxerFilter.isNotEmpty &&
          !a.reviewedBoxers.any((b) => b.userId == _boxerFilter)) {
        return false;
      }
      return true;
    }).toList();
  }

  Future<void> _approve(TrainerMatchApproval approval) async {
    final confirmed = await _confirm(
      title: 'Approve this match?',
      message:
          'You confirm that you have reviewed the opponent and proposed match terms.',
      actionLabel: 'Approve',
    );
    if (confirmed != true) return;
    await _performAction(
      approval,
      () => _service.approve(matchRequestId: approval.matchRequestId),
      'Match approved.',
    );
  }

  Future<void> _decline(TrainerMatchApproval approval) async {
    // BR-UAT-V6-005: a rejection always needs a reason.
    final reason = await askRejectionReason(
      context,
      title: tr('Reject sparring request', 'Rechazar solicitud de sparring'),
    );
    if (reason == null || reason.trim().isEmpty) return;
    await _performAction(
      approval,
      () => _service.decline(
        matchRequestId: approval.matchRequestId,
        message: reason,
      ),
      tr('Request rejected.', 'Solicitud rechazada.'),
    );
  }

  Future<void> _requestChanges(TrainerMatchApproval approval) async {
    final result = await showDialog<_ChangeRequestData>(
      context: context,
      builder: (_) => _ChangesDialog(approval: approval),
    );
    if (result == null) return;

    await _performAction(
      approval,
      () => _service.requestChanges(
        matchRequestId: approval.matchRequestId,
        message: result.message,
        proposedDate: result.proposedDate,
        proposedTime: result.proposedTime,
        proposedVenue: result.proposedVenue,
        proposedRounds: result.proposedRounds,
        proposedRoundDurationMinutes: result.proposedRoundDurationMinutes,
      ),
      'Changes sent to the challenger.',
    );
  }

  Future<void> _performAction(
    TrainerMatchApproval approval,
    Future<TrainerMatchApproval> Function() action,
    String successMessage,
  ) async {
    if (_updatingId != null) return;
    setState(() => _updatingId = approval.matchRequestId);
    try {
      await action();
      if (!mounted) return;
      _showMessage(successMessage);
      Navigator.of(context).maybePop();
      await _loadApprovals(refresh: true);
    } on ApiException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _updatingId = null);
    }
  }

  Future<bool?> _confirm({
    required String title,
    required String message,
    required String actionLabel,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: BrioText(title),
        content: BrioText(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const BrioText('Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: BrioText(actionLabel),
          ),
        ],
      ),
    );
  }

  void _showMessage(String message) {
    AppSnackbar.auto(context, message: message);
  }

  void _openDetails(TrainerMatchApproval approval) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (_) => _ApprovalDetails(
        approval: approval,
        isUpdating: _updatingId == approval.matchRequestId,
        onApprove: () => _approve(approval),
        onDecline: () => _decline(approval),
        onRequestChanges: () => _requestChanges(approval),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // GT-UAT-003: this screen is pushed as its own page. Without a Scaffold
    // it had no background, so it showed as a black screen.
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: AppColors.background,
        elevation: 0,
        title: BrioText(
          tr('Direct fight approvals', 'Solicitudes directas de combate'),
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: SafeArea(top: false, child: _body(context)),
    );
  }

  Widget _body(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }

    if (_errorMessage != null && _approvals.isEmpty) {
      return _MessageView(
        icon: Icons.error_outline_rounded,
        title: 'Could not load approvals',
        message: _errorMessage!,
        buttonLabel: 'Try again',
        onPressed: _loadApprovals,
      );
    }

    final visible = _visible;
    final pending = visible.where((a) => a.canDecide).toList();
    final decided = visible.where((a) => !a.canDecide).toList();

    return RefreshIndicator(
      onRefresh: () => _loadApprovals(refresh: true),
      color: AppColors.primary,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
        children: [
          BrioText(
            tr(
              'Review direct sparring requests involving your boxers.',
              'Revisa las solicitudes directas de sparring de tus boxeadores.',
            ),
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          ApprovalFilterBar(
            firstLabel: tr('Boxer', 'Boxeador'),
            firstOptions: _boxerOptions,
            firstValue: _boxerFilter,
            onFirstChanged: (v) => setState(() => _boxerFilter = v),
            secondLabel: tr('Sparring session', 'Sesión de sparring'),
            secondOptions: _sessionOptions,
            secondValue: _sessionFilter,
            onSecondChanged: (v) => setState(() => _sessionFilter = v),
          ),
          const SizedBox(height: 20),
          if (_approvals.isEmpty)
            _MessageView(
              icon: Icons.fact_check_outlined,
              title: tr('No pending approvals', 'No hay aprobaciones pendientes'),
              message: tr(
                'New sparring requests of your boxers will appear here.',
                'Las nuevas solicitudes de sparring de tus boxeadores aparecerán aquí.',
              ),
            )
          else ...[
            if (pending.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  tr('Nothing waiting for your decision.', 'Nada esperando tu decisión.'),
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5),
                ),
              ),
            ...pending.map(
              (approval) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ApprovalCard(
                  approval: approval,
                  onTap: () => _openDetails(approval),
                ),
              ),
            ),
            if (decided.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                tr('History', 'Historial'),
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              ...decided.map(
                (approval) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _ApprovalCard(
                    approval: approval,
                    onTap: () => _openDetails(approval),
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

/// Per-party decisions of a direct request (V6-005).
class _PartyStatuses extends StatelessWidget {
  const _PartyStatuses({required this.approval});
  final TrainerMatchApproval approval;

  @override
  Widget build(BuildContext context) {
    String boxerFor(String boxerUserId) {
      if (boxerUserId == approval.challenger.userId) {
        return approval.challenger.displayName;
      }
      if (boxerUserId == approval.defender.userId) {
        return approval.defender.displayName;
      }
      return tr('Boxer', 'Boxeador');
    }

    final myIds = approval.myApprovals.map((a) => a.boxerUserId).toSet();
    final reasons = <String>[
      if (approval.rejectionReason.isNotEmpty) approval.rejectionReason,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DecisionRow(
          label: tr(
            'Opponent (${approval.defender.displayName})',
            'Oponente (${approval.defender.displayName})',
          ),
          value: decisionLabel(approval.opponentDecision),
          tone: toneForDecision(approval.opponentDecision),
        ),
        ...approval.trainerApprovals.map(
          (a) => DecisionRow(
            label: myIds.contains(a.boxerUserId) &&
                    approval.myApprovals.any(
                      (m) => m.trainerUserId == a.trainerUserId,
                    )
                ? tr(
                    'You for ${boxerFor(a.boxerUserId)}',
                    'Tú por ${boxerFor(a.boxerUserId)}',
                  )
                : tr(
                    'Trainer of ${boxerFor(a.boxerUserId)}',
                    'Entrenador de ${boxerFor(a.boxerUserId)}',
                  ),
            value: decisionLabel(a.status),
            tone: toneForDecision(a.status),
          ),
        ),
        if (reasons.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              tr('Reason: ${reasons.first}', 'Motivo: ${reasons.first}'),
              style: const TextStyle(
                color: Color(0xFFC62828),
                fontSize: 11.5,
                height: 1.35,
              ),
            ),
          ),
      ],
    );
  }
}

class _ApprovalCard extends StatelessWidget {
  const _ApprovalCard({required this.approval, required this.onTap});
  final TrainerMatchApproval approval;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.border),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              // V7-003: request number on one line, status under it, so
              // neither is broken into pieces.
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  tr('Request #${approval.shortId}', 'Solicitud #${approval.shortId}'),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: ApprovalStatusChip(
                  label: directRequestStatusLabel(approval.status),
                  tone: toneForDecision(approval.status),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _BoxerMini(
                      boxer: approval.challenger,
                      role: tr('Requesting boxer', 'Boxeador solicitante'),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: BrioText(
                      'VS',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Expanded(
                    child: _BoxerMini(
                      boxer: approval.defender,
                      role: tr('Requested boxer', 'Boxeador solicitado'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(height: 1),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 15,
                    color: AppColors.textMuted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: BrioText(
                      '${approval.proposedDate} • ${approval.proposedTime}',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 13,
                    color: AppColors.textMuted,
                  ),
                ],
              ),
              if (approval.reviewedBoxers.isNotEmpty) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    tr(
                      'Reviewing for: ${approval.reviewedBoxers.map((b) => b.displayName).join(' & ')}',
                      'Revisas por: ${approval.reviewedBoxers.map((b) => b.displayName).join(' y ')}',
                    ),
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              _PartyStatuses(approval: approval),
            ],
          ),
        ),
      ),
    );
  }
}

class _BoxerMini extends StatelessWidget {
  const _BoxerMini({required this.boxer, required this.role});
  final MatchApprovalBoxerSnapshot boxer;
  final String role;

  @override
  Widget build(BuildContext context) {
    // V7-003: photo and name open the boxer's full profile; coming back
    // keeps the request as it was (nothing is decided by opening it).
    void open() => openBrioUser(context, boxer.userId);
    return Column(
      children: [
        Text(
          role,
          maxLines: 2,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: open,
          customBorder: const CircleBorder(),
          child: ApprovalAvatar(
            photoUrl: boxer.profilePhotoUrl,
            initials: boxer.initials,
            radius: 24,
          ),
        ),
        const SizedBox(height: 7),
        BrioLinkText(
          boxer.displayName,
          onTap: open,
          maxLines: 2,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          <String>[
            boxer.weight.isEmpty ? '' : '${boxer.weight} kg',
            boxer.weightClass.replaceAll('_', ' '),
          ].where((v) => v.isNotEmpty).join(' · '),
          maxLines: 2,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textMuted, fontSize: 9.5),
        ),
        Text(
          _levelLabel(boxer.boxingLevel),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: AppColors.textMuted, fontSize: 9.5),
        ),
      ],
    );
  }
}

String _levelLabel(String level) {
  final value = level.toUpperCase();
  if (value.contains('PRO')) return tr('Professional', 'Profesional');
  if (value.contains('AMATEUR')) return tr('Amateur', 'Amateur');
  return level
      .replaceAll('_', ' ')
      .toLowerCase()
      .split(' ')
      .where((w) => w.isNotEmpty)
      .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');
}

class _ApprovalDetails extends StatelessWidget {
  const _ApprovalDetails({
    required this.approval,
    required this.isUpdating,
    required this.onApprove,
    required this.onDecline,
    required this.onRequestChanges,
  });

  final TrainerMatchApproval approval;
  final bool isUpdating;
  final VoidCallback onApprove;
  final VoidCallback onDecline;
  final VoidCallback onRequestChanges;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.88,
        minChildSize: 0.55,
        maxChildSize: 0.95,
        builder: (_, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 20),
            const BrioText(
              'Match proposal',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 21,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _BoxerMini(
                    boxer: approval.challenger,
                    role: tr('Requesting boxer', 'Boxeador solicitante'),
                  ),
                ),
                const BrioText(
                  'VS',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Expanded(
                  child: _BoxerMini(
                    boxer: approval.defender,
                    role: tr('Requested boxer', 'Boxeador solicitado'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _Detail('Match type', approval.formattedMatchType),
            _Detail(
              'Date & time',
              '${approval.proposedDate} at ${approval.proposedTime}',
            ),
            _Detail('Venue', approval.location),
            _Detail('Rounds', '${approval.numberOfRounds}'),
            _Detail('Round duration', approval.formattedRoundDuration),
            _Detail('Rest duration', approval.formattedRestDuration),
            _Detail('Sparring price', approval.formattedPrice),
            if (approval.additionalMessage.isNotEmpty)
              _Detail('Message', approval.additionalMessage),
            const SizedBox(height: 18),
            Text(
              tr('Request #${approval.shortId}', 'Solicitud #${approval.shortId}'),
              style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr('Overall status', 'Estado general'),
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ),
                ApprovalStatusChip(
                  label: directRequestStatusLabel(approval.status),
                  tone: toneForDecision(approval.status),
                ),
              ],
            ),
            const SizedBox(height: 6),
            _PartyStatuses(approval: approval),
            if (approval.canDecide) ...[
              const SizedBox(height: 22),
              OutlinedButton(
                onPressed: isUpdating ? null : onRequestChanges,
                child: BrioText(tr('Request changes', 'Solicitar cambios')),
              ),
              const SizedBox(height: 10),
              ApproveRejectButtons(
                busy: isUpdating,
                onApprove: onApprove,
                onReject: onDecline,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: BrioText(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11.5,
              ),
            ),
          ),
          Expanded(
            child: BrioText(
              value.isEmpty ? 'Not set' : value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChangesDialog extends StatefulWidget {
  const _ChangesDialog({required this.approval});
  final TrainerMatchApproval approval;

  @override
  State<_ChangesDialog> createState() => _ChangesDialogState();
}

class _ChangesDialogState extends State<_ChangesDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _message;
  late final TextEditingController _date;
  late final TextEditingController _time;
  late final TextEditingController _venue;
  late final TextEditingController _rounds;
  late final TextEditingController _duration;

  @override
  void initState() {
    super.initState();
    _message = TextEditingController();
    _date = TextEditingController(text: widget.approval.proposedDate);
    _time = TextEditingController(text: widget.approval.proposedTime);
    _venue = TextEditingController(text: widget.approval.proposedVenue);
    _rounds = TextEditingController(
      text: widget.approval.numberOfRounds.toString(),
    );
    _duration = TextEditingController(
      text: (widget.approval.roundDurationSeconds ~/ 60).toString(),
    );
  }

  @override
  void dispose() {
    _message.dispose();
    _date.dispose();
    _time.dispose();
    _venue.dispose();
    _rounds.dispose();
    _duration.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(
      _ChangeRequestData(
        message: _message.text.trim(),
        proposedDate: _date.text.trim(),
        proposedTime: _time.text.trim(),
        proposedVenue: _venue.text.trim(),
        proposedRounds: int.tryParse(_rounds.text.trim()),
        proposedRoundDurationMinutes: int.tryParse(_duration.text.trim()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const BrioText('Request changes'),
      content: SizedBox(
        width: 430,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _message,
                  maxLines: 3,
                  maxLength: 500,
                  decoration: InputDecoration(
                    labelText: translateUi('Explain the required changes'),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'An explanation is required.'
                      : null,
                ),
                TextFormField(
                  controller: _date,
                  decoration: InputDecoration(
                    labelText: translateUi('Proposed date'),
                  ),
                ),
                TextFormField(
                  controller: _time,
                  decoration: InputDecoration(
                    labelText: translateUi('Proposed time'),
                  ),
                ),
                TextFormField(
                  controller: _venue,
                  decoration: InputDecoration(
                    labelText: translateUi('Proposed venue'),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _rounds,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: InputDecoration(
                          labelText: translateUi('Rounds'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _duration,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: InputDecoration(
                          labelText: translateUi('Round minutes'),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const BrioText('Back'),
        ),
        FilledButton(onPressed: _submit, child: const BrioText('Send changes')),
      ],
    );
  }
}

class _ChangeRequestData {
  const _ChangeRequestData({
    required this.message,
    required this.proposedDate,
    required this.proposedTime,
    required this.proposedVenue,
    required this.proposedRounds,
    required this.proposedRoundDurationMinutes,
  });

  final String message;
  final String proposedDate;
  final String proposedTime;
  final String proposedVenue;
  final int? proposedRounds;
  final int? proposedRoundDurationMinutes;
}

class _MessageView extends StatelessWidget {
  const _MessageView({
    required this.icon,
    required this.title,
    required this.message,
    this.buttonLabel,
    this.onPressed,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? buttonLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: AppColors.primary),
            const SizedBox(height: 14),
            BrioText(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 7),
            BrioText(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11.5,
                height: 1.45,
              ),
            ),
            if (buttonLabel != null && onPressed != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: onPressed,
                child: BrioText(buttonLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
