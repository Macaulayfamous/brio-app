import '../../../event_documents/models/event_document.dart';
import '../../../event_documents/services/event_document_service.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/ui/brio_ui.dart';
import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../trainer/widgets/approval_widgets.dart';
import '../../../../core/utils/measurement.dart';
import '../../models/event_registration.dart';
import '../../services/event_registration_service.dart';
import '../../../event_documents/screens/event_documents_screen.dart';
import '../../../event_compliance/screens/guardian_compliance_screen.dart';
import '../../../../core/widgets/app_snackbar.dart';
import '../../../../core/utils/brio_links.dart';

class EventRegistrationsScreen extends StatefulWidget {
  const EventRegistrationsScreen({
    required this.eventId,
    required this.eventName,
    super.key,
  });

  final String eventId;
  final String eventName;

  @override
  State<EventRegistrationsScreen> createState() {
    return _EventRegistrationsScreenState();
  }
}

class _EventRegistrationsScreenState extends State<EventRegistrationsScreen> {
  late final EventRegistrationService _registrationService;

  List<EventRegistration> _registrations = const <EventRegistration>[];

  final Set<String> _updatingBoxerIds = <String>{};

  bool _isLoading = true;
  String? _errorMessage;
  String _selectedStatus = 'ALL';

  static const List<_StatusFilter> _filters = [
    _StatusFilter(value: 'ALL', label: 'All'),
    _StatusFilter(value: 'PENDING', label: 'Pending'),
    _StatusFilter(value: 'APPROVED', label: 'Approved'),
    _StatusFilter(value: 'REJECTED', label: 'Rejected'),
    _StatusFilter(value: 'WITHDRAWN', label: 'Withdrawn'),
  ];

  @override
  void initState() {
    super.initState();

    _registrationService = EventRegistrationService();

    _loadRegistrations();
  }

  @override
  void dispose() {
    _registrationService.dispose();

    super.dispose();
  }

  List<EventRegistration> get _filteredRegistrations {
    if (_selectedStatus == 'ALL') {
      return _registrations;
    }

    return _registrations.where((registration) {
      // V6-004: "Pending" covers every in-review status.
      if (_selectedStatus == 'PENDING') return registration.isPending;
      return registration.status.toUpperCase() == _selectedStatus;
    }).toList();
  }

  int _statusCount(String status) {
    return _registrations.where((registration) {
      if (status == 'PENDING') return registration.isPending;
      return registration.status.toUpperCase() == status;
    }).length;
  }

  Future<void> _loadRegistrations({bool showLoading = true}) async {
    if (showLoading) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final registrations = await _registrationService.getEventRegistrations(
        eventId: widget.eventId,
      );

      registrations.sort((first, second) {
        if (first.isPending && !second.isPending) {
          return -1;
        }

        if (!first.isPending && second.isPending) {
          return 1;
        }

        final firstDate = DateTime.tryParse(first.createdAt);

        final secondDate = DateTime.tryParse(second.createdAt);

        return (secondDate ?? DateTime.fromMillisecondsSinceEpoch(0)).compareTo(
          firstDate ?? DateTime.fromMillisecondsSinceEpoch(0),
        );
      });

      if (!mounted) {
        return;
      }

      setState(() {
        _registrations = registrations;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
        _errorMessage = _cleanError(error);
      });
    }
  }

  String _cleanError(Object error) {
    final message = error.toString().replaceFirst('ApiException: ', '').trim();

    return message.isEmpty ? 'Could not load event registrations.' : message;
  }

  void _showMessage(String message) {
    AppSnackbar.auto(context, message: message);
  }

  void _replaceRegistration(EventRegistration updated) {
    final nextRegistrations = _registrations.map((registration) {
      if (registration.registrationId == updated.registrationId) {
        // V8-002: keep the signed photo and affiliation from the list.
        return updated.keepingCardDetailsFrom(registration);
      }

      return registration;
    }).toList();

    setState(() {
      _registrations = nextRegistrations;
    });
  }

  Future<void> _approveRegistration(EventRegistration registration) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const BrioText('Approve fighter?'),
          content: BrioText(
            tr(
              '${registration.boxer.displayName} will be approved for this event.',
              '${registration.boxer.displayName} será aprobado para este evento.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const BrioText('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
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

    await _respondToRegistration(registration: registration, approve: true);
  }

  Future<void> _rejectRegistration(EventRegistration registration) async {
    final reasonController = TextEditingController();

    final reason = await showDialog<String?>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const BrioText('Reject registration?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BrioText(
                tr(
                  'Explain why ${registration.boxer.displayName} cannot participate.',
                  'Explica por qué ${registration.boxer.displayName} no puede participar.',
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: reasonController,
                maxLines: 3,
                maxLength: 500,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: translateUi('Rejection reason'),
                  hintText: translateUi('Enter a reason'),
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
              child: const BrioText('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final value = reasonController.text.trim();

                if (value.isEmpty) {
                  return;
                }

                Navigator.of(dialogContext).pop(value);
              },
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              child: const BrioText('Reject'),
            ),
          ],
        );
      },
    );

    reasonController.dispose();

    if (reason == null || reason.trim().isEmpty) {
      return;
    }

    await _respondToRegistration(
      registration: registration,
      approve: false,
      message: reason,
    );
  }

  Future<void> _respondToRegistration({
    required EventRegistration registration,
    required bool approve,
    String message = '',
  }) async {
    final boxerUserId = registration.boxerUserId;

    if (_updatingBoxerIds.contains(boxerUserId)) {
      return;
    }

    setState(() {
      _updatingBoxerIds.add(boxerUserId);
    });

    try {
      final updated = await _registrationService.respondToRegistration(
        eventId: widget.eventId,
        boxerUserId: boxerUserId,
        approve: approve,
        message: message,
      );

      if (!mounted) {
        return;
      }

      _replaceRegistration(updated);

      _showMessage(
        approve
            ? '${registration.boxer.displayName} approved.'
            : '${registration.boxer.displayName} rejected.',
      );
    } catch (error) {
      if (!mounted) {
        return;
      }

      _showMessage(_cleanError(error));
    } finally {
      if (mounted) {
        setState(() {
          _updatingBoxerIds.remove(boxerUserId);
        });
      }
    }
  }

  /// EVT-UAT-002: the files this boxer uploaded for the registration
  /// (private; only the boxer and this event's organizer can open them).
  Future<void> _showRecordProof(EventRegistration registration) async {
    final service = EventDocumentService();
    List<RegistrationDocument> documents;
    try {
      documents = await service.submissions(
        registration.eventId,
        registration.registrationId,
      );
    } catch (error) {
      _showMessage(_cleanError(error));
      return;
    }
    if (!mounted) return;
    final legacyUrl = registration.recordUploadUrl.trim();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.white,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BrioText(
                tr('Registration documents', 'Documentos de inscripción'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              BrioText(
                registration.boxer.displayName,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              if (documents.isEmpty && legacyUrl.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: BrioText(
                    tr('No documents uploaded yet.', 'Aún no hay documentos subidos.'),
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ),
              for (final doc in documents)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    (doc.contentType ?? '').contains('pdf')
                        ? Icons.picture_as_pdf_outlined
                        : Icons.image_outlined,
                    color: AppColors.primary,
                  ),
                  title: BrioText(
                    doc.fileName ?? tr('Document', 'Documento'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: BrioText(doc.status.replaceAll('_', ' ').toLowerCase()),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: doc.downloadUrl == null
                      ? null
                      : () => launchUrl(
                          Uri.parse(doc.downloadUrl!),
                          mode: LaunchMode.externalApplication,
                        ),
                ),
              if (legacyUrl.isNotEmpty)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.link_rounded, color: AppColors.textSecondary),
                  title: BrioText(tr('Earlier link', 'Enlace anterior')),
                  subtitle: BrioText(legacyUrl, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: AppColors.background,
        elevation: 0,
        title: const BrioText(
          'Registered fighters',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _isLoading ? null : _loadRegistrations,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: translateUi('Refresh'),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            _EventSummary(
              eventName: widget.eventName,
              totalCount: _registrations.length,
              pendingCount: _statusCount('PENDING'),
              approvedCount: _statusCount('APPROVED'),
            ),

            _FilterBar(
              filters: _filters,
              selectedStatus: _selectedStatus,
              countForStatus: (status) {
                if (status == 'ALL') {
                  return _registrations.length;
                }

                return _statusCount(status);
              },
              onSelected: (value) {
                setState(() {
                  _selectedStatus = value;
                });
              },
            ),

            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2.2,
            color: AppColors.primary,
          ),
        ),
      );
    }

    if (_errorMessage != null) {
      return _StateView(
        icon: Icons.cloud_off_outlined,
        title: 'Could not load fighters',
        message: _errorMessage!,
        buttonLabel: 'Try again',
        onPressed: _loadRegistrations,
      );
    }

    if (_registrations.isEmpty) {
      return const _StateView(
        icon: Icons.groups_outlined,
        title: 'No registrations yet',
        message:
            'Registered fighters will appear here once they apply for this event.',
      );
    }

    if (_filteredRegistrations.isEmpty) {
      return const _StateView(
        icon: Icons.filter_alt_off_outlined,
        title: 'No fighters found',
        message: 'There are no registrations in this category.',
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () {
        return _loadRegistrations(showLoading: false);
      },
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
        itemCount: _filteredRegistrations.length,
        separatorBuilder: (_, __) {
          return const SizedBox(height: 12);
        },
        itemBuilder: (context, index) {
          final registration = _filteredRegistrations[index];

          return _RegistrationCard(
            registration: registration,
            isUpdating: _updatingBoxerIds.contains(registration.boxerUserId),
            onApprove: () {
              _approveRegistration(registration);
            },
            onReject: () {
              _rejectRegistration(registration);
            },
            onViewProof: () {
              _showRecordProof(registration);
            },
            onDocuments: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => EventDocumentsScreen(
                  eventId: widget.eventId,
                  registrationId: registration.registrationId,
                  organizerMode: true,
                ),
              ),
            ),
            onGuardian: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => GuardianComplianceScreen(
                  eventId: widget.eventId,
                  registrationId: registration.registrationId,
                  organizerMode: true,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _EventSummary extends StatelessWidget {
  const _EventSummary({
    required this.eventName,
    required this.totalCount,
    required this.pendingCount,
    required this.approvedCount,
  });

  final String eventName;
  final int totalCount;
  final int pendingCount;
  final int approvedCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 8, 18, 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BrioText(
            eventName.trim().isEmpty ? 'Event registrations' : eventName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 13),

          Row(
            children: [
              Expanded(
                child: _SummaryValue(value: totalCount, label: 'Total'),
              ),
              Expanded(
                child: _SummaryValue(value: pendingCount, label: 'Pending'),
              ),
              Expanded(
                child: _SummaryValue(value: approvedCount, label: 'Approved'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryValue extends StatelessWidget {
  const _SummaryValue({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        BrioText(
          '$value',
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        BrioText(
          label,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 9.5),
        ),
      ],
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.filters,
    required this.selectedStatus,
    required this.countForStatus,
    required this.onSelected,
  });

  final List<_StatusFilter> filters;
  final String selectedStatus;
  final int Function(String status) countForStatus;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        scrollDirection: Axis.horizontal,
        itemCount: filters.length,
        separatorBuilder: (_, __) {
          return const SizedBox(width: 8);
        },
        itemBuilder: (context, index) {
          final filter = filters[index];

          final selected = selectedStatus == filter.value;

          final count = countForStatus(filter.value);

          return ChoiceChip(
            selected: selected,
            showCheckmark: false,
            label: Text('${_filterLabel(filter.value)} $count'),
            onSelected: (_) {
              onSelected(filter.value);
            },
            selectedColor: AppColors.primary,
            backgroundColor: AppColors.surface,
            side: BorderSide(
              color: selected ? AppColors.primary : AppColors.border,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            labelStyle: TextStyle(
              color: selected ? AppColors.white : AppColors.textPrimary,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          );
        },
      ),
    );
  }
}

class _RegistrationCard extends StatelessWidget {
  const _RegistrationCard({
    required this.registration,
    required this.isUpdating,
    required this.onApprove,
    required this.onReject,
    required this.onViewProof,
    required this.onDocuments,
    required this.onGuardian,
  });

  final EventRegistration registration;
  final bool isUpdating;

  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onViewProof;
  final VoidCallback onDocuments;
  final VoidCallback onGuardian;

  String get _weight {
    if (registration.division.weightClass.trim().isNotEmpty) {
      return registration.division.weightClass;
    }

    if (registration.division.weightKg > 0) {
      return Measurement.formatWeight(
        registration.division.weightKg,
        unit: registration.division.weightUnit,
      );
    }

    return translateUi('Not set');
  }

  @override
  Widget build(BuildContext context) {
    final boxer = registration.boxer;
    final documentation = documentationState(
      reviewStatus: registration.documentsReviewStatus,
      documentsStatus: registration.documentsStatus,
    );
    final payment = paymentState(
      paymentStatus: registration.paymentStatus,
      registrationStatus: registration.status,
    );
    // V7-005: overall result from the decisions, documents and payment.
    final overall = overallRegistrationLabel(
      status: registration.status,
      promoter: registration.effectivePromoterDecision,
      trainer: registration.effectiveTrainerDecision,
      documentation: documentation,
      payment: payment,
    );
    final statusColor = switch (overallRegistrationTone(overall)) {
      ApprovalTone.success => Colors.green,
      ApprovalTone.danger => Colors.red,
      ApprovalTone.muted => AppColors.textSecondary,
      ApprovalTone.waiting => Colors.orange,
    };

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
          // BR-UAT-V8-002: photo and name open the boxer's full profile
          // (by user ID); confirmed Gym / Trainer shown under the name.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                button: true,
                label: tr('View profile', 'Ver perfil'),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => openBrioUser(context, registration.boxerUserId),
                  child: _BoxerAvatar(boxer: boxer),
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () => openBrioUser(context, registration.boxerUserId),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              boxer.displayName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                height: 1.25,
                              ),
                            ),
                            if (boxer.fullName.trim().isNotEmpty &&
                                boxer.fullName != boxer.displayName)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  boxer.fullName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  tr('View profile', 'Ver perfil'),
                                  style: const TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 2),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  size: 15,
                                  color: AppColors.primary,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    _AffiliationLines(affiliation: registration.affiliation),
                  ],
                ),
              ),
            ],
          ),

          // V7-001: the status has its own row under the name, wraps
          // normally and can grow, so the name is never squeezed.
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  overall,
                  softWrap: true,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 10.5,
                    height: 1.25,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 15),

          Row(
            children: [
              Expanded(
                child: _BoxerValue(
                  label: 'Age',
                  value: boxer.age > 0
                      ? '${boxer.age}'
                      : tr('Not set', 'Sin definir'),
                ),
              ),
              Expanded(
                child: _BoxerValue(label: 'Weight', value: _weight),
              ),
              Expanded(
                child: _BoxerValue(
                  label: 'Record',
                  value: boxer.record.formatted,
                ),
              ),
            ],
          ),

          const SizedBox(height: 13),

          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              _InformationChip(
                icon: Icons.sports_mma_outlined,
                text: boxer.boxingLevel.trim().isEmpty
                    ? 'Level not set'
                    : _label(boxer.boxingLevel),
              ),
              _InformationChip(
                icon: Icons.swap_horiz_rounded,
                text: boxer.stance.trim().isEmpty
                    ? 'Stance not set'
                    : _label(boxer.stance),
              ),
              if (boxer.location.trim().isNotEmpty)
                _InformationChip(
                  icon: Icons.location_on_outlined,
                  text: boxer.location,
                ),
            ],
          ),

          if (registration.message.trim().isNotEmpty) ...[
            const SizedBox(height: 14),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(9),
              ),
              child: BrioText(
                registration.message,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10.5,
                  height: 1.4,
                ),
              ),
            ),
          ],

          if (registration.rejectionReason.trim().isNotEmpty) ...[
            const SizedBox(height: 12),

            BrioText(
              'Reason: ${registration.rejectionReason}',
              style: const TextStyle(
                color: Colors.red,
                fontSize: 10.5,
                height: 1.35,
              ),
            ),
          ],

          if (registration.hasMatch) ...[
            const SizedBox(height: 12),

            const Row(
              children: [
                Icon(Icons.check_circle_outline, color: Colors.green, size: 17),
                SizedBox(width: 7),
                Flexible(
                  child: BrioText(
                    'Assigned to a match',
                    style: TextStyle(
                      color: Colors.green,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: 14),

          // V8-001: a withdrawn / rejected registration has no documents.
          if (!registration.isWithdrawn && !registration.isRejected)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onDocuments,
                icon: const Icon(Icons.folder_copy_outlined, size: 17),
                label: const BrioOneLine('Review registration documents'),
              ),
            ),

          if (registration.isMinor) ...<Widget>[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onGuardian,
                icon: const Icon(Icons.family_restroom_rounded, size: 17),
                label: BrioOneLine(
                  tr(
                    'Guardian ID • ${registration.guardianDocumentStatus.replaceAll('_', ' ')}',
                    'ID del tutor • ${translateUi(registration.guardianDocumentStatus)}',
                  ),
                ),
              ),
            ),
          ],

          const SizedBox(height: 10),

          const Divider(height: 1, color: AppColors.border),

          const SizedBox(height: 12),

          // BR-UAT-V6-004: promoter and trainer decide independently.
          RegistrationProgressRows(
            promoterLabel: tr('Promoter (you)', 'Promotor (tú)'),
            promoter: registration.effectivePromoterDecision,
            trainerLabel: tr('Trainer', 'Entrenador'),
            trainer: registration.effectiveTrainerDecision,
            documentation: documentation,
            payment: payment,
          ),
          if (registration.isRejected &&
              registration.rejectionReason.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                tr(
                  'Reason: ${registration.rejectionReason}',
                  'Motivo: ${registration.rejectionReason}',
                ),
                style: const TextStyle(
                  color: Color(0xFFC62828),
                  fontSize: 11.5,
                  height: 1.35,
                ),
              ),
            ),

          const SizedBox(height: 12),

          if (!registration.isWithdrawn &&
              !registration.isRejected &&
              (registration.documentsStatus != 'NOT_REQUIRED' ||
                  registration.recordUploadUrl.trim().isNotEmpty)) ...[
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onViewProof,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                  ),
                ),
                icon: Icon(
                  registration.needsDocuments
                      ? Icons.warning_amber_rounded
                      : Icons.description_outlined,
                  size: 18,
                ),
                label: BrioOneLine(
                  registration.needsDocuments
                      ? tr('Documents missing', 'Faltan documentos')
                      : tr('Documents', 'Documentos'),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],

          // V6-003: full-width, equal buttons; labels never split.
          if (registration.promoterCanDecide)
            ApproveRejectButtons(
              busy: isUpdating,
              onApprove: onApprove,
              onReject: onReject,
            )
          else if (registration.status.toUpperCase() ==
              'PENDING_TRAINER_APPROVAL')
            Text(
              tr(
                'You approved. Waiting for the trainer.',
                'Aprobaste. Esperando al entrenador.',
              ),
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11.5,
              ),
            ),
        ],
      ),
    );
  }
}

/// BR-UAT-V8-002: confirmed Gym and / or Trainer, or "No affiliation".
class _AffiliationLines extends StatelessWidget {
  const _AffiliationLines({required this.affiliation});

  final RegistrationAffiliation? affiliation;

  @override
  Widget build(BuildContext context) {
    final a = affiliation;
    if (a == null || a.isEmpty) {
      return _line(Icons.link_off_rounded, tr('No affiliation', 'Sin afiliación'), muted: true);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (a.hasGym) _line(Icons.fitness_center_rounded, '${tr('Gym', 'Gimnasio')}: ${a.gymName}'),
        if (a.hasGym && a.hasTrainer) const SizedBox(height: 3),
        if (a.hasTrainer) _line(Icons.sports_rounded, '${tr('Trainer', 'Entrenador')}: ${a.trainerName}'),
      ],
    );
  }

  Widget _line(IconData icon, String value, {bool muted = false}) {
    final color = muted ? AppColors.textMuted : AppColors.textSecondary;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 13, color: color),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: color, fontSize: 10.5, height: 1.3, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _BoxerAvatar extends StatelessWidget {
  const _BoxerAvatar({required this.boxer});

  final RegistrationBoxerSnapshot boxer;

  @override
  Widget build(BuildContext context) {
    final photo = boxer.profilePhotoUrl.trim();

    if (photo.isNotEmpty) {
      // V8-002: a photo that fails to load shows the standard placeholder.
      return ClipOval(
        child: SizedBox(
          width: 54,
          height: 54,
          child: Image.network(
            photo,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _placeholder(),
            loadingBuilder: (_, child, progress) => progress == null ? child : _placeholder(),
          ),
        ),
      );
    }

    return _placeholder();
  }

  Widget _placeholder() {
    return CircleAvatar(
      radius: 27,
      backgroundColor: AppColors.primary,
      child: BrioText(
        boxer.initials,
        style: const TextStyle(
          color: AppColors.white,
          fontSize: 14,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _BoxerValue extends StatelessWidget {
  const _BoxerValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BrioText(
          label,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 9.5),
        ),
        const SizedBox(height: 3),
        BrioText(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _InformationChip extends StatelessWidget {
  const _InformationChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppColors.primary, size: 14),
          const SizedBox(width: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 190),
            child: BrioText(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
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
            Container(
              width: 70,
              height: 70,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(19),
                border: Border.all(color: AppColors.border),
              ),
              child: Icon(icon, color: AppColors.primary, size: 32),
            ),

            const SizedBox(height: 17),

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
                height: 1.45,
              ),
            ),

            if (buttonLabel != null && onPressed != null) ...[
              const SizedBox(height: 17),

              FilledButton(
                onPressed: onPressed,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.white,
                ),
                child: BrioText(buttonLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

String _filterLabel(String value) {
  switch (value) {
    case 'PENDING':
      return tr('Pending', 'Pendientes');
    case 'APPROVED':
      return tr('Approved', 'Aprobados');
    case 'REJECTED':
      return tr('Rejected', 'Rechazados');
    case 'WITHDRAWN':
      return tr('Withdrawn', 'Retirados');
    default:
      return tr('All', 'Todos');
  }
}

class _StatusFilter {
  const _StatusFilter({required this.value, required this.label});

  final String value;
  final String label;
}

String _label(String value) {
  final cleaned = value.trim().replaceAll('_', ' ').toLowerCase();

  if (cleaned.isEmpty) {
    return '';
  }

  return cleaned
      .split(' ')
      .where((part) => part.isNotEmpty)
      .map(
        (part) =>
            '${part[0].toUpperCase()}'
            '${part.substring(1)}',
      )
      .join(' ');
}
