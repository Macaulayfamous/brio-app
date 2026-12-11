import '../../../core/ui/brio_ui.dart';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../models/guardian_compliance.dart';
import '../services/guardian_compliance_service.dart';

import '../../../core/localization/app_locale.dart';

class GuardianComplianceScreen extends StatefulWidget {
  const GuardianComplianceScreen({
    required this.eventId,
    required this.registrationId,
    required this.organizerMode,
    super.key,
  });

  final String eventId;
  final String registrationId;
  final bool organizerMode;

  @override
  State<GuardianComplianceScreen> createState() =>
      _GuardianComplianceScreenState();
}

class _GuardianComplianceScreenState extends State<GuardianComplianceScreen> {
  late final GuardianComplianceService _service;
  GuardianCompliance? _compliance;
  bool _busy = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = GuardianComplianceService();
    _load();
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final compliance = await _service.getStatus(
        eventId: widget.eventId,
        registrationId: widget.registrationId,
      );
      if (mounted)
        setState(() {
          _compliance = compliance;
          _busy = false;
          _error = null;
        });
    } catch (error) {
      if (mounted)
        setState(() {
          _busy = false;
          _error = error.toString();
        });
    }
  }

  Future<void> _upload() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const <String>['pdf', 'jpg', 'jpeg', 'png', 'webp'],
    );
    final path = result?.files.single.path;
    if (path == null) return;
    final extension = path.split('.').last.toLowerCase();
    final contentType = <String, String>{
      'pdf': 'application/pdf',
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'webp': 'image/webp',
    }[extension];
    if (contentType == null) return;
    setState(() => _busy = true);
    try {
      await _service.upload(
        eventId: widget.eventId,
        registrationId: widget.registrationId,
        file: File(path),
        contentType: contentType,
      );
      await _load();
    } catch (error) {
      if (mounted)
        setState(() {
          _busy = false;
          _error = error.toString();
        });
    }
  }

  Future<void> _review(String decision) async {
    var reason = '';
    if (decision != 'APPROVED') {
      final controller = TextEditingController();
      final submitted = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: BrioText(
            decision == 'REJECTED'
                ? 'Reject guardian ID'
                : 'Request a clearer document',
          ),
          content: TextField(
            controller: controller,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: translateUi('Reason'),
              border: OutlineInputBorder(),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const BrioText('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const BrioText('Confirm'),
            ),
          ],
        ),
      );
      controller.dispose();
      if (submitted == null || submitted.length < 3) return;
      reason = submitted;
    }
    setState(() => _busy = true);
    await _service.review(
      eventId: widget.eventId,
      registrationId: widget.registrationId,
      decision: decision,
      reason: reason,
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final status = _compliance?.status ?? 'NOT_SUBMITTED';
    return Scaffold(
      appBar: AppBar(title: const BrioText('Guardian verification')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: <Color>[AppColors.navy, AppColors.primary],
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  Icons.family_restroom_rounded,
                  color: AppColors.white,
                  size: 34,
                ),
                SizedBox(height: 14),
                BrioText(
                  'Protecting young fighters',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 8),
                BrioText(
                  'Guardian consent and identification are stored privately and reviewed only for event safety.',
                  style: TextStyle(color: Color(0xFFD7D4C9), height: 1.45),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          ListTile(
            contentPadding: const EdgeInsets.all(16),
            tileColor: AppColors.goldSoft,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: const BorderSide(color: AppColors.goldBorder),
            ),
            leading: const Icon(
              Icons.verified_user_outlined,
              color: AppColors.goldDark,
            ),
            title: const BrioText(
              'Guardian ID status',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: BrioText(status.replaceAll('_', ' ')),
          ),
          if (_compliance?.reviewReason?.isNotEmpty == true) ...<Widget>[
            const SizedBox(height: 12),
            BrioText(
              tr(
                'Review note: ${_compliance!.reviewReason}',
                'Nota de revisión: ${_compliance!.reviewReason}',
              ),
            ),
          ],
          if (_error != null) ...<Widget>[
            const SizedBox(height: 12),
            BrioText(_error!, style: const TextStyle(color: AppColors.error)),
          ],
          const SizedBox(height: 20),
          if (_busy) const LinearProgressIndicator(color: AppColors.primary),
          if (!_busy && !widget.organizerMode)
            FilledButton.icon(
              onPressed: _upload,
              icon: const Icon(Icons.upload_file_rounded),
              label: BrioOneLine(
                status == 'NOT_SUBMITTED'
                    ? 'Upload guardian ID'
                    : 'Replace guardian ID',
              ),
            ),
          if (!_busy && widget.organizerMode && status == 'PENDING_REVIEW')
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                if (_compliance?.viewUrl?.isNotEmpty == true)
                  OutlinedButton.icon(
                    onPressed: () => launchUrl(
                      Uri.parse(_compliance!.viewUrl!),
                      mode: LaunchMode.externalApplication,
                    ),
                    icon: const Icon(Icons.visibility_outlined),
                    label: const BrioOneLine('View private ID'),
                  ),
                FilledButton(
                  onPressed: () => _review('APPROVED'),
                  child: const BrioText('Approve'),
                ),
                OutlinedButton(
                  onPressed: () => _review('RESUBMISSION_REQUIRED'),
                  child: const BrioText('Request again'),
                ),
                TextButton(
                  onPressed: () => _review('REJECTED'),
                  child: const BrioText(
                    'Reject',
                    style: TextStyle(color: AppColors.error),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
