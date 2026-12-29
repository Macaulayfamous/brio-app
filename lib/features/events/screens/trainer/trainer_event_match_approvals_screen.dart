import '../../../../core/ui/brio_ui.dart';
import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';

import '../../../../core/theme/app_colors.dart';
import '../../models/event_match.dart';
import '../../services/event_match_service.dart';
import '../../../trainer/models/trainer_registration_approval.dart';
import '../../../trainer/services/trainer_pending_counts.dart';
import '../../../trainer/services/trainer_registration_approval_service.dart';
import '../../../trainer/widgets/approval_widgets.dart';
import '../../../../core/utils/brio_links.dart';
import '../../../../core/widgets/app_snackbar.dart';

class TrainerEventMatchApprovalsScreen extends StatefulWidget {
  const TrainerEventMatchApprovalsScreen({super.key});

  @override
  State<TrainerEventMatchApprovalsScreen> createState() =>
      _TrainerEventMatchApprovalsScreenState();
}

class _TrainerEventMatchApprovalsScreenState
    extends State<TrainerEventMatchApprovalsScreen> {
  late final EventMatchService _service;
  late final TrainerRegistrationApprovalService _registrationService;

  List<EventMatch> _matches = const <EventMatch>[];
  // BR-UAT-V6-004: event registrations that need this trainer's decision.
  List<TrainerRegistrationApproval> _registrations =
      const <TrainerRegistrationApproval>[];
  final Set<String> _respondingIds = <String>{};

  bool _isLoading = true;
  String? _errorMessage;

  // Independent, combinable filters (empty = All / Todos).
  String _eventFilter = '';
  String _boxerFilter = '';

  @override
  void initState() {
    super.initState();
    _service = EventMatchService();
    _registrationService = TrainerRegistrationApprovalService();
    _loadApprovals();
  }

  @override
  void dispose() {
    _service.dispose();
    _registrationService.dispose();
    super.dispose();
  }

  Future<void> _loadApprovals({bool showLoading = true}) async {
    if (showLoading && _matches.isEmpty && _registrations.isEmpty) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    Object? firstError;
    final results = await Future.wait<Object?>([
      _service.getPendingTrainerApprovals().catchError((Object e) {
        firstError ??= e;
        return _matches;
      }),
      _registrationService.getApprovals().catchError((Object e) {
        firstError ??= e;
        return _registrations;
      }),
    ]);

    if (!mounted) {
      return;
    }

    setState(() {
      _matches = results[0] as List<EventMatch>;
      _registrations = results[1] as List<TrainerRegistrationApproval>;
      _isLoading = false;
      _errorMessage = firstError != null &&
              _matches.isEmpty &&
              _registrations.isEmpty
          ? _cleanError(firstError!)
          : null;
    });
    TrainerPendingCounts.instance.refresh();
  }

  // ---- V6-004 registration decisions ----

  Future<void> _approveRegistration(TrainerRegistrationApproval item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Approve registration?', '¿Aprobar registro?')),
        content: Text(
          tr(
            'Approve ${item.boxerName} for ${item.eventName}?',
            '¿Aprobar a ${item.boxerName} en ${item.eventName}?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(tr('Cancel', 'Cancelar')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(tr('Approve', 'Aprobar')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _decideRegistration(
      item,
      () => _registrationService.approve(item.registrationId),
      tr('Registration approved.', 'Registro aprobado.'),
    );
  }

  Future<void> _rejectRegistration(TrainerRegistrationApproval item) async {
    final reason = await askRejectionReason(
      context,
      title: tr('Reject registration', 'Rechazar registro'),
    );
    if (reason == null || reason.trim().isEmpty) return;
    await _decideRegistration(
      item,
      () => _registrationService.reject(item.registrationId, reason),
      tr('Registration rejected.', 'Registro rechazado.'),
    );
  }

  Future<void> _decideRegistration(
    TrainerRegistrationApproval item,
    Future<void> Function() action,
    String successMessage,
  ) async {
    if (_respondingIds.contains(item.registrationId)) return;
    setState(() => _respondingIds.add(item.registrationId));
    try {
      await action();
      if (!mounted) return;
      _showMessage(successMessage);
      await _loadApprovals(showLoading: false);
    } catch (error) {
      if (mounted) _showMessage(_cleanError(error));
    } finally {
      if (mounted) {
        setState(() => _respondingIds.remove(item.registrationId));
      }
    }
  }

  // ---- filters ----

  List<ApprovalFilterOption> get _eventOptions {
    final names = <String, String>{};
    for (final r in _registrations) {
      names[r.eventId] = r.eventName.isEmpty ? tr('Event', 'Evento') : r.eventName;
    }
    for (final m in _matches) {
      names.putIfAbsent(m.eventId, () => tr('Event', 'Evento'));
    }
    final list = names.entries
        .map((e) => ApprovalFilterOption(e.key, e.value))
        .toList()
      ..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
    return list;
  }

  List<ApprovalFilterOption> get _boxerOptions {
    final names = <String, String>{};
    for (final r in _registrations) {
      names[r.boxerUserId] = r.boxerName;
    }
    for (final m in _matches) {
      for (final f in <EventMatchFighter>[m.fighterA, m.fighterB]) {
        if (f.trainerUserId.isNotEmpty && f.boxerUserId.isNotEmpty) {
          names.putIfAbsent(f.boxerUserId, () => f.boxer.displayName);
        }
      }
    }
    final list = names.entries
        .map((e) => ApprovalFilterOption(e.key, e.value))
        .toList()
      ..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
    return list;
  }

  List<TrainerRegistrationApproval> get _visibleRegistrations {
    return _registrations.where((r) {
      if (_eventFilter.isNotEmpty && r.eventId != _eventFilter) return false;
      if (_boxerFilter.isNotEmpty && r.boxerUserId != _boxerFilter) {
        return false;
      }
      return true;
    }).toList();
  }

  List<EventMatch> get _visibleMatches {
    return _matches.where((m) {
      if (_eventFilter.isNotEmpty && m.eventId != _eventFilter) return false;
      if (_boxerFilter.isNotEmpty &&
          m.fighterA.boxerUserId != _boxerFilter &&
          m.fighterB.boxerUserId != _boxerFilter) {
        return false;
      }
      return true;
    }).toList();
  }

  String _cleanError(Object error) {
    final value = error.toString().replaceFirst('ApiException: ', '').trim();

    return value.isEmpty ? 'Could not load your pending approvals.' : value;
  }

  void _showMessage(String message) {
    AppSnackbar.auto(context, message: message);
  }

  Future<void> _approve(EventMatch match) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const BrioText('Approve match?'),
          content: BrioText(
            tr(
              'Approve ${match.fighterA.boxer.displayName} vs ${match.fighterB.boxer.displayName}?',
              '¿Aprobar ${match.fighterA.boxer.displayName} vs ${match.fighterB.boxer.displayName}?',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const BrioText('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              child: const BrioText('Approve'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    await _respond(
      match: match,
      action: 'APPROVED',
      successMessage: 'Match approved successfully.',
    );
  }

  Future<void> _decline(EventMatch match) async {
    final message = await _messageDialog(
      title: 'Decline match',
      description: 'Explain why this match is not suitable for your boxer.',
      actionLabel: 'Decline',
      destructive: true,
    );

    if (message == null) {
      return;
    }

    await _respond(
      match: match,
      action: 'DECLINED',
      message: message,
      successMessage: 'Match declined.',
    );
  }

  Future<void> _requestChanges(EventMatch match) async {
    final request = await showDialog<_ChangeRequest>(
      context: context,
      builder: (dialogContext) {
        return _ChangeRequestDialog(match: match);
      },
    );

    if (request == null) {
      return;
    }

    await _respond(
      match: match,
      action: 'CHANGES_REQUESTED',
      message: request.message,
      suggestedChanges: request.changes,
      successMessage: 'Your requested changes were submitted.',
    );
  }

  Future<String?> _messageDialog({
    required String title,
    required String description,
    required String actionLabel,
    bool destructive = false,
  }) async {
    final controller = TextEditingController();
    String? validationMessage;

    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: BrioText(title),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BrioText(description),
                  const SizedBox(height: 14),
                  TextField(
                    controller: controller,
                    maxLines: 4,
                    maxLength: 500,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: translateUi('Explanation'),
                      hintText: translateUi('Enter your reason'),
                      errorText: validationMessage,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const BrioText('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    final value = controller.text.trim();

                    if (value.isEmpty) {
                      setDialogState(() {
                        validationMessage = 'An explanation is required';
                      });
                      return;
                    }

                    Navigator.of(dialogContext).pop(value);
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: destructive
                        ? Colors.red
                        : AppColors.primary,
                  ),
                  child: BrioText(actionLabel),
                ),
              ],
            );
          },
        );
      },
    );

    controller.dispose();
    return result;
  }

  Future<void> _respond({
    required EventMatch match,
    required String action,
    required String successMessage,
    String message = '',
    Map<String, dynamic> suggestedChanges = const <String, dynamic>{},
  }) async {
    if (_respondingIds.contains(match.eventMatchId)) {
      return;
    }

    setState(() {
      _respondingIds.add(match.eventMatchId);
    });

    try {
      await _service.respondToTrainerApproval(
        eventMatchId: match.eventMatchId,
        action: action,
        message: message,
        suggestedChanges: suggestedChanges,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _matches = _matches
            .where((item) => item.eventMatchId != match.eventMatchId)
            .toList();
      });

      _showMessage(successMessage);
    } catch (error) {
      if (mounted) {
        _showMessage(_cleanError(error));
      }
    } finally {
      if (mounted) {
        setState(() {
          _respondingIds.remove(match.eventMatchId);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: AppColors.background,
        elevation: 0,
        title: BrioText(
          tr('Event fight approvals', 'Aprobaciones de combates del evento'),
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _isLoading
                ? null
                : () => _loadApprovals(showLoading: false),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(top: false, child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          color: AppColors.primary,
          strokeWidth: 2.2,
        ),
      );
    }

    if (_errorMessage != null) {
      return _StateView(
        icon: Icons.cloud_off_outlined,
        title: 'Could not load approvals',
        message: _errorMessage!,
        buttonLabel: 'Try again',
        onPressed: _loadApprovals,
      );
    }

    final registrations = _visibleRegistrations;
    final pendingRegistrations =
        registrations.where((r) => r.canDecide).toList();
    final decidedRegistrations =
        registrations.where((r) => !r.canDecide).toList();
    final matches = _visibleMatches;
    final nothingAtAll = _registrations.isEmpty && _matches.isEmpty;

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => _loadApprovals(showLoading: false),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 32),
        children: [
          ApprovalFilterBar(
            firstLabel: tr('Event', 'Evento'),
            firstOptions: _eventOptions,
            firstValue: _eventFilter,
            onFirstChanged: (v) => setState(() => _eventFilter = v),
            secondLabel: tr('Boxer', 'Boxeador'),
            secondOptions: _boxerOptions,
            secondValue: _boxerFilter,
            onSecondChanged: (v) => setState(() => _boxerFilter = v),
          ),
          const SizedBox(height: 18),
          if (nothingAtAll)
            Padding(
              padding: const EdgeInsets.only(top: 60),
              child: Column(
                children: [
                  const Icon(
                    Icons.task_alt_rounded,
                    color: AppColors.primary,
                    size: 48,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    tr('No pending approvals', 'No hay aprobaciones pendientes'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    tr(
                      'Event registrations and bouts of your boxers will appear here.',
                      'Los registros a eventos y combates de tus boxeadores aparecerán aquí.',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            )
          else ...[
            _SectionTitle(
              tr('Registration requests', 'Solicitudes de registro'),
              pendingRegistrations.length,
            ),
            if (pendingRegistrations.isEmpty)
              _EmptyLine(
                tr(
                  'No registrations waiting for you.',
                  'No hay registros esperando tu decisión.',
                ),
              ),
            ...pendingRegistrations.map(
              (r) => Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _RegistrationApprovalCard(
                  item: r,
                  busy: _respondingIds.contains(r.registrationId),
                  onApprove: () => _approveRegistration(r),
                  onReject: () => _rejectRegistration(r),
                ),
              ),
            ),
            const SizedBox(height: 8),
            _SectionTitle(tr('Bout approvals', 'Aprobación de combates'), matches.length),
            if (matches.isEmpty)
              _EmptyLine(
                tr(
                  'Organizer-created bouts involving your boxers will appear here.',
                  'Los combates creados por el organizador con tus boxeadores aparecerán aquí.',
                ),
              ),
            ...matches.map(
              (match) => Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _ApprovalCard(
                  match: match,
                  isResponding: _respondingIds.contains(match.eventMatchId),
                  onApprove: () => _approve(match),
                  onDecline: () => _decline(match),
                  onRequestChanges: () => _requestChanges(match),
                ),
              ),
            ),
            if (decidedRegistrations.isNotEmpty) ...[
              const SizedBox(height: 8),
              _SectionTitle(tr('History', 'Historial'), decidedRegistrations.length),
              ...decidedRegistrations.map(
                (r) => Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: _RegistrationApprovalCard(
                    item: r,
                    busy: false,
                    onApprove: null,
                    onReject: null,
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

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, this.count);
  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        count > 0 ? '$title ($count)' : title,
        style: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _EmptyLine extends StatelessWidget {
  const _EmptyLine(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Text(
        text,
        style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5),
      ),
    );
  }
}

/// BR-UAT-V6-004: one registration waiting for (or decided by) the trainer.
class _RegistrationApprovalCard extends StatelessWidget {
  const _RegistrationApprovalCard({
    required this.item,
    required this.busy,
    required this.onApprove,
    required this.onReject,
  });

  final TrainerRegistrationApproval item;
  final bool busy;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

  @override
  Widget build(BuildContext context) {
    final promoter = item.promoterDecision.isEmpty ? 'PENDING' : item.promoterDecision;
    final trainer = item.trainerDecision.isEmpty ? 'PENDING' : item.trainerDecision;
    final documentation = documentationState(
      reviewStatus: item.documentsReviewStatus,
      documentsStatus: item.documentsStatus,
    );
    final payment = paymentState(
      paymentStatus: item.paymentStatus,
      registrationStatus: item.status,
    );
    final overall = overallRegistrationLabel(
      status: item.status,
      promoter: promoter,
      trainer: trainer,
      documentation: documentation,
      payment: payment,
    );
    Widget info(IconData icon, String text) {
      if (text.trim().isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 14, color: AppColors.textMuted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11.5,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // V7-001: name and status in separate areas; V7-002: the boxer,
          // the event and the organizer open their own screens.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: () => openBrioUser(context, item.boxerUserId),
                customBorder: const CircleBorder(),
                child: ApprovalAvatar(
                  photoUrl: item.boxerPhotoUrl,
                  initials: item.boxerInitials,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BrioLinkText(
                      item.boxerName,
                      onTap: () => openBrioUser(context, item.boxerUserId),
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (item.category.isNotEmpty)
                      Text(
                        item.category,
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    const SizedBox(height: 6),
                    ApprovalStatusChip(label: overall, tone: overallRegistrationTone(overall)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          BrioLinkText(
            item.eventName.isEmpty ? tr('Event', 'Evento') : item.eventName,
            onTap: () => openBrioEvent(context, item.eventId),
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          info(Icons.sports_mma_outlined, item.eventTypeLabel),
          info(Icons.calendar_today_outlined, item.dateTime),
          info(Icons.place_outlined, item.location),
          if (item.organizerName.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 3),
                    child: Icon(
                      Icons.business_outlined,
                      size: 14,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    tr('Organizer: ', 'Organizador: '),
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                      height: 1.35,
                    ),
                  ),
                  Flexible(
                    child: BrioLinkText(
                      item.organizerName,
                      onTap: () => openBrioUser(context, item.organizerUserId),
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          info(
            Icons.schedule_outlined,
            item.submittedDate.isEmpty
                ? ''
                : tr('Submitted ${item.submittedDate}', 'Enviado ${item.submittedDate}'),
          ),
          info(Icons.chat_bubble_outline_rounded, item.message),
          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 8),
          // V7-005: decisions, documentation and payment together.
          RegistrationProgressRows(
            promoterLabel: tr('Promoter', 'Promotor'),
            promoter: promoter,
            trainerLabel: tr('Trainer (you)', 'Entrenador (tú)'),
            trainer: trainer,
            documentation: documentation,
            payment: payment,
          ),
          if (item.rejectionReason.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                tr('Reason: ${item.rejectionReason}', 'Motivo: ${item.rejectionReason}'),
                style: const TextStyle(
                  color: Color(0xFFC62828),
                  fontSize: 11.5,
                  height: 1.35,
                ),
              ),
            ),
          if (item.canDecide && onApprove != null) ...[
            const SizedBox(height: 14),
            ApproveRejectButtons(
              busy: busy,
              onApprove: onApprove,
              onReject: onReject,
            ),
          ],
        ],
      ),
    );
  }
}

class _ApprovalCard extends StatelessWidget {
  const _ApprovalCard({
    required this.match,
    required this.isResponding,
    required this.onApprove,
    required this.onDecline,
    required this.onRequestChanges,
  });

  final EventMatch match;
  final bool isResponding;
  final VoidCallback onApprove;
  final VoidCallback onDecline;
  final VoidCallback onRequestChanges;

  @override
  Widget build(BuildContext context) {
    final compatibilityColor = match.compatibility.compatible
        ? Colors.green
        : Colors.orange;

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: BrioText(
                  match.matchTypeLabel,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: compatibilityColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: BrioText(
                  tr(
                    '${match.compatibility.score}% match',
                    '${match.compatibility.score}% compatible',
                  ),
                  style: TextStyle(
                    color: compatibilityColor,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _FighterSummary(fighter: match.fighterA, side: 'A'),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 7),
                child: BrioText(
                  'VS',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Expanded(
                child: _FighterSummary(fighter: match.fighterB, side: 'B'),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Wrap(
              spacing: 14,
              runSpacing: 8,
              children: [
                _Info(
                  icon: Icons.repeat_rounded,
                  label: '${match.numberOfRounds} rounds',
                ),
                _Info(
                  icon: Icons.timer_outlined,
                  label: match.roundDurationLabel,
                ),
                _Info(
                  icon: Icons.monitor_weight_outlined,
                  label: tr(
                    '${match.compatibility.weightDifferenceKg?.toStringAsFixed(1) ?? '0.0'} kg difference',
                    '${match.compatibility.weightDifferenceKg?.toStringAsFixed(1) ?? '0.0'} kg de diferencia',
                  ),
                ),
                if (match.scheduledDate != null)
                  _Info(
                    icon: Icons.calendar_today_outlined,
                    label: match.scheduledDate!,
                  ),
                if (match.scheduledTime != null)
                  _Info(
                    icon: Icons.schedule_outlined,
                    label: match.scheduledTime!,
                  ),
                if (match.ringName.trim().isNotEmpty)
                  _Info(icon: Icons.grid_view_outlined, label: match.ringName),
              ],
            ),
          ),
          if (match.compatibility.warnings.isNotEmpty) ...[
            const SizedBox(height: 12),
            _WarningBox(warnings: match.compatibility.warnings),
          ],
          if (match.organizerMessage.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            BrioText(
              tr(
                'Organizer note: ${match.organizerMessage}',
                'Nota del organizador: ${match.organizerMessage}',
              ),
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 10,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 15),
          if (isResponding)
            const Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  color: AppColors.primary,
                  strokeWidth: 2,
                ),
              ),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onApprove,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.white,
                    ),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const BrioOneLine('Approve'),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onDecline,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                    ),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const BrioOneLine('Decline'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onRequestChanges,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const BrioOneLine('Suggest changes'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FighterSummary extends StatelessWidget {
  const _FighterSummary({required this.fighter, required this.side});

  final EventMatchFighter fighter;
  final String side;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        CircleAvatar(
          radius: 26,
          backgroundColor: AppColors.primary,
          backgroundImage: fighter.boxer.profilePhotoUrl.trim().isNotEmpty
              ? NetworkImage(fighter.boxer.profilePhotoUrl)
              : null,
          child: fighter.boxer.profilePhotoUrl.trim().isEmpty
              ? BrioText(
                  fighter.boxer.initials,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontWeight: FontWeight.w800,
                  ),
                )
              : null,
        ),
        const SizedBox(height: 7),
        BrioText(
          fighter.boxer.displayName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 3),
        BrioText(
          tr(
            'Corner $side • ${fighter.division.age} yrs',
            'Esquina $side • ${fighter.division.age} años',
          ),
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 8.5),
        ),
        BrioText(
          '${fighter.division.weightKg.toStringAsFixed(1)} kg • '
          '${fighter.division.boxingLevelLabel}',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 8.5),
        ),
      ],
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: AppColors.primary, size: 14),
        const SizedBox(width: 5),
        Flexible(
          child: BrioText(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 9,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _WarningBox extends StatelessWidget {
  const _WarningBox({required this.warnings});

  final List<String> warnings;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const BrioText(
            'Safety notes',
            style: TextStyle(
              color: Colors.orange,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          ...warnings.map(
            (warning) => Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: BrioText(
                '• $warning',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 9.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChangeRequestDialog extends StatefulWidget {
  const _ChangeRequestDialog({required this.match});

  final EventMatch match;

  @override
  State<_ChangeRequestDialog> createState() => _ChangeRequestDialogState();
}

class _ChangeRequestDialogState extends State<_ChangeRequestDialog> {
  final _messageController = TextEditingController();
  final _dateController = TextEditingController();
  final _timeController = TextEditingController();
  final _ringController = TextEditingController();
  late final TextEditingController _roundsController;
  late final TextEditingController _roundDurationController;
  late final TextEditingController _restDurationController;

  String? _messageError;

  @override
  void initState() {
    super.initState();
    _dateController.text = widget.match.scheduledDate ?? '';
    _timeController.text = widget.match.scheduledTime ?? '';
    _ringController.text = widget.match.ringName;
    _roundsController = TextEditingController(
      text: widget.match.numberOfRounds.toString(),
    );
    _roundDurationController = TextEditingController(
      text: widget.match.roundDurationSeconds.toString(),
    );
    _restDurationController = TextEditingController(
      text: widget.match.restDurationSeconds.toString(),
    );
  }

  @override
  void dispose() {
    _messageController.dispose();
    _dateController.dispose();
    _timeController.dispose();
    _ringController.dispose();
    _roundsController.dispose();
    _roundDurationController.dispose();
    _restDurationController.dispose();
    super.dispose();
  }

  void _submit() {
    final message = _messageController.text.trim();

    if (message.isEmpty) {
      setState(() {
        _messageError = 'Explain the changes you need';
      });
      return;
    }

    final changes = <String, dynamic>{
      if (_dateController.text.trim().isNotEmpty)
        'scheduledDate': _dateController.text.trim(),
      if (_timeController.text.trim().isNotEmpty)
        'scheduledTime': _timeController.text.trim(),
      if (_ringController.text.trim().isNotEmpty)
        'ringName': _ringController.text.trim(),
      if (int.tryParse(_roundsController.text.trim()) != null)
        'numberOfRounds': int.parse(_roundsController.text.trim()),
      if (int.tryParse(_roundDurationController.text.trim()) != null)
        'roundDurationSeconds': int.parse(_roundDurationController.text.trim()),
      if (int.tryParse(_restDurationController.text.trim()) != null)
        'restDurationSeconds': int.parse(_restDurationController.text.trim()),
    };

    Navigator.of(
      context,
    ).pop(_ChangeRequest(message: message, changes: changes));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const BrioText('Suggest changes'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _messageController,
              maxLines: 3,
              maxLength: 500,
              decoration: InputDecoration(
                labelText: translateUi('Explanation'),
                hintText: translateUi('What should the organizer change?'),
                errorText: _messageError,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _Field(
                    controller: _dateController,
                    label: 'Date',
                    hint: 'YYYY-MM-DD',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Field(
                    controller: _timeController,
                    label: 'Time',
                    hint: 'HH:MM',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _Field(
              controller: _ringController,
              label: 'Ring name',
              hint: 'Optional',
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _Field(
                    controller: _roundsController,
                    label: 'Rounds',
                    number: true,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Field(
                    controller: _roundDurationController,
                    label: 'Round sec.',
                    number: true,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Field(
                    controller: _restDurationController,
                    label: 'Rest sec.',
                    number: true,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const BrioText('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          child: const BrioText('Submit changes'),
        ),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.label,
    this.hint,
    this.number = false,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final bool number;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: number ? TextInputType.number : TextInputType.text,
      decoration: InputDecoration(
        labelText: translateUi(label),
        hintText: hint == null ? null : translateUi(hint!),
        border: const OutlineInputBorder(),
        isDense: true,
      ),
    );
  }
}

class _ChangeRequest {
  const _ChangeRequest({required this.message, required this.changes});

  final String message;
  final Map<String, dynamic> changes;
}

class _StateView extends StatelessWidget {
  const _StateView({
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
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: AppColors.primary, size: 48),
            const SizedBox(height: 15),
            BrioText(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 7),
            BrioText(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
                height: 1.4,
              ),
            ),
            if (buttonLabel != null && onPressed != null) ...[
              const SizedBox(height: 17),
              FilledButton(onPressed: onPressed, child: BrioText(buttonLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}
