import 'package:flutter/material.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../models/safety_report.dart';
import '../services/safety_service.dart';

Future<bool?> showReportContentSheet(
  BuildContext context, {
  required SafetyTargetType targetType,
  required String targetId,
  Map<String, dynamic>? targetContext,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ReportContentSheet(
      targetType: targetType,
      targetId: targetId,
      targetContext: targetContext,
    ),
  );
}

class _ReportContentSheet extends StatefulWidget {
  const _ReportContentSheet({
    required this.targetType,
    required this.targetId,
    this.targetContext,
  });

  final SafetyTargetType targetType;
  final String targetId;
  final Map<String, dynamic>? targetContext;

  @override
  State<_ReportContentSheet> createState() => _ReportContentSheetState();
}

class _ReportContentSheetState extends State<_ReportContentSheet> {
  final _details = TextEditingController();
  final _service = SafetyService();
  SafetyReason? _reason;
  bool _submitting = false;

  @override
  void dispose() {
    _details.dispose();
    _service.dispose();
    super.dispose();
  }

  String _label(SafetyReason reason) => switch (reason) {
    SafetyReason.harassment => tr(
      'Harassment or bullying',
      'Acoso o intimidación',
    ),
    SafetyReason.spam => tr('Spam', 'Contenido no deseado'),
    SafetyReason.hate => tr('Hate speech', 'Discurso de odio'),
    SafetyReason.violence => tr('Violence or threats', 'Violencia o amenazas'),
    SafetyReason.impersonation => tr(
      'Impersonation',
      'Suplantación de identidad',
    ),
    SafetyReason.sexualContent => tr('Sexual content', 'Contenido sexual'),
    SafetyReason.minorSafety => tr('Minor safety', 'Seguridad de menores'),
    SafetyReason.scam => tr('Scam or fraud', 'Estafa o fraude'),
    SafetyReason.other => tr('Something else', 'Otro motivo'),
  };

  Future<void> _submit() async {
    if (_reason == null || _submitting) return;
    setState(() => _submitting = true);
    try {
      await _service.report(
        targetType: widget.targetType,
        targetId: widget.targetId,
        reason: _reason!,
        details: _details.text,
        targetContext: widget.targetContext,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: BrioText(translateUi(error.toString()))),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          8,
          24,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BrioText(
              tr('Report to BRIO', 'Reportar a BRIO'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            BrioText(
              tr(
                'Choose the reason that best describes the problem.',
                'Elige el motivo que mejor describe el problema.',
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<SafetyReason>(
              initialValue: _reason,
              decoration: InputDecoration(labelText: tr('Reason', 'Motivo')),
              items: SafetyReason.values
                  .map(
                    (reason) => DropdownMenuItem(
                      value: reason,
                      child: BrioText(_label(reason)),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setState(() => _reason = value),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _details,
              maxLength: 2000,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: tr(
                  'Additional details (optional)',
                  'Detalles adicionales (opcional)',
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _reason == null || _submitting ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.goldDark,
                ),
                child: BrioText(
                  _submitting
                      ? tr('Sending…', 'Enviando…')
                      : tr('Submit report', 'Enviar reporte'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
