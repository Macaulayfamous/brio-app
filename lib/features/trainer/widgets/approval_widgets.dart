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
        softWrap: true,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          height: 1.25,
        ),
      ),
    );
  }
}

/// BR-UAT-V7-005: one documentation status for a registration.
/// NOT_REQUIRED, MISSING, REJECTED, PENDING_REVIEW, APPROVED or REMOVED.
String documentationState({
  required String? reviewStatus,
  required String documentsStatus,
}) {
  final review = (reviewStatus ?? '').trim().toUpperCase();
  if (review.isNotEmpty) return review;
  switch (documentsStatus.trim().toUpperCase()) {
    case 'MISSING':
      return 'MISSING';
    case 'SUBMITTED':
      return 'PENDING_REVIEW';
    default:
      return 'NOT_REQUIRED';
  }
}

/// BR-UAT-V7-005: PAID, PENDING, FAILED, REFUNDED, CANCELLED or NOT_REQUIRED
/// (free event). Comes from the confirmed payment, never from a tap.
String paymentState({
  required String? paymentStatus,
  required String registrationStatus,
}) {
  final payment = (paymentStatus ?? '').trim().toUpperCase();
  switch (payment) {
    case 'PAID':
    case 'SUCCEEDED':
    case 'COMPLETED':
      return 'PAID';
    case 'FAILED':
      return 'FAILED';
    case 'REFUNDED':
      return 'REFUNDED';
    case 'CANCELLED':
      return 'CANCELLED';
    case 'PENDING':
      return 'PENDING';
  }
  switch (registrationStatus.trim().toUpperCase()) {
    case 'PENDING_PAYMENT':
      return 'PENDING';
    case 'PAYMENT_FAILED':
      return 'FAILED';
  }
  return 'NOT_REQUIRED';
}

String documentationLabel(String state) {
  switch (state) {
    case 'APPROVED':
      return tr('Documentation approved', 'Documentación aprobada');
    case 'REJECTED':
      return tr('Documentation rejected', 'Documentación rechazada');
    case 'PENDING_REVIEW':
      return tr('Pending review', 'Pendiente de revisión');
    case 'MISSING':
      return tr('Pending documentation', 'Documentación pendiente');
    case 'REMOVED':
      // BR-UAT-V8-001: withdrawn / rejected registration, files deleted.
      return tr('Documents removed', 'Documentos eliminados');
    default:
      return tr('Not required', 'No requerido');
  }
}

ApprovalTone documentationTone(String state) {
  switch (state) {
    case 'APPROVED':
      return ApprovalTone.success;
    case 'REJECTED':
      return ApprovalTone.danger;
    case 'NOT_REQUIRED':
    case 'REMOVED':
      return ApprovalTone.muted;
    default:
      return ApprovalTone.waiting;
  }
}

String paymentLabel(String state) {
  switch (state) {
    case 'PAID':
      return tr('Payment completed', 'Pago completado');
    case 'FAILED':
      return tr('Payment failed', 'Pago fallido');
    case 'REFUNDED':
      return tr('Refunded', 'Reembolsado');
    case 'CANCELLED':
      return tr('Payment cancelled', 'Pago cancelado');
    case 'PENDING':
      return tr('Pending payment', 'Pago pendiente');
    default:
      return tr('Not required (free)', 'No requerido (gratis)');
  }
}

ApprovalTone paymentTone(String state) {
  switch (state) {
    case 'PAID':
      return ApprovalTone.success;
    case 'FAILED':
    case 'CANCELLED':
      return ApprovalTone.danger;
    case 'NOT_REQUIRED':
    case 'REFUNDED':
      return ApprovalTone.muted;
    default:
      return ApprovalTone.waiting;
  }
}

/// BR-UAT-V7-005: the overall result from the four parts (matrix in the
/// UAT document). Decisions are APPROVED / REJECTED / PENDING /
/// NOT_REQUIRED.
String overallRegistrationLabel({
  required String status,
  required String promoter,
  required String trainer,
  required String documentation,
  required String payment,
}) {
  final s = status.toUpperCase();
  if (s == 'WITHDRAWN') return tr('Withdrawn', 'Retirado');
  if (s.startsWith('PENDING_GUARDIAN')) {
    return tr('Pending guardian verification', 'Pendiente de verificación del tutor');
  }
  if (promoter == 'REJECTED' || trainer == 'REJECTED' || s == 'REJECTED') {
    return tr('Participation rejected', 'Participación rechazada');
  }
  final promoterOk = promoter == 'APPROVED';
  final trainerOk = trainer == 'APPROVED' || trainer == 'NOT_REQUIRED';
  if (!promoterOk && !trainerOk) return tr('Pending review', 'Por revisar');
  if (promoterOk && !trainerOk) {
    return tr('Pending trainer approval', 'Pendiente de aprobación del entrenador');
  }
  if (!promoterOk) {
    return tr('Pending promoter approval', 'Pendiente de aprobación del promotor');
  }
  final docsMissing = documentation == 'MISSING' || documentation == 'REJECTED';
  final docsReview = documentation == 'PENDING_REVIEW';
  final unpaid = payment == 'PENDING' || payment == 'FAILED' || payment == 'CANCELLED';
  if ((docsMissing || docsReview) && unpaid) {
    return tr(
      'Incomplete – documentation and payment pending',
      'Incompleto – documentación y pago pendientes',
    );
  }
  if (docsMissing) {
    return tr('Incomplete – pending documentation', 'Incompleto – documentación pendiente');
  }
  if (docsReview) {
    return tr(
      'Incomplete – documentation pending review',
      'Incompleto – documentación en revisión',
    );
  }
  if (unpaid) return tr('Incomplete – pending payment', 'Incompleto – pago pendiente');
  return tr('Registration complete', 'Inscripción completa');
}

ApprovalTone overallRegistrationTone(String label) {
  final complete = <String>{
    tr('Registration complete', 'Inscripción completa'),
  };
  final rejected = <String>{
    tr('Participation rejected', 'Participación rechazada'),
  };
  if (complete.contains(label)) return ApprovalTone.success;
  if (rejected.contains(label)) return ApprovalTone.danger;
  if (label == tr('Withdrawn', 'Retirado')) return ApprovalTone.muted;
  return ApprovalTone.waiting;
}

/// BR-UAT-V7-005: the four parts shown together, in every profile view.
class RegistrationProgressRows extends StatelessWidget {
  const RegistrationProgressRows({
    super.key,
    required this.promoterLabel,
    required this.promoter,
    required this.trainerLabel,
    required this.trainer,
    required this.documentation,
    required this.payment,
  });

  final String promoterLabel;
  final String promoter;
  final String trainerLabel;
  final String trainer;
  final String documentation;
  final String payment;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecisionRow(
          label: promoterLabel,
          value: decisionText(promoter),
          tone: toneForDecision(promoter),
        ),
        DecisionRow(
          label: trainerLabel,
          value: decisionText(trainer),
          tone: toneForDecision(trainer),
        ),
        DecisionRow(
          label: tr('Documentation', 'Documentación'),
          value: documentationLabel(documentation),
          tone: documentationTone(documentation),
        ),
        DecisionRow(
          label: tr('Payment', 'Pago'),
          value: paymentLabel(payment),
          tone: paymentTone(payment),
        ),
      ],
    );
  }
}

/// EN / ES label for one party's decision.
String decisionText(String decision) {
  switch (decision.toUpperCase()) {
    case 'APPROVED':
      return tr('Approved', 'Aprobado');
    case 'REJECTED':
    case 'DECLINED':
      return tr('Rejected', 'Rechazado');
    case 'NOT_REQUIRED':
      return tr('Not required', 'No requerido');
    case 'ACCEPTED':
      return tr('Accepted', 'Aceptado');
    case 'CHANGES_REQUESTED':
      return tr('Changes requested', 'Cambios solicitados');
    default:
      return tr('Pending', 'Pendiente');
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
          const SizedBox(width: 8),
          // V7-001: a long status wraps inside its chip instead of
          // squeezing the label.
          Flexible(
            child: Align(
              alignment: Alignment.centerRight,
              child: ApprovalStatusChip(label: value, tone: tone),
            ),
          ),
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
    // V7-002 / V7-003: only real links are loaded; a broken or missing
    // photo shows the initials instead of an empty circle.
    final initialsView = Center(
      child: Text(
        initials,
        style: const TextStyle(
          color: AppColors.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    final url = photoUrl.trim();
    return SizedBox(
      width: radius * 2,
      height: radius * 2,
      child: ClipOval(
        child: ColoredBox(
          color: AppColors.primarySoft,
          child: url.startsWith('http')
              ? Image.network(
                  url,
                  fit: BoxFit.cover,
                  width: radius * 2,
                  height: radius * 2,
                  errorBuilder: (_, __, ___) => initialsView,
                )
              : initialsView,
        ),
      ),
    );
  }
}
