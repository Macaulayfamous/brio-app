import '../../../core/ui/brio_ui.dart';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../trainer/widgets/approval_widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../models/event_document.dart';
import '../services/event_document_service.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/widgets/app_snackbar.dart';

class EventDocumentsScreen extends StatefulWidget {
  const EventDocumentsScreen({
    required this.eventId,
    this.registrationId,
    this.organizerMode = false,
    super.key,
  });
  final String eventId;
  final String? registrationId;
  final bool organizerMode;
  @override
  State<EventDocumentsScreen> createState() => _EventDocumentsScreenState();
}

class _EventDocumentsScreenState extends State<EventDocumentsScreen> {
  late final EventDocumentService _service;
  List<EventDocument>? _forms;
  List<RegistrationDocument>? _submissions;
  String? _error;
  @override
  void initState() {
    super.initState();
    _service = EventDocumentService();
    _load();
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final forms = await _service.eventDocuments(widget.eventId);
      final submissions = widget.registrationId == null
          ? <RegistrationDocument>[]
          : await _service.submissions(widget.eventId, widget.registrationId!);
      if (mounted)
        setState(() {
          _forms = forms;
          _submissions = submissions;
          _error = null;
        });
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    }
  }

  Future<({List<int> bytes, String type})?> _pick() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
      withData: true,
    );
    final file = result?.files.single;
    if (file?.bytes == null) return null;
    final types = {
      'pdf': 'application/pdf',
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'webp': 'image/webp',
    };
    return (
      bytes: file!.bytes!,
      type: types[(file.extension ?? '').toLowerCase()]!,
    );
  }

  Future<void> _createForm() async {
    final title = TextEditingController();
    final instructions = TextEditingController();
    var required = true;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const BrioText('Add event document'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                decoration: InputDecoration(
                  labelText: translateUi('Document title'),
                ),
              ),
              TextField(
                controller: instructions,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: translateUi('Instructions'),
                ),
              ),
              SwitchListTile(
                value: required,
                onChanged: (value) => setDialogState(() => required = value),
                title: const BrioText('Required for registration'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const BrioText('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const BrioText('Choose file'),
            ),
          ],
        ),
      ),
    );
    if (accepted != true || title.text.trim().isEmpty) return;
    final file = await _pick();
    if (file == null) return;
    await _service.uploadEventDocument(
      eventId: widget.eventId,
      title: title.text.trim(),
      instructions: instructions.text.trim(),
      required: required,
      category: 'REGISTRATION_FORM',
      bytes: Uint8List.fromList(file.bytes),
      contentType: file.type,
    );
    await _load();
  }

  /// Submission ids with a request in flight (buttons are disabled).
  final Set<String> _busy = <String>{};

  void _snack(String message) {
    if (!mounted) return;
    AppSnackbar.auto(context, message: message);
  }

  Future<void> _submit(EventDocument form) async {
    final file = await _pick();
    if (file == null || widget.registrationId == null) return;
    setState(() => _busy.add(form.documentId));
    try {
      await _service.uploadSubmission(
        eventId: widget.eventId,
        registrationId: widget.registrationId!,
        eventDocumentId: form.documentId,
        bytes: Uint8List.fromList(file.bytes),
        contentType: file.type,
      );
      _snack(tr('Document sent for review.', 'Documento enviado a revisión.'));
    } catch (error) {
      _snack('$error');
    } finally {
      if (mounted) setState(() => _busy.remove(form.documentId));
    }
    await _load();
  }

  /// V7-004: uploaded files that answer no listed form (a general record,
  /// or the answer to a form that was later removed). They are still the
  /// boxer's files, so the promoter can review them here too.
  List<RegistrationDocument> get _otherSubmissions {
    final formIds = (_forms ?? const <EventDocument>[])
        .map((f) => f.documentId)
        .toSet();
    return (_submissions ?? const <RegistrationDocument>[])
        .where((s) => !formIds.contains(s.eventDocumentId))
        .toList();
  }

  RegistrationDocument? _submissionFor(String documentId) {
    for (final item in _submissions ?? const <RegistrationDocument>[]) {
      if (item.eventDocumentId == documentId) return item;
    }
    return null;
  }

  /// PR-UAT-V4-002: the promoter either approves or rejects. Rejecting needs
  /// a reason (shown to the boxer) and a confirmation.
  Future<void> _review(RegistrationDocument submission, String status) async {
    var reason = '';
    if (status == 'REJECTED') {
      final controller = TextEditingController();
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: BrioText(tr('Reject document?', '¿Rechazar documento?')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BrioText(
                  tr(
                    'The boxer will see this reason and can upload a new file.',
                    'El boxeador verá este motivo y podrá subir un archivo nuevo.',
                  ),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: controller,
                  maxLines: 3,
                  maxLength: 500,
                  onChanged: (_) => setDialogState(() {}),
                  decoration: InputDecoration(
                    labelText: tr('Reason', 'Motivo'),
                    hintText: tr(
                      'Explain what must be corrected',
                      'Explica qué se debe corregir',
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: BrioText(tr('Cancel', 'Cancelar')),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.error),
                onPressed: controller.text.trim().isEmpty
                    ? null
                    : () => Navigator.pop(context, true),
                child: BrioText(tr('Reject', 'Rechazar')),
              ),
            ],
          ),
        ),
      );
      reason = controller.text.trim();
      controller.dispose();
      if (accepted != true || reason.isEmpty) return;
    }
    setState(() => _busy.add(submission.submissionId));
    try {
      await _service.review(
        eventId: widget.eventId,
        registrationId: widget.registrationId!,
        submissionId: submission.submissionId,
        status: status,
        reason: reason,
      );
      _snack(
        status == 'APPROVED'
            ? tr('Document approved.', 'Documento aprobado.')
            : tr('Document rejected.', 'Documento rechazado.'),
      );
    } catch (error) {
      _snack('$error');
    } finally {
      if (mounted) setState(() => _busy.remove(submission.submissionId));
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: BrioText(
        widget.organizerMode ? 'Event documents' : 'Registration documents',
        style: const TextStyle(fontWeight: FontWeight.w900),
      ),
    ),
    floatingActionButton: widget.organizerMode
        ? FloatingActionButton.extended(
            onPressed: _createForm,
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.white,
            icon: const Icon(Icons.upload_file_rounded),
            label: const BrioText('Add document'),
          )
        : null,
    body: _forms == null && _error == null
        ? const _DocumentSkeleton()
        : _error != null
        ? Center(child: BrioText(_error!))
        : RefreshIndicator(
            onRefresh: _load,
            color: AppColors.goldDark,
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
              itemCount: _forms!.length + _otherSubmissions.length,
              itemBuilder: (_, index) {
                if (index >= _forms!.length) {
                  final other = _otherSubmissions[index - _forms!.length];
                  return _UploadedFileCard(
                    submission: other,
                    canReview: widget.organizerMode,
                    busy: _busy.contains(other.submissionId),
                    onApprove: () => _review(other, 'APPROVED'),
                    onReject: () => _review(other, 'REJECTED'),
                  );
                }
                final form = _forms![index];
                final submission = _submissionFor(form.documentId);
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const CircleAvatar(
                              backgroundColor: AppColors.goldSoft,
                              child: Icon(
                                Icons.description_outlined,
                                color: AppColors.goldDark,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  BrioText(
                                    form.title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  BrioText(
                                    form.required ? 'Required' : 'Optional',
                                    style: const TextStyle(
                                      color: AppColors.goldDark,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (widget.organizerMode &&
                                widget.registrationId == null)
                              IconButton(
                                onPressed: () async {
                                  await _service.deleteEventDocument(
                                    widget.eventId,
                                    form.documentId,
                                  );
                                  await _load();
                                },
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: AppColors.error,
                                ),
                              ),
                          ],
                        ),
                        if (form.instructions.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: BrioText(
                              form.instructions,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                height: 1.4,
                              ),
                            ),
                          ),
                        const SizedBox(height: 12),
                        if (form.downloadUrl != null)
                          TextButton.icon(
                            onPressed: () => launchUrl(
                              Uri.parse(form.downloadUrl!),
                              mode: LaunchMode.externalApplication,
                            ),
                            icon: const Icon(Icons.download_rounded),
                            label: const BrioOneLine(
                              'Open / download original form',
                            ),
                          ),
                        if (submission != null) ...[
                          _StatusLine(submission: submission),
                          const SizedBox(height: 8),
                        ] else if (widget.registrationId != null) ...[
                          // V7-004: nothing uploaded yet, so there is
                          // nothing to approve or reject.
                          Row(
                            children: [
                              const Icon(
                                Icons.upload_file_outlined,
                                size: 16,
                                color: AppColors.textMuted,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: BrioText(
                                  tr('Not uploaded yet', 'Aún no se ha subido'),
                                  style: const TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (!widget.organizerMode &&
                            widget.registrationId != null &&
                            submission?.status != 'APPROVED')
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _busy.contains(form.documentId)
                                  ? null
                                  : () => _submit(form),
                              icon: const Icon(Icons.upload_rounded),
                              label: BrioOneLine(
                                submission == null
                                    ? tr(
                                        'Upload completed form',
                                        'Subir formulario completado',
                                      )
                                    : submission.status == 'REJECTED' ||
                                          submission.status ==
                                              'RESUBMISSION_REQUIRED'
                                    ? tr('Upload a new file', 'Subir un archivo nuevo')
                                    : tr('Replace file', 'Reemplazar archivo'),
                              ),
                            ),
                          ),
                        if (widget.organizerMode && submission != null)
                          Wrap(
                            spacing: 8,
                            children: [
                              if (submission.downloadUrl != null)
                                TextButton.icon(
                                  onPressed: () => launchUrl(
                                    Uri.parse(submission.downloadUrl!),
                                    mode: LaunchMode.externalApplication,
                                  ),
                                  icon: const Icon(Icons.visibility_outlined),
                                  label: BrioOneLine(
                                    tr('Review file', 'Revisar archivo'),
                                  ),
                                ),
                            ],
                          ),
                        // V6-003: same full-width Approve / Reject pair as
                        // the registration review.
                        if (widget.organizerMode &&
                            submission != null &&
                            submission.isAwaitingReview) ...[
                          const SizedBox(height: 8),
                          ApproveRejectButtons(
                            busy: _busy.contains(submission.submissionId),
                            onApprove: () => _review(submission, 'APPROVED'),
                            onReject: () => _review(submission, 'REJECTED'),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
  );
}

/// V7-004: a boxer's file that answers no listed form, with the same
/// review controls as a form answer.
class _UploadedFileCard extends StatelessWidget {
  const _UploadedFileCard({
    required this.submission,
    required this.canReview,
    required this.busy,
    required this.onApprove,
    required this.onReject,
  });

  final RegistrationDocument submission;
  final bool canReview;
  final bool busy;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final name = (submission.fileName ?? '').trim();
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CircleAvatar(
                  backgroundColor: AppColors.goldSoft,
                  child: Icon(
                    Icons.insert_drive_file_outlined,
                    color: AppColors.goldDark,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      BrioText(
                        name.isEmpty
                            ? tr('Uploaded document', 'Documento subido')
                            : name,
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                      BrioText(
                        tr('Uploaded by the boxer', 'Subido por el boxeador'),
                        style: const TextStyle(
                          color: AppColors.goldDark,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _StatusLine(submission: submission),
            if (submission.downloadUrl != null) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => launchUrl(
                  Uri.parse(submission.downloadUrl!),
                  mode: LaunchMode.externalApplication,
                ),
                icon: const Icon(Icons.visibility_outlined),
                label: BrioOneLine(tr('Review file', 'Revisar archivo')),
              ),
            ],
            if (canReview && submission.isAwaitingReview) ...[
              const SizedBox(height: 8),
              ApproveRejectButtons(
                busy: busy,
                onApprove: onApprove,
                onReject: onReject,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DocumentSkeleton extends StatelessWidget {
  const _DocumentSkeleton();
  @override
  Widget build(BuildContext context) => ListView.builder(
    itemCount: 5,
    padding: const EdgeInsets.all(16),
    itemBuilder: (_, __) => Container(
      height: 120,
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(16),
      ),
    ),
  );
}

/// Status of an uploaded form, plus the promoter's reason when rejected.
class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.submission});

  final RegistrationDocument submission;

  @override
  Widget build(BuildContext context) {
    final status = submission.status;
    final (Color color, IconData icon, String label) = switch (status) {
      'APPROVED' => (
        Colors.green.shade700,
        Icons.check_circle_rounded,
        tr('Approved', 'Aprobado'),
      ),
      'REJECTED' => (
        AppColors.error,
        Icons.cancel_rounded,
        tr('Rejected', 'Rechazado'),
      ),
      _ => (
        AppColors.goldDark,
        Icons.schedule_rounded,
        tr('Pending review', 'Pendiente de revisión'),
      ),
    };
    final reason = (submission.reviewReason ?? '').trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            BrioText(
              label,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        if (reason.isNotEmpty && status != 'APPROVED')
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.error.withValues(alpha: 0.2)),
            ),
            child: BrioText(
              tr('Reason: $reason', 'Motivo: $reason'),
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
      ],
    );
  }
}
