import 'package:flutter/material.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../models/safety_report.dart';
import '../services/safety_service.dart';

class ModerationQueueScreen extends StatefulWidget {
  const ModerationQueueScreen({super.key, this.embedded = false});

  /// Inside the Safety hub tabs: no second app bar.
  final bool embedded;

  @override
  State<ModerationQueueScreen> createState() => _ModerationQueueScreenState();
}

class _ModerationQueueScreenState extends State<ModerationQueueScreen> {
  final _service = SafetyService();
  late Future<List<SafetyReport>> _future = _service.reports();

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  void _refresh() => setState(() => _future = _service.reports());

  Future<void> _review(SafetyReport report, String action) async {
    await _service.review(reportId: report.reportId, action: action);
    if (mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: widget.embedded
          ? null
          : AppBar(
              title: BrioText(tr('Safety review', 'Revisión de seguridad')),
            ),
      body: FutureBuilder<List<SafetyReport>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.goldDark),
            );
          }
          if (snapshot.hasError) {
            return _StateMessage(
              icon: Icons.shield_outlined,
              title: tr(
                'Could not load reports',
                'No se pudieron cargar los reportes',
              ),
              action: _refresh,
            );
          }
          final reports = snapshot.data ?? const [];
          if (reports.isEmpty) {
            return _StateMessage(
              icon: Icons.verified_user_outlined,
              title: tr('No open reports', 'No hay reportes abiertos'),
              subtitle: tr(
                'The BRIMX community queue is clear.',
                'La cola de la comunidad BRIMX está al día.',
              ),
              action: _refresh,
            );
          }
          return RefreshIndicator(
            onRefresh: () async {
              _refresh();
              await _future;
            },
            child: ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: reports.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final report = reports[index];
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.flag_outlined,
                              color: AppColors.goldDark,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: BrioText(
                                report.reasonCode.replaceAll('_', ' '),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            Chip(label: BrioText(report.targetType)),
                          ],
                        ),
                        if (report.details?.isNotEmpty == true) ...[
                          const SizedBox(height: 10),
                          BrioText(report.details!),
                        ],
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton(
                              onPressed: () => _review(report, 'DISMISS'),
                              child: BrioText(tr('Dismiss', 'Descartar')),
                            ),
                            OutlinedButton(
                              onPressed: () => _review(report, 'WARN'),
                              child: BrioText(
                                tr('Warn account', 'Advertir a la cuenta'),
                              ),
                            ),
                            FilledButton(
                              onPressed: () => _review(report, 'HIDE_CONTENT'),
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.goldDark,
                              ),
                              child: BrioText(
                                tr('Hide content', 'Ocultar contenido'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _StateMessage extends StatelessWidget {
  const _StateMessage({
    required this.icon,
    required this.title,
    required this.action,
    this.subtitle,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: AppColors.goldDark),
          const SizedBox(height: 14),
          BrioText(
            title,
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 8),
            BrioText(subtitle!, textAlign: TextAlign.center),
          ],
          const SizedBox(height: 18),
          OutlinedButton(
            onPressed: action,
            child: BrioText(tr('Refresh', 'Actualizar')),
          ),
        ],
      ),
    ),
  );
}
