import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';
import 'package:flutter/services.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../models/trainer_match_approval.dart';
import '../services/trainer_match_approval_service.dart';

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
      final approvals = await _service.getPendingApprovals();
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
    }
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
    final reason = await _messageDialog(
      title: 'Decline match',
      label: 'Reason (optional)',
      actionLabel: 'Decline',
      requiredMessage: false,
    );
    if (reason == null) return;
    await _performAction(
      approval,
      () => _service.decline(
        matchRequestId: approval.matchRequestId,
        message: reason,
      ),
      'Match declined.',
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

  Future<String?> _messageDialog({
    required String title,
    required String label,
    required String actionLabel,
    required bool requiredMessage,
  }) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: BrioText(title),
        content: TextField(
          controller: controller,
          maxLines: 4,
          maxLength: 500,
          decoration: InputDecoration(labelText: translateUi(label)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const BrioText('Back'),
          ),
          FilledButton(
            onPressed: () {
              final message = controller.text.trim();
              if (requiredMessage && message.isEmpty) return;
              Navigator.of(dialogContext).pop(message);
            },
            child: BrioText(actionLabel),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: BrioText(message)));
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
          tr('Direct match requests', 'Solicitudes directas'),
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

    return RefreshIndicator(
      onRefresh: () => _loadApprovals(refresh: true),
      color: AppColors.primary,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
        children: [
          const BrioText(
            'Review proposed matches involving your connected boxers.',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 24),
          if (_approvals.isEmpty)
            const _MessageView(
              icon: Icons.fact_check_outlined,
              title: 'No pending approvals',
              message: 'New match proposals will appear here.',
            )
          else
            ..._approvals.map(
              (approval) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ApprovalCard(
                  approval: approval,
                  onTap: () => _openDetails(approval),
                ),
              ),
            ),
        ],
      ),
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
              Row(
                children: [
                  Expanded(child: _BoxerMini(boxer: approval.challenger)),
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
                  Expanded(child: _BoxerMini(boxer: approval.defender)),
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
            ],
          ),
        ),
      ),
    );
  }
}

class _BoxerMini extends StatelessWidget {
  const _BoxerMini({required this.boxer});
  final MatchApprovalBoxerSnapshot boxer;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: AppColors.primarySoft,
          backgroundImage: boxer.profilePhotoUrl.isNotEmpty
              ? NetworkImage(boxer.profilePhotoUrl)
              : null,
          child: boxer.profilePhotoUrl.isEmpty
              ? BrioText(
                  boxer.initials,
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                )
              : null,
        ),
        const SizedBox(height: 7),
        BrioText(
          boxer.displayName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        BrioText(
          boxer.weightClass,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: AppColors.textMuted, fontSize: 9.5),
        ),
      ],
    );
  }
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
              children: [
                Expanded(child: _BoxerMini(boxer: approval.challenger)),
                const BrioText(
                  'VS',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Expanded(child: _BoxerMini(boxer: approval.defender)),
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
            const SizedBox(height: 22),
            OutlinedButton(
              onPressed: isUpdating ? null : onRequestChanges,
              child: const BrioText('Request changes'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: isUpdating ? null : onDecline,
                    child: const BrioText('Decline'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: isUpdating ? null : onApprove,
                    child: isUpdating
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.white,
                            ),
                          )
                        : const BrioText('Approve'),
                  ),
                ),
              ],
            ),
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
