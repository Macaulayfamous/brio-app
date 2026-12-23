import 'package:flutter/material.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';

/// BR-UAT-V6-004 / V6-005: shared pieces of the trainer approval screens.

/// One option of a filter. An empty [value] means All / Todos.
class ApprovalFilterOption {
  const ApprovalFilterOption(this.value, this.label);
  final String value;
  final String label;
}

/// Two independent dropdown filters that can be combined.
class ApprovalFilterBar extends StatelessWidget {
  const ApprovalFilterBar({
    super.key,
    required this.firstLabel,
    required this.firstOptions,
    required this.firstValue,
    required this.onFirstChanged,
    required this.secondLabel,
    required this.secondOptions,
    required this.secondValue,
    required this.onSecondChanged,
  });

  final String firstLabel;
  final List<ApprovalFilterOption> firstOptions;
  final String firstValue;
  final ValueChanged<String> onFirstChanged;
  final String secondLabel;
  final List<ApprovalFilterOption> secondOptions;
  final String secondValue;
  final ValueChanged<String> onSecondChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _FilterDropdown(
            label: firstLabel,
            options: firstOptions,
            value: firstValue,
            onChanged: onFirstChanged,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _FilterDropdown(
            label: secondLabel,
            options: secondOptions,
            value: secondValue,
            onChanged: onSecondChanged,
          ),
        ),
      ],
    );
  }
}

class _FilterDropdown extends StatelessWidget {
  const _FilterDropdown({
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final List<ApprovalFilterOption> options;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final all = ApprovalFilterOption('', tr('All', 'Todos'));
    final items = <ApprovalFilterOption>[all, ...options];
    final selected = items.any((o) => o.value == value) ? value : '';
    return DropdownButtonFormField<String>(
      initialValue: selected,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.border),
        ),
      ),
      style: const TextStyle(color: AppColors.textPrimary, fontSize: 12.5),
      items: items
          .map(
            (o) => DropdownMenuItem<String>(
              value: o.value,
              child: Text(
                o.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
          .toList(),
      onChanged: (v) => onChanged(v ?? ''),
    );
  }
}

/// Small coloured status pill.
class ApprovalStatusChip extends StatelessWidget {
  const ApprovalStatusChip({super.key, required this.label, required this.tone});

  final String label;
  final ApprovalTone tone;

  @override
  Widget build(BuildContext context) {
    final color = switch (tone) {
      ApprovalTone.success => const Color(0xFF1E8E5A),
      ApprovalTone.danger => const Color(0xFFC62828),
      ApprovalTone.muted => AppColors.textMuted,
      ApprovalTone.waiting => const Color(0xFFB7862B),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

enum ApprovalTone { success, danger, waiting, muted }

ApprovalTone toneForDecision(String decision) {
  switch (decision.toUpperCase()) {
    case 'APPROVED':
    case 'ACCEPTED':
    case 'MATCH_READY':
    case 'CONFIRMED':
      return ApprovalTone.success;
    case 'REJECTED':
    case 'DECLINED':
    case 'TRAINER_DECLINED':
      return ApprovalTone.danger;
    case 'NOT_REQUIRED':
    case 'WITHDRAWN':
    case 'CANCELLED':
      return ApprovalTone.muted;
    default:
      return ApprovalTone.waiting;
  }
}

/// A label + chip row ("Promoter   Approved").
class DecisionRow extends StatelessWidget {
  const DecisionRow({
    super.key,
    required this.label,
    required this.value,
    required this.tone,
  });

  final String label;
  final String value;
  final ApprovalTone tone;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11.5,
              ),
            ),
          ),
          ApprovalStatusChip(label: value, tone: tone),
        ],
      ),
    );
  }
}

/// V6-003 / V6-004: Reject + Approve buttons that never clip or split
/// words, in English and Spanish, at any text size.
class ApproveRejectButtons extends StatelessWidget {
  const ApproveRejectButtons({
    super.key,
    required this.onApprove,
    required this.onReject,
    this.busy = false,
    this.approveLabel,
    this.rejectLabel,
  });

  final VoidCallback? onApprove;
  final VoidCallback? onReject;
  final bool busy;
  final String? approveLabel;
  final String? rejectLabel;

  @override
  Widget build(BuildContext context) {
    final approve = approveLabel ?? tr('Approve', 'Aprobar');
    final reject = rejectLabel ?? tr('Reject', 'Rechazar');
    const shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
    );
    const padding = EdgeInsets.symmetric(horizontal: 12, vertical: 12);
    Widget label(String text, Color color) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          color: color,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: busy ? null : onReject,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 48),
              padding: padding,
              shape: shape,
              side: const BorderSide(color: Color(0xFFC62828), width: 1.2),
            ),
            child: label(reject, const Color(0xFFC62828)),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton(
            onPressed: busy ? null : onApprove,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 48),
              padding: padding,
              shape: shape,
              backgroundColor: AppColors.primary,
            ),
            child: busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : label(approve, Colors.white),
          ),
        ),
      ],
    );
  }
}

/// Asks for a rejection reason. Returns null when cancelled; the Reject
/// button stays disabled until a reason is typed.
Future<String?> askRejectionReason(
  BuildContext context, {
  String? title,
  String? hint,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _RejectReasonDialog(
      title: title ?? tr('Reject request', 'Rechazar solicitud'),
      hint: hint ??
          tr(
            'Explain why. The reason is shared with everyone involved.',
            'Explica el motivo. Se compartirá con todos los involucrados.',
          ),
    ),
  );
}

class _RejectReasonDialog extends StatefulWidget {
  const _RejectReasonDialog({required this.title, required this.hint});
  final String title;
  final String hint;

  @override
  State<_RejectReasonDialog> createState() => _RejectReasonDialogState();
}

class _RejectReasonDialogState extends State<_RejectReasonDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasReason = _controller.text.trim().isNotEmpty;
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.hint,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              autofocus: true,
              maxLines: 4,
              maxLength: 500,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: tr('Reason (required)', 'Motivo (obligatorio)'),
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(tr('Cancel', 'Cancelar')),
        ),
        FilledButton(
          onPressed: hasReason
              ? () => Navigator.of(context).pop(_controller.text.trim())
              : null,
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFC62828),
          ),
          child: Text(tr('Reject', 'Rechazar')),
        ),
      ],
    );
  }
}

/// Round avatar with photo or initials.
class ApprovalAvatar extends StatelessWidget {
  const ApprovalAvatar({
    super.key,
    required this.photoUrl,
    required this.initials,
    this.radius = 22,
  });

  final String photoUrl;
  final String initials;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.primarySoft,
      backgroundImage: photoUrl.isNotEmpty ? NetworkImage(photoUrl) : null,
      child: photoUrl.isEmpty
          ? Text(
              initials,
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
              ),
            )
          : null,
    );
  }
}
