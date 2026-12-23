import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/localization/app_locale.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/ui/brio_ui.dart';
import '../../../core/widgets/app_snackbar.dart';
import 'event_documents_screen.dart';

/// Promoter "Safety": boxer documents across all events, each tied to
/// Event + Boxer + Document type, filterable by event, boxer and status
/// (PR-UAT-011), plus a document report (PR-UAT-V4-003).
///
/// Rules: boxers upload their own documents; promoters open them and
/// approve or reject (PR-UAT-V4-002). Rejected documents leave the active
/// "To review" list but stay on record under "Rejected".
///
/// The Reports tab used to show the staff content-moderation queue, which
/// promoters and trainers are not allowed to read, so it always failed.
class SafetyHubScreen extends StatelessWidget {
  const SafetyHubScreen({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: BrioText(tr('Safety', 'Seguridad')),
        bottom: TabBar(
          labelColor: AppColors.primary,
          indicatorColor: AppColors.brandGold,
          tabs: [
            Tab(text: tr('Documents', 'Documentos')),
            Tab(text: tr('Reports', 'Reportes')),
          ],
        ),
      ),
      body: const _SafetyData(),
    ),
  );
}

/// Loads the promoter's submissions once and feeds both tabs.
class _SafetyData extends StatefulWidget {
  const _SafetyData();

  @override
  State<_SafetyData> createState() => _SafetyDataState();
}

class _SafetyDataState extends State<_SafetyData> {
  final _api = ApiClient();
  List<Map<String, dynamic>>? _rows;
  List<Map<String, dynamic>> _events = const [];
  // BR-UAT-006: the organizer's own files, shown apart from boxer documents.
  List<Map<String, dynamic>> _eventDocs = const [];
  bool _failed = false;
  String? _policyEn;
  String? _policyEs;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _api.close();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final token = (await SessionService.getIdToken())?.trim() ?? '';
      final r = await _api.get(
        '${ApiEndpoints.baseUrl}/organizer/document-submissions',
        accessToken: token,
      );
      List<Map<String, dynamic>> list(Object? v) => v is List
          ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[];
      if (!mounted) return;
      setState(() {
        _rows = list(r['submissions']);
        _events = list(r['events']);
        _eventDocs = list(r['eventDocuments']);
        _failed = false;
        final policy = r['retentionPolicy'];
        if (policy is Map) {
          _policyEn = '${policy['en'] ?? ''}';
          _policyEs = '${policy['es'] ?? ''}';
        }
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _open(Map<String, dynamic> r) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => EventDocumentsScreen(
          eventId: '${r['eventId']}',
          registrationId: '${r['registrationId']}',
          organizerMode: true,
        ),
      ),
    );
    await _load();
  }

  /// GT-UAT-012: documents of a cancelled event can be removed by hand.
  Future<void> _delete(Map<String, dynamic> r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: BrioText(tr('Delete this document?', '¿Eliminar este documento?')),
        content: BrioText(
          tr(
            'The event was cancelled. The file is deleted permanently and cannot be recovered.',
            'El evento fue cancelado. El archivo se elimina de forma permanente y no se puede recuperar.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: BrioText(tr('Cancel', 'Cancelar')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: BrioText(tr('Delete', 'Eliminar')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      final token = (await SessionService.getIdToken())?.trim() ?? '';
      await _api.delete(
        '${ApiEndpoints.baseUrl}/events/${Uri.encodeComponent('${r['eventId']}')}'
        '/registrations/${Uri.encodeComponent('${r['registrationId']}')}'
        '/documents/${Uri.encodeComponent('${r['submissionId']}')}',
        accessToken: token,
      );
      if (!mounted) return;
      setState(() {
        _rows = [
          for (final row in _rows ?? const <Map<String, dynamic>>[])
            if (row['submissionId'] != r['submissionId']) row,
        ];
      });
      AppSnackbar.success(
        context,
        message: tr('Document deleted.', 'Documento eliminado.'),
      );
    } on ApiException catch (error) {
      if (mounted) AppSnackbar.error(context, message: translateUi(error.message));
    } catch (_) {
      if (mounted) {
        AppSnackbar.error(
          context,
          message: tr('Could not delete the document.', 'No se pudo eliminar el documento.'),
        );
      }
    }
  }

  Widget? _policy() {
    final en = (_policyEn ?? '').trim();
    if (en.isEmpty) return null;
    return RetentionPolicyNote(text: tr(en, (_policyEs ?? '').trim().isEmpty ? en : _policyEs!));
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    Widget body(Widget Function(List<Map<String, dynamic>> rows) child) {
      if (_failed && rows == null) {
        return Center(
          child: BrioEmptyState(
            icon: Icons.cloud_off_rounded,
            title: tr(
              'Could not load documents',
              'No se pudieron cargar los documentos',
            ),
            actionLabel: tr('Try again', 'Reintentar'),
            onAction: _load,
          ),
        );
      }
      if (rows == null) {
        return const Center(child: CircularProgressIndicator(strokeWidth: 2));
      }
      return child(rows);
    }

    return TabBarView(
      children: [
        body(
          (rows) => _DocumentsTab(
            rows: rows,
            events: _events,
            eventDocuments: _eventDocs,
            onRefresh: _load,
            onOpen: _open,
            onDelete: _delete,
            policy: _policy(),
          ),
        ),
        body(
          (rows) => _ReportsTab(
            rows: rows,
            events: _events,
            onRefresh: _load,
            onOpen: _open,
            policy: _policy(),
          ),
        ),
      ],
    );
  }
}

enum _Bucket { toReview, approved, rejected }

_Bucket _bucketOf(Map<String, dynamic> r) =>
    switch ('${r['status']}'.toUpperCase()) {
      'APPROVED' => _Bucket.approved,
      'REJECTED' => _Bucket.rejected,
      _ => _Bucket.toReview, // PENDING_REVIEW and older RESUBMISSION_REQUIRED
    };

({String label, Color color}) _bucketStyle(_Bucket b) => switch (b) {
  _Bucket.approved => (
    label: tr('Approved', 'Aprobado'),
    color: AppColors.success,
  ),
  _Bucket.rejected => (
    label: tr('Rejected', 'Rechazado'),
    color: AppColors.error,
  ),
  _Bucket.toReview => (
    label: tr('To review', 'Por revisar'),
    color: AppColors.primary,
  ),
};

class _DocumentsTab extends StatefulWidget {
  const _DocumentsTab({
    required this.rows,
    required this.events,
    required this.eventDocuments,
    required this.onRefresh,
    required this.onOpen,
    required this.onDelete,
    this.policy,
  });

  final List<Map<String, dynamic>> rows;
  final List<Map<String, dynamic>> events;
  final List<Map<String, dynamic>> eventDocuments;
  final Future<void> Function() onRefresh;
  final Future<void> Function(Map<String, dynamic> row) onOpen;
  final Future<void> Function(Map<String, dynamic> row) onDelete;
  final Widget? policy;

  @override
  State<_DocumentsTab> createState() => _DocumentsTabState();
}

class _DocumentsTabState extends State<_DocumentsTab> {
  String? _eventId;
  String? _boxerId;
  _Bucket _bucket = _Bucket.toReview;

  @override
  Widget build(BuildContext context) {
    final rows = widget.rows;
    final boxers = <String, String>{
      for (final r in rows)
        '${r['boxerUserId']}':
            '${r['boxerName'] ?? tr('Unnamed boxer', 'Boxeador sin nombre')}',
    };
    final scoped = rows
        .where((r) => _eventId == null || r['eventId'] == _eventId)
        .where((r) => _boxerId == null || r['boxerUserId'] == _boxerId)
        .toList();
    int count(_Bucket b) => scoped.where((r) => _bucketOf(r) == b).length;
    final visible = scoped.where((r) => _bucketOf(r) == _bucket).toList();
    final eventDocs = widget.eventDocuments
        .where((d) => _eventId == null || d['eventId'] == _eventId)
        .toList();

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String?>(
                  initialValue: _eventId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: tr('Event', 'Evento')),
                  items: [
                    DropdownMenuItem(
                      value: null,
                      child: BrioText(tr('All events', 'Todos los eventos')),
                    ),
                    for (final e in widget.events)
                      DropdownMenuItem(
                        value: '${e['eventId']}',
                        child: BrioText(
                          '${e['eventName']}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() => _eventId = v),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String?>(
                  initialValue: _boxerId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: tr('Boxer', 'Boxeador'),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: null,
                      child: BrioText(tr('All boxers', 'Todos')),
                    ),
                    for (final b in boxers.entries)
                      DropdownMenuItem(
                        value: b.key,
                        child: BrioText(
                          b.value,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() => _boxerId = v),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _EventDocumentsTile(documents: eventDocs),
          const SizedBox(height: 14),
          SegmentedButton<_Bucket>(
            showSelectedIcon: false,
            segments: [
              for (final b in _Bucket.values)
                ButtonSegment(
                  value: b,
                  label: BrioOneLine('${_bucketStyle(b).label} (${count(b)})'),
                ),
            ],
            selected: {_bucket},
            onSelectionChanged: (v) => setState(() => _bucket = v.first),
          ),
          const SizedBox(height: 10),
          BrioText(
            tr(
              'Boxers upload their documents. Open one to approve or reject it.',
              'Los boxeadores suben sus documentos. Abre uno para aprobarlo o rechazarlo.',
            ),
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          if (widget.policy != null) ...[
            const SizedBox(height: 10),
            widget.policy!,
          ],
          const SizedBox(height: 12),
          if (visible.isEmpty)
            BrioEmptyState(
              title: switch (_bucket) {
                _Bucket.toReview => tr(
                  'Nothing to review',
                  'Nada por revisar',
                ),
                _Bucket.approved => tr(
                  'No approved documents',
                  'No hay documentos aprobados',
                ),
                _Bucket.rejected => tr(
                  'No rejected documents',
                  'No hay documentos rechazados',
                ),
              },
              message: tr(
                'Documents boxers submit for your events will appear here.',
                'Aquí aparecerán los documentos que los boxeadores envíen a tus eventos.',
              ),
            )
          else
            for (final r in visible)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _SubmissionCard(
                  row: r,
                  onTap: () => widget.onOpen(r),
                  onDelete: r['canDelete'] == true
                      ? () => widget.onDelete(r)
                      : null,
                ),
              ),
        ],
      ),
    );
  }
}

class _SubmissionCard extends StatelessWidget {
  const _SubmissionCard({required this.row, required this.onTap, this.onDelete});

  final Map<String, dynamic> row;
  final VoidCallback onTap;

  /// GT-UAT-012: only for documents of a cancelled event.
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final r = row;
    final bucket = _bucketOf(r);
    final style = _bucketStyle(bucket);
    final reason = '${r['reviewReason'] ?? ''}'.trim();
    return BrioCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.description_outlined, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: BrioText(
                  '${r['documentType'] ?? tr('Document', 'Documento')}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              BrioPill(
                style.label,
                color: style.color,
                background: style.color.withValues(alpha: .1),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _line(
            Icons.person_outline_rounded,
            '${r['boxerName'] ?? tr('Unnamed boxer', 'Boxeador sin nombre')}',
          ),
          _line(Icons.event_outlined, '${r['eventName']}'),
          _line(
            Icons.schedule_rounded,
            brioTimeAgo(DateTime.tryParse('${r['uploadedAt']}')),
          ),
          if (bucket == _Bucket.rejected && reason.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: BrioText(
                tr('Reason: $reason', 'Motivo: $reason'),
                style: const TextStyle(color: AppColors.error, fontSize: 12),
              ),
            ),
          if (onDelete != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onDelete,
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: BrioOneLine(
                  tr('Delete (event cancelled)', 'Eliminar (evento cancelado)'),
                ),
              ),
            ),
          if (r['associationIssue'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: BrioText(
                tr(
                  'Link incomplete: check this document before approving.',
                  'Vínculo incompleto: revisa este documento antes de aprobarlo.',
                ),
                style: const TextStyle(color: AppColors.error, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
}

Widget _line(IconData icon, String text) => Padding(
  padding: const EdgeInsets.only(top: 3),
  child: Row(
    children: [
      Icon(icon, size: 15, color: AppColors.textSecondary),
      const SizedBox(width: 6),
      Expanded(
        child: BrioText(
          text,
          style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
      ),
    ],
  ),
);

/// PR-UAT-V4-003: document report for the promoter's events.
class _ReportsTab extends StatelessWidget {
  const _ReportsTab({
    required this.rows,
    required this.events,
    required this.onRefresh,
    required this.onOpen,
    this.policy,
  });

  final Widget? policy;

  final List<Map<String, dynamic>> rows;
  final List<Map<String, dynamic>> events;
  final Future<void> Function() onRefresh;
  final Future<void> Function(Map<String, dynamic> row) onOpen;

  @override
  Widget build(BuildContext context) {
    int count(_Bucket b) => rows.where((r) => _bucketOf(r) == b).length;
    final toReview = count(_Bucket.toReview);
    final approved = count(_Bucket.approved);
    final rejected = count(_Bucket.rejected);
    final reviewed = approved + rejected;

    final waiting = rows.where((r) => _bucketOf(r) == _Bucket.toReview).toList()
      ..sort(
        (a, b) => '${a['uploadedAt']}'.compareTo('${b['uploadedAt']}'),
      );
    final oldest = waiting.isEmpty ? null : waiting.first;

    final perEvent = <String, ({String name, int review, int ok, int no})>{};
    for (final r in rows) {
      final id = '${r['eventId']}';
      final cur = perEvent[id] ??
          (name: '${r['eventName'] ?? ''}', review: 0, ok: 0, no: 0);
      final b = _bucketOf(r);
      perEvent[id] = (
        name: cur.name,
        review: cur.review + (b == _Bucket.toReview ? 1 : 0),
        ok: cur.ok + (b == _Bucket.approved ? 1 : 0),
        no: cur.no + (b == _Bucket.rejected ? 1 : 0),
      );
    }
    final eventRows = perEvent.values.toList()
      ..sort((a, b) => b.review.compareTo(a.review));

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 24),
        children: [
          BrioText(
            tr('Document report', 'Reporte de documentos'),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          BrioText(
            tr(
              'Boxer documents across your ${events.length} ${events.length == 1 ? 'event' : 'events'}.',
              'Documentos de boxeadores en tus ${events.length} ${events.length == 1 ? 'evento' : 'eventos'}.',
            ),
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _Kpi(
                value: toReview,
                label: tr('To review', 'Por revisar'),
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              _Kpi(
                value: approved,
                label: tr('Approved', 'Aprobados'),
                color: AppColors.success,
              ),
              const SizedBox(width: 8),
              _Kpi(
                value: rejected,
                label: tr('Rejected', 'Rechazados'),
                color: AppColors.error,
              ),
            ],
          ),
          const SizedBox(height: 10),
          BrioCard(
            child: Row(
              children: [
                const Icon(
                  Icons.fact_check_outlined,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: BrioText(
                    reviewed == 0
                        ? tr(
                            'No documents reviewed yet.',
                            'Aún no hay documentos revisados.',
                          )
                        : tr(
                            '${(approved * 100 / reviewed).round()}% of reviewed documents were approved.',
                            'Se aprobó el ${(approved * 100 / reviewed).round()}% de los documentos revisados.',
                          ),
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ),
          if (policy != null) ...[
            const SizedBox(height: 10),
            policy!,
          ],
          if (oldest != null) ...[
            const SizedBox(height: 18),
            _SectionTitle(tr('Waiting the longest', 'El que más espera')),
            const SizedBox(height: 8),
            _SubmissionCard(row: oldest, onTap: () => onOpen(oldest)),
          ],
          const SizedBox(height: 18),
          _SectionTitle(tr('By event', 'Por evento')),
          const SizedBox(height: 8),
          if (eventRows.isEmpty)
            BrioEmptyState(
              icon: Icons.insert_chart_outlined_rounded,
              title: tr('No documents yet', 'Aún no hay documentos'),
              message: tr(
                'When boxers send documents for your events, the totals will show here.',
                'Cuando los boxeadores envíen documentos a tus eventos, los totales aparecerán aquí.',
              ),
            )
          else
            for (final e in eventRows)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: BrioCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      BrioText(
                        e.name.isEmpty
                            ? tr('Untitled event', 'Evento sin nombre')
                            : e.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: SizedBox(
                          height: 6,
                          child: Row(
                            children: [
                              if (e.ok > 0)
                                Expanded(
                                  flex: e.ok,
                                  child: const ColoredBox(
                                    color: AppColors.success,
                                  ),
                                ),
                              if (e.review > 0)
                                Expanded(
                                  flex: e.review,
                                  child: const ColoredBox(
                                    color: AppColors.primary,
                                  ),
                                ),
                              if (e.no > 0)
                                Expanded(
                                  flex: e.no,
                                  child: const ColoredBox(
                                    color: AppColors.error,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      BrioText(
                        tr(
                          '${e.review} to review · ${e.ok} approved · ${e.no} rejected',
                          '${e.review} por revisar · ${e.ok} aprobados · ${e.no} rechazados',
                        ),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => BrioText(
    text,
    style: const TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w800,
      color: AppColors.textPrimary,
    ),
  );
}

class _Kpi extends StatelessWidget {
  const _Kpi({required this.value, required this.label, required this.color});

  final int value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: BrioCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BrioText(
            '$value',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          BrioOneLine(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    ),
  );
}


/// PR-UAT-V5-002: the document retention policy, in the selected language.
class RetentionPolicyNote extends StatelessWidget {
  const RetentionPolicyNote({super.key, required this.text});

  /// Fallback text when the server did not send one.
  static String fallback() => tr(
    'Completed events and registrations remain available for six months. Approved documents remain visible for 30 days after completion. Pending and rejected documents are automatically removed after 15 days from submission or rejection, respectively.',
    'Los eventos finalizados y sus registros estarán disponibles durante seis meses. Los documentos aprobados estarán visibles durante 30 días después de finalizar el evento. Los documentos pendientes y rechazados se eliminarán automáticamente después de 15 días desde su envío o rechazo, respectivamente.',
  );

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.surfaceMuted,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.divider),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.inventory_2_outlined,
          size: 18,
          color: AppColors.textSecondary,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: BrioText(
            text,
            style: const TextStyle(
              fontSize: 11.5,
              height: 1.45,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    ),
  );
}


/// BR-UAT-006: the organizer's requirements and reference files. They sit
/// apart from the review tabs and never change the review counts.
class _EventDocumentsTile extends StatelessWidget {
  const _EventDocumentsTile({required this.documents});

  final List<Map<String, dynamic>> documents;

  @override
  Widget build(BuildContext context) {
    final count = documents.length;
    return BrioCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: () => _showEventDocuments(context, documents),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.folder_outlined,
              color: AppColors.primary,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BrioText(
                  tr('Event documents', 'Documentos del evento'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                BrioText(
                  tr(
                    'Your requirements and reference files. Not reviewed.',
                    'Tus requisitos y archivos de referencia. No se revisan.',
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          BrioPill('$count'),
          const Icon(
            Icons.chevron_right_rounded,
            color: AppColors.textMuted,
          ),
        ],
      ),
    );
  }
}

void _showEventDocuments(
  BuildContext context,
  List<Map<String, dynamic>> documents,
) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.surface,
    builder: (sheetContext) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(sheetContext).size.height * .75,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
              child: BrioText(
                tr('Event documents', 'Documentos del evento'),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (documents.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                child: BrioText(
                  tr(
                    'Files you add to your events (requirements, rules, forms) will appear here.',
                    'Aquí aparecerán los archivos que agregues a tus eventos (requisitos, reglas, formularios).',
                  ),
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
                  itemCount: documents.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) => _EventDocumentRow(doc: documents[i]),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class _EventDocumentRow extends StatelessWidget {
  const _EventDocumentRow({required this.doc});

  final Map<String, dynamic> doc;

  @override
  Widget build(BuildContext context) {
    final url = '${doc['downloadUrl'] ?? ''}'.trim();
    final title = '${doc['title'] ?? ''}'.trim();
    return BrioCard(
      padding: const EdgeInsets.all(12),
      onTap: url.isEmpty
          ? null
          : () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
      child: Row(
        children: [
          const Icon(Icons.description_outlined, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BrioText(
                  title.isEmpty ? tr('Document', 'Documento') : title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                BrioText(
                  '${doc['eventName'] ?? ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (doc['required'] == true) ...[
            const SizedBox(width: 8),
            BrioPill(
              tr('Required', 'Obligatorio'),
              color: AppColors.warning,
              background: AppColors.warningSoft,
            ),
          ],
          if (url.isNotEmpty) ...[
            const SizedBox(width: 6),
            const Icon(
              Icons.open_in_new_rounded,
              size: 18,
              color: AppColors.textMuted,
            ),
          ],
        ],
      ),
    );
  }
}
