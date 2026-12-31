import 'package:file_picker/file_picker.dart';
import 'dart:typed_data';
import '../../../../core/ui/brio_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/localization/app_locale.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/ui/brio_art.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../trainer/widgets/approval_widgets.dart';
import '../../models/brio_event.dart';
import '../../models/event_registration.dart';
import '../../services/event_registration_service.dart';
import '../../../payments/screens/payment_status_screen.dart';
import '../../../payments/services/payment_service.dart';
import '../../../event_documents/screens/event_documents_screen.dart';
import '../../../event_compliance/screens/guardian_compliance_screen.dart';
import '../../../boxer/services/boxer_service.dart';
import '../../../../core/widgets/app_snackbar.dart';
import '../../services/event_service.dart';
import '../../../../core/utils/brio_links.dart';
import '../../widgets/event_live_section.dart';

class BoxerEventDetailScreen extends StatefulWidget {
  const BoxerEventDetailScreen({required this.event, super.key});

  final BrioEvent event;

  @override
  State<BoxerEventDetailScreen> createState() => _BoxerEventDetailScreenState();
}

class _BoxerEventDetailScreenState extends State<BoxerEventDetailScreen> {
  late final EventRegistrationService _registrationService;
  late final PaymentService _paymentService;

  EventRegistration? _registration;
  bool _isLoadingRegistration = true;

  /// BR-UAT-V9-003: organizer refreshed quietly from the server (current
  /// photo / logo); the snapshot from the list shows until it arrives.
  EventOrganizerSnapshot? _organizer;
  bool _isSubmitting = false;
  String? _registrationError;

  @override
  void initState() {
    super.initState();
    _registrationService = EventRegistrationService();
    _paymentService = PaymentService();
    _loadRegistration();
    _refreshOrganizer();
  }

  Future<void> _refreshOrganizer() async {
    final service = EventService();
    try {
      final fresh = await service.getEvent(widget.event.eventId);
      if (!mounted) return;
      setState(() => _organizer = fresh.organizer);
    } catch (_) {
      // Keep the snapshot; nothing else on the screen depends on this.
    } finally {
      service.dispose();
    }
  }

  @override
  void dispose() {
    _registrationService.dispose();
    _paymentService.dispose();
    super.dispose();
  }

  Future<void> _loadRegistration() async {
    setState(() {
      _isLoadingRegistration = true;
      _registrationError = null;
    });

    try {
      final registrations = await _registrationService.getMyRegistrations();

      EventRegistration? registration;

      for (final item in registrations) {
        if (item.eventId == widget.event.eventId) {
          registration = item;
          break;
        }
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _registration = registration;
        _isLoadingRegistration = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isLoadingRegistration = false;
        _registrationError = _cleanError(error);
      });
    }
  }

  String _cleanError(Object error) {
    final value = error.toString().replaceFirst('ApiException: ', '').trim();

    return value.isEmpty ? 'Something went wrong.' : value;
  }

  void _showMessage(String message) {
    AppSnackbar.auto(context, message: message);
  }

  Future<bool> _openExistingPayment({String? paymentId}) async {
    try {
      final payments = await _paymentService.getMyPayments();
      for (final payment in payments) {
        final matchesPayment =
            paymentId != null &&
            paymentId.isNotEmpty &&
            payment.paymentId == paymentId;
        final matchesEvent =
            payment.eventId == widget.event.eventId &&
            (payment.isPending || payment.isPaid);

        if (!matchesPayment && !matchesEvent) continue;
        if (!mounted) return true;

        setState(() => _isSubmitting = false);
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => PaymentStatusScreen(initialPayment: payment),
          ),
        );
        if (mounted) await _loadRegistration();
        return true;
      }
    } catch (_) {
      // Preserve the original API error if recovery cannot find a checkout.
    }
    return false;
  }

  Future<void> _continueExistingPayment() async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    final opened = await _openExistingPayment(
      paymentId: _registration?.paymentId,
    );
    if (!mounted) return;
    if (!opened) {
      setState(() => _isSubmitting = false);
      _showMessage(
        tr(
          'The checkout could not be loaded. Pull down to refresh and try again.',
          'No se pudo cargar el pago. Desliza hacia abajo para actualizar e inténtalo de nuevo.',
        ),
      );
    }
  }

  Future<void> _register() async {
    var isMinor = false;
    final boxerService = BoxerService();
    try {
      final boxer = await boxerService.getMyProfile();
      final birthDate = DateTime.tryParse(boxer.dateOfBirth ?? '');
      if (birthDate != null) {
        final now = DateTime.now();
        var age = now.year - birthDate.year;
        if (now.month < birthDate.month ||
            (now.month == birthDate.month && now.day < birthDate.day)) {
          age -= 1;
        }
        isMinor = age < 18;
      }
    } catch (error) {
      if (mounted) {
        _showMessage(_cleanError(error));
      }
      return;
    } finally {
      boxerService.dispose();
    }

    final request = await showDialog<_RegistrationRequest>(
      context: context,
      builder: (dialogContext) {
        return _RegistrationDialog(
          requireRecordUpload: widget.event.registration.requireRecordUpload,
          weightClasses: widget.event.divisions.weightClasses,
          ageGroups: widget.event.divisions.ageGroups,
          isPaid: widget.event.registration.isPaid,
          formattedFee: widget.event.registration.formattedFee,
          isMinor: isMinor,
        );
      },
    );

    if (request == null) {
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      if (widget.event.registration.isPaid) {
        final payment = await _paymentService.createRegistrationCheckout(
          eventId: widget.event.eventId,
          message: request.message,
          weightClass: request.weightClass,
          ageGroup: request.ageGroup,
          guardian: request.guardian,
        );

        // The pending registration exists now; attach its documents before
        // paying so nothing is lost if the app closes during checkout.
        await _uploadDocuments(payment.registrationId, request.documents);

        if (!mounted) return;
        setState(() => _isSubmitting = false);

        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => PaymentStatusScreen(initialPayment: payment),
          ),
        );

        if (mounted) await _loadRegistration();
        return;
      }

      final created = await _registrationService.registerForEvent(
        eventId: widget.event.eventId,
        message: request.message,
        weightClass: request.weightClass,
        ageGroup: request.ageGroup,
        guardian: request.guardian,
      );

      final uploaded = await _uploadDocuments(
        created.registrationId,
        request.documents,
      );

      // EVT-UAT-003: success is shown only after the server returns the
      // saved registration again (no optimistic "you're in").
      await _loadRegistration();
      if (!mounted) {
        return;
      }
      final registration = _registration;
      setState(() => _isSubmitting = false);
      if (registration == null) {
        _showMessage(
          tr(
            'We could not confirm your registration. Pull down to refresh before trying again.',
            'No pudimos confirmar tu inscripción. Desliza hacia abajo para actualizar antes de intentarlo de nuevo.',
          ),
        );
        return;
      }

      _showMessage(
        !uploaded
            ? tr(
                'You are registered, but your documents did not upload. Upload them from this page.',
                'Quedaste inscrito, pero tus documentos no se subieron. Súbelos desde esta página.',
              )
            : registration.isApproved
            ? tr('You are registered for this event.', 'Quedaste inscrito en este evento.')
            : tr(
                'Registration submitted for organizer approval.',
                'Inscripción enviada para aprobación del organizador.',
              ),
      );

      if (registration.isMinor && mounted) {
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => GuardianComplianceScreen(
              eventId: registration.eventId,
              registrationId: registration.registrationId,
              organizerMode: false,
            ),
          ),
        );
        await _loadRegistration();
      }
    } catch (error) {
      if (!mounted) {
        return;
      }

      final isExistingCheckout =
          error is ApiException &&
          error.statusCode == 409 &&
          (error.message.toLowerCase().contains('checkout') ||
              error.message.toLowerCase().contains('registration'));

      if (isExistingCheckout && await _openExistingPayment()) {
        return;
      }

      setState(() {
        _isSubmitting = false;
      });

      _showMessage(_cleanError(error));
    }
  }

  /// Uploads each picked document for [registrationId]. Returns false if
  /// any file failed (the registration stays MISSING and the page offers
  /// "Upload documents").
  Future<bool> _uploadDocuments(
    String registrationId,
    List<_PickedDocument> documents,
  ) async {
    if (documents.isEmpty || registrationId.isEmpty) return true;
    var ok = true;
    for (final doc in documents) {
      try {
        await _registrationService.uploadRegistrationDocument(
          eventId: widget.event.eventId,
          registrationId: registrationId,
          bytes: doc.bytes,
          contentType: doc.contentType,
          fileName: doc.name,
        );
      } catch (error) {
        debugPrint('BRIO_REGISTRATION_DOCUMENT_FAILED: $error');
        ok = false;
      }
    }
    return ok;
  }

  /// Upload documents after registering (or when the first upload failed).
  Future<void> _addDocuments() async {
    final registration = _registration;
    if (registration == null || _isSubmitting) return;
    final documents = await showDialog<List<_PickedDocument>>(
      context: context,
      builder: (_) => const _DocumentsDialog(),
    );
    if (documents == null || documents.isEmpty || !mounted) return;
    setState(() => _isSubmitting = true);
    final ok = await _uploadDocuments(registration.registrationId, documents);
    await _loadRegistration();
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    _showMessage(
      ok
          ? tr('Documents uploaded.', 'Documentos subidos.')
          : tr(
              'Some documents did not upload. Try again.',
              'Algunos documentos no se subieron. Inténtalo de nuevo.',
            ),
    );
  }

  Future<void> _withdraw() async {
    final registration = _registration;

    if (registration == null) {
      return;
    }

    if (registration.hasMatch) {
      _showMessage(
        'You have already been placed in a match. Contact the organizer to withdraw.',
      );
      return;
    }

    final reasonController = TextEditingController();

    final reason = await showDialog<String?>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const BrioText('Withdraw registration?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const BrioText(
                'You will no longer be considered for matches at this event.',
              ),
              const SizedBox(height: 14),
              TextField(
                controller: reasonController,
                maxLines: 3,
                maxLength: 500,
                decoration: InputDecoration(
                  labelText: translateUi('Reason (optional)'),
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const BrioText('Keep registration'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(reasonController.text.trim());
              },
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              child: const BrioText('Withdraw'),
            ),
          ],
        );
      },
    );

    reasonController.dispose();

    if (reason == null) {
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final updated = await _registrationService.withdrawRegistration(
        eventId: widget.event.eventId,
        reason: reason,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _registration = updated;
        _isSubmitting = false;
      });

      _showMessage('You have withdrawn from the event.');
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isSubmitting = false;
      });

      _showMessage(_cleanError(error));
    }
  }

  Color get _statusColor {
    final registration = _registration;

    if (registration == null) {
      return widget.event.canRegister
          ? AppColors.goldDark
          : AppColors.textSecondary;
    }

    if (registration.isApproved) {
      return Colors.green;
    }

    if (registration.isRejected || registration.isWithdrawn) {
      return Colors.red;
    }

    return Colors.orange;
  }

  String get _statusLabel {
    final registration = _registration;

    if (registration != null) {
      return registration.statusLabel;
    }

    return widget.event.canRegister
        ? tr('Registration open', 'Inscripción abierta')
        : tr('Registration closed', 'Inscripción cerrada');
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
          tr('Event details', 'Detalles del evento'),
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          if (_registration?.isMinor == true)
            IconButton(
              tooltip: tr('Guardian verification', 'Verificación del tutor'),
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => GuardianComplianceScreen(
                    eventId: widget.event.eventId,
                    registrationId: _registration!.registrationId,
                    organizerMode: false,
                  ),
                ),
              ),
              icon: const Icon(Icons.family_restroom_rounded),
            ),
          IconButton(
            tooltip: tr('Event documents', 'Documentos del evento'),
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => EventDocumentsScreen(
                  eventId: widget.event.eventId,
                  registrationId: _registration?.registrationId,
                ),
              ),
            ),
            icon: const Icon(Icons.folder_copy_outlined),
          ),
          IconButton(
            onPressed: _isLoadingRegistration ? null : _loadRegistration,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _loadRegistration,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 120),
            children: [
              _EventHeader(
                event: widget.event,
                statusLabel: _statusLabel,
                statusColor: _statusColor,
              ),
              const SizedBox(height: 16),
              // RF-008 – RF-013: likes, comments, share, live fight and reviews.
              EventLiveSection(event: widget.event),
              const SizedBox(height: 16),
              if (_isLoadingRegistration)
                const _LoadingRegistrationCard()
              else if (_registrationError != null)
                _RegistrationErrorCard(
                  message: _registrationError!,
                  onRetry: _loadRegistration,
                )
              else if (_registration != null)
                _RegistrationStatusCard(registration: _registration!),
              const SizedBox(height: 20),
              _SectionTitle(title: tr('Schedule and venue', 'Horario y sede')),
              const SizedBox(height: 10),
              _DetailCard(
                children: [
                  _DetailRow(
                    icon: Icons.calendar_today_outlined,
                    label: tr('Date', 'Fecha'),
                    value: _value(widget.event.schedule.eventDate),
                  ),
                  _DetailRow(
                    icon: Icons.schedule_outlined,
                    label: tr('Time', 'Hora'),
                    value: _timeRange(widget.event.schedule),
                  ),
                  _DetailRow(
                    icon: Icons.location_on_outlined,
                    label: tr('Venue', 'Sede'),
                    value: _value(widget.event.displayLocation),
                  ),
                  _DetailRow(
                    icon: Icons.map_outlined,
                    label: tr('Address', 'Dirección'),
                    value: _value(
                      widget.event.location.fullAddress.isNotEmpty
                          ? widget.event.location.fullAddress
                          : widget.event.location.formattedLocation,
                    ),
                    showDivider: false,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _SectionTitle(
                title: tr('Eligible divisions', 'Divisiones elegibles'),
              ),
              const SizedBox(height: 10),
              _DivisionCard(event: widget.event),
              const SizedBox(height: 20),
              _SectionTitle(title: tr('Registration', 'Inscripción')),
              const SizedBox(height: 10),
              _DetailCard(
                children: [
                  _DetailRow(
                    icon: Icons.payments_outlined,
                    label: tr('Fee', 'Tarifa'),
                    value: widget.event.registration.formattedFee,
                  ),
                  _DetailRow(
                    icon: Icons.event_busy_outlined,
                    label: tr('Deadline', 'Fecha límite'),
                    value: _deadline(widget.event.registration),
                  ),
                  _DetailRow(
                    icon: Icons.fact_check_outlined,
                    label: tr(
                      'Organizer approval',
                      'Aprobación del organizador',
                    ),
                    value: widget.event.registration.requireApproval
                        ? tr('Required', 'Obligatoria')
                        : tr('Automatic', 'Automática'),
                  ),
                  _DetailRow(
                    icon: Icons.upload_file_outlined,
                    label: tr('Record upload', 'Carga del récord'),
                    value: widget.event.registration.requireRecordUpload
                        ? tr('Required', 'Obligatoria')
                        : tr('Not required', 'No obligatoria'),
                    showDivider: false,
                  ),
                ],
              ),
              if (widget.event.description.trim().isNotEmpty) ...[
                const SizedBox(height: 20),
                _SectionTitle(
                  title: tr('About this event', 'Acerca de este evento'),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: _cardDecoration,
                  child: BrioText(
                    widget.event.description,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                      height: 1.55,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              _OrganizerCard(
                organizer: _organizer ?? widget.event.organizer,
                organizerUserId: widget.event.organizerUserId,
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _buildBottomAction(),
    );
  }

  Widget? _buildBottomAction() {
    if (_isLoadingRegistration || _registrationError != null) {
      return null;
    }

    final registration = _registration;

    if (registration == null && !widget.event.canRegister) {
      return _BottomNotice(
        icon: Icons.lock_outline_rounded,
        message: tr(
          'Registration is currently closed.',
          'La inscripción está cerrada actualmente.',
        ),
      );
    }

    if (registration == null) {
      return _BottomButton(
        label: _isSubmitting
            ? tr('Preparing...', 'Preparando...')
            : widget.event.registration.isPaid
            ? '${tr('Register securely', 'Inscribirme y pagar')} • ${widget.event.registration.formattedFee}'
            : tr('Register for event', 'Inscribirme al evento'),
        icon: widget.event.registration.isPaid
            ? Icons.lock_rounded
            : Icons.how_to_reg_outlined,
        onPressed: _isSubmitting ? null : _register,
      );
    }

    // BR-UAT-003: after withdrawing, the boxer can register again while
    // registration is open. It starts a fresh request (new approvals and
    // documents); the withdrawn one stays in the history.
    if (registration.isWithdrawn) {
      if (!widget.event.canRegister) {
        return _BottomNotice(
          icon: Icons.lock_outline_rounded,
          message: tr(
            'You withdrew and registration is now closed.',
            'Te retiraste y la inscripción ya está cerrada.',
          ),
        );
      }
      return _BottomButton(
        label: _isSubmitting
            ? tr('Preparing...', 'Preparando...')
            : widget.event.registration.isPaid
            ? '${tr('Register again', 'Volver a inscribirme')} • ${widget.event.registration.formattedFee}'
            : tr('Register again', 'Volver a inscribirme'),
        icon: Icons.replay_rounded,
        onPressed: _isSubmitting ? null : _register,
      );
    }

    if (registration.needsDocuments &&
        !registration.isWithdrawn &&
        !registration.isRejected) {
      return _BottomButton(
        label: _isSubmitting
            ? tr('Uploading...', 'Subiendo...')
            : tr('Upload required documents', 'Subir documentos requeridos'),
        icon: Icons.upload_file_rounded,
        onPressed: _isSubmitting ? null : _addDocuments,
      );
    }

    if (registration.isPendingPayment && registration.paymentId != null) {
      return _BottomButton(
        label: _isSubmitting
            ? tr('Opening checkout...', 'Abriendo pago...')
            : '${tr('Continue secure payment', 'Continuar pago seguro')} • ${widget.event.registration.formattedFee}',
        icon: Icons.lock_rounded,
        onPressed: _isSubmitting ? null : _continueExistingPayment,
      );
    }

    if (registration.isMinor &&
        <String>{
          'PENDING_GUARDIAN_DOCUMENT',
          'RESUBMISSION_REQUIRED',
          'REJECTED',
        }.contains(registration.status.toUpperCase())) {
      return _BottomButton(
        label: tr('Upload guardian ID', 'Subir identificación del tutor'),
        icon: Icons.family_restroom_rounded,
        onPressed: () async {
          await Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => GuardianComplianceScreen(
                eventId: registration.eventId,
                registrationId: registration.registrationId,
                organizerMode: false,
              ),
            ),
          );
          await _loadRegistration();
        },
      );
    }

    if (registration.isMinor &&
        registration.status.toUpperCase() == 'PENDING_GUARDIAN_REVIEW') {
      return _BottomNotice(
        icon: Icons.verified_user_outlined,
        message: tr(
          'Guardian ID is waiting for organizer review.',
          'La identificación del tutor está esperando revisión.',
        ),
      );
    }

    if (registration.isPending || registration.isApproved) {
      if (registration.hasMatch) {
        return _BottomNotice(
          icon: Icons.sports_mma_outlined,
          message: tr(
            'You have been placed in an event match.',
            'Has sido asignado a un combate del evento.',
          ),
        );
      }

      return _BottomButton(
        label: _isSubmitting
            ? tr('Withdrawing...', 'Retirando...')
            : tr('Withdraw registration', 'Retirar inscripción'),
        icon: Icons.logout_rounded,
        destructive: true,
        onPressed: _isSubmitting ? null : _withdraw,
      );
    }

    return null;
  }
}

class _EventHeader extends StatelessWidget {
  const _EventHeader({
    required this.event,
    required this.statusLabel,
    required this.statusColor,
  });

  final BrioEvent event;
  final String statusLabel;
  final Color statusColor;

  @override
  Widget build(BuildContext context) {
    return BrioArtPanel(
      radius: 18,
      motif: BrioArtMotif.ring,
      artAlignment: const Alignment(0, .6),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.goldSoft,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: BrioText(
                  _translatedValue(event.eventTypeLabel),
                  style: const TextStyle(
                    color: AppColors.goldDark,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: BrioText(
                  statusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          BrioText(
            event.eventName,
            style: const TextStyle(
              color: AppColors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 7),
          BrioText(
            '${event.schedule.eventDate} • ${event.displayLocation}',
            style: const TextStyle(color: AppColors.goldSoft, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _RegistrationStatusCard extends StatelessWidget {
  const _RegistrationStatusCard({required this.registration});

  final EventRegistration registration;

  @override
  Widget build(BuildContext context) {
    Color color = Colors.orange;

    if (registration.isApproved) {
      color = Colors.green;
    } else if (registration.isRejected || registration.isWithdrawn) {
      color = Colors.red;
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            registration.isApproved
                ? Icons.check_circle_outline_rounded
                : registration.isRejected
                ? Icons.cancel_outlined
                : registration.isWithdrawn
                ? Icons.logout_rounded
                : Icons.hourglass_top_rounded,
            color: color,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(
                    'Registration: ${registration.statusLabel}',
                    'Registro: ${registration.statusLabel}',
                  ),
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                BrioText(
                  registration.hasMatch
                      ? 'You have been placed in a match.'
                      : registration.isPending
                      ? (registration.effectiveTrainerDecision == 'NOT_REQUIRED'
                            ? tr(
                                'Waiting for the organizer to review your registration.',
                                'Esperando que el organizador revise tu registro.',
                              )
                            : tr(
                                'The promoter and your trainer must both approve.',
                                'El promotor y tu entrenador deben aprobar.',
                              ))
                      : registration.isApproved
                      ? 'You are eligible to be placed in a match.'
                      : registration.rejectionReason.isNotEmpty
                      ? registration.rejectionReason
                      : 'This registration is no longer active.',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10,
                    height: 1.4,
                  ),
                ),
                // BR-UAT-V6-004: both decisions, so the boxer sees who is
                // still pending.
                // V7-005: documentation and payment shown with them; an
                // approved part stays visible while another is pending.
                if (!registration.isWithdrawn && !registration.hasMatch) ...[
                  const SizedBox(height: 8),
                  RegistrationProgressRows(
                    promoterLabel: tr('Promoter', 'Promotor'),
                    promoter: registration.effectivePromoterDecision,
                    trainerLabel: tr('Trainer', 'Entrenador'),
                    trainer: registration.effectiveTrainerDecision,
                    documentation: documentationState(
                      reviewStatus: registration.documentsReviewStatus,
                      documentsStatus: registration.documentsStatus,
                    ),
                    payment: paymentState(
                      paymentStatus: registration.paymentStatus,
                      registrationStatus: registration.status,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadingRegistrationCard extends StatelessWidget {
  const _LoadingRegistrationCard();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 58,
      child: Center(
        child: CircularProgressIndicator(
          color: AppColors.primary,
          strokeWidth: 2,
        ),
      ),
    );
  }
}

class _RegistrationErrorCard extends StatelessWidget {
  const _RegistrationErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: _cardDecoration,
      child: Row(
        children: [
          const Icon(Icons.cloud_off_outlined, color: Colors.red),
          const SizedBox(width: 10),
          Expanded(
            child: BrioText(
              message,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 10,
              ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: BrioText(tr('Retry', 'Reintentar')),
          ),
        ],
      ),
    );
  }
}

class _DivisionCard extends StatelessWidget {
  const _DivisionCard({required this.event});

  final BrioEvent event;

  @override
  Widget build(BuildContext context) {
    final divisions = event.divisions;

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Tag(label: _translatedValue(divisions.boxingLevelLabel)),
              _Tag(label: _translatedValue(divisions.genderLabel)),
              _Tag(
                label: tr(
                  'Ages ${divisions.minimumAge}–${divisions.maximumAge}',
                  'Edades ${divisions.minimumAge}–${divisions.maximumAge}',
                ),
              ),
            ],
          ),
          if (divisions.ageGroups.isNotEmpty) ...[
            const SizedBox(height: 14),
            _MiniLabel(label: tr('Age groups', 'Grupos de edad')),
            const SizedBox(height: 7),
            BrioText(
              divisions.ageGroups.map(_translatedValue).join(' • '),
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 10.5,
              ),
            ),
          ],
          if (divisions.weightClasses.isNotEmpty) ...[
            const SizedBox(height: 14),
            _MiniLabel(label: tr('Weight classes', 'Categorías de peso')),
            const SizedBox(height: 7),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: divisions.weightClasses
                  .map((weight) => _Tag(label: weight, soft: true))
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}

class _OrganizerCard extends StatelessWidget {
  const _OrganizerCard({required this.organizer, required this.organizerUserId});

  final EventOrganizerSnapshot organizer;
  final String organizerUserId;

  /// The event's organizer (never the viewer); opens whichever profile
  /// type they have: promoter, gym / trainer or boxer.
  String get _profileId =>
      organizerUserId.trim().isNotEmpty ? organizerUserId.trim() : organizer.userId.trim();

  @override
  Widget build(BuildContext context) {
    final photo = organizer.profilePhotoUrl.trim();
    final usable = photo.startsWith('http');
    final fallback = CircleAvatar(
      radius: 23,
      backgroundColor: AppColors.primarySoft,
      child: Icon(
        organizer.role == 'TRAINER' ? Icons.fitness_center_rounded : Icons.business_outlined,
        color: AppColors.goldDark,
      ),
    );
    void open() => openBrioUser(context, _profileId);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration,
      child: Row(
        children: [
          // BR-UAT-V9-003: current photo / logo, tappable like the name.
          Semantics(
            button: true,
            label: tr('View profile', 'Ver perfil'),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: open,
              child: usable
                  ? ClipOval(
                      child: SizedBox(
                        width: 46,
                        height: 46,
                        child: Image.network(
                          photo,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => fallback,
                          loadingBuilder: (_, child, progress) =>
                              progress == null ? child : fallback,
                        ),
                      ),
                    )
                  : fallback,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: open,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BrioText(
                      tr('Organized by', 'Organizado por'),
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 9,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      organizer.displayName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          tr('View profile', 'Ver perfil'),
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 14,
                          color: AppColors.primary,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (organizer.isVerified)
            const Icon(Icons.verified_rounded, color: AppColors.primary),
        ],
      ),
    );
  }
}

class _DetailCard extends StatelessWidget {
  const _DetailCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: _cardDecoration,
      child: Column(children: children),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.showDivider = true,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool showDivider;

  @override
  Widget build(BuildContext context) => BrioInfoRow(
    icon: icon,
    iconColor: AppColors.primary,
    label: label,
    value: value,
    divider: showDivider,
  );
}

class _RegistrationDialog extends StatefulWidget {
  const _RegistrationDialog({
    required this.requireRecordUpload,
    required this.weightClasses,
    required this.ageGroups,
    required this.isPaid,
    required this.formattedFee,
    required this.isMinor,
  });

  final bool requireRecordUpload;
  final List<String> weightClasses;
  final List<String> ageGroups;
  final bool isPaid;
  final String formattedFee;
  final bool isMinor;

  @override
  State<_RegistrationDialog> createState() => _RegistrationDialogState();
}

class _RegistrationDialogState extends State<_RegistrationDialog> {
  final _messageController = TextEditingController();

  /// EVT-UAT-002: files picked on the device (never a typed URL).
  final List<_PickedDocument> _documents = <_PickedDocument>[];
  static const int _maxDocuments = 5;
  static const int _maxDocumentBytes = 10 * 1024 * 1024;
  final _guardianNameController = TextEditingController();
  final _guardianRelationshipController = TextEditingController();
  final _guardianPhoneController = TextEditingController();
  final _guardianEmailController = TextEditingController();
  bool _guardianConsentAccepted = false;
  String? _selectedWeightClass;
  String? _selectedAgeGroup;
  String? _weightClassError;
  String? _ageGroupError;
  String? _recordError;

  @override
  void dispose() {
    _messageController.dispose();
    _guardianNameController.dispose();
    _guardianRelationshipController.dispose();
    _guardianPhoneController.dispose();
    _guardianEmailController.dispose();
    super.dispose();
  }

  Future<void> _pickDocuments() async {
    final room = _maxDocuments - _documents.length;
    if (room <= 0) return;
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
      withData: true,
    );
    if (result == null || !mounted) return;
    String? problem;
    final added = <_PickedDocument>[];
    for (final file in result.files) {
      final bytes = file.bytes;
      final ext = (file.extension ?? '').toLowerCase();
      final type = const {
        'pdf': 'application/pdf',
        'jpg': 'image/jpeg',
        'jpeg': 'image/jpeg',
        'png': 'image/png',
        'webp': 'image/webp',
      }[ext];
      if (bytes == null || type == null) {
        problem = tr(
          'Use a PDF, JPG, PNG or WebP file.',
          'Usa un archivo PDF, JPG, PNG o WebP.',
        );
        continue;
      }
      if (bytes.length > _maxDocumentBytes) {
        problem = tr(
          '${file.name} is larger than 10 MB.',
          '${file.name} pesa más de 10 MB.',
        );
        continue;
      }
      if (added.length >= room) {
        problem = tr(
          'You can upload up to $_maxDocuments documents.',
          'Puedes subir hasta $_maxDocuments documentos.',
        );
        break;
      }
      added.add(_PickedDocument(name: file.name, bytes: bytes, contentType: type));
    }
    setState(() {
      _documents.addAll(added);
      _recordError = problem;
    });
  }

  void _submit() {
    // Events without weight classes or age groups do not ask for them.
    if (widget.weightClasses.isNotEmpty && _selectedWeightClass == null) {
      setState(() {
        _weightClassError = tr('Select a weight class', 'Selecciona una categoría de peso');
      });
      return;
    }

    if (widget.ageGroups.isNotEmpty && _selectedAgeGroup == null) {
      setState(() {
        _ageGroupError = tr('Select an age group', 'Selecciona un grupo de edad');
      });
      return;
    }

    if (widget.requireRecordUpload && _documents.isEmpty) {
      setState(() {
        _recordError = tr(
          'This event requires at least one document.',
          'Este evento requiere al menos un documento.',
        );
      });
      return;
    }

    if (widget.isMinor &&
        (_guardianNameController.text.trim().isEmpty ||
            _guardianRelationshipController.text.trim().isEmpty ||
            _guardianPhoneController.text.trim().isEmpty ||
            !_guardianConsentAccepted)) {
      setState(() {
        _recordError = 'Complete guardian information and consent';
      });
      return;
    }

    Navigator.of(context).pop(
      _RegistrationRequest(
        message: _messageController.text.trim(),
        weightClass: _selectedWeightClass ?? '',
        ageGroup: _selectedAgeGroup ?? '',
        documents: List<_PickedDocument>.unmodifiable(_documents),
        guardian: widget.isMinor
            ? <String, dynamic>{
                'fullName': _guardianNameController.text.trim(),
                'relationship': _guardianRelationshipController.text.trim(),
                'phone': _guardianPhoneController.text.trim(),
                'email': _guardianEmailController.text.trim(),
                'consentAccepted': _guardianConsentAccepted,
              }
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const BrioText('Register for event'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.weightClasses.isNotEmpty)
            DropdownButtonFormField<String>(
              initialValue: _selectedWeightClass,
              decoration: InputDecoration(
                labelText: translateUi('Weight class'),
                errorText: _weightClassError,
                border: const OutlineInputBorder(),
              ),
              items: widget.weightClasses
                  .map(
                    (weight) => DropdownMenuItem<String>(
                      value: weight,
                      child: BrioText(weight),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                setState(() {
                  _selectedWeightClass = value;
                  _weightClassError = null;
                });
              },
            ),
            if (widget.weightClasses.isNotEmpty) const SizedBox(height: 12),
            if (widget.ageGroups.isNotEmpty)
            DropdownButtonFormField<String>(
              initialValue: _selectedAgeGroup,
              decoration: InputDecoration(
                labelText: translateUi('Age group'),
                errorText: _ageGroupError,
                border: const OutlineInputBorder(),
              ),
              items: widget.ageGroups
                  .map(
                    (ageGroup) => DropdownMenuItem<String>(
                      value: ageGroup,
                      child: BrioText(_label(ageGroup)),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                setState(() {
                  _selectedAgeGroup = value;
                  _ageGroupError = null;
                });
              },
            ),
            if (widget.ageGroups.isNotEmpty) const SizedBox(height: 12),
            TextField(
              controller: _messageController,
              maxLines: 3,
              maxLength: 500,
              decoration: InputDecoration(
                labelText: translateUi('Message (optional)'),
                hintText: translateUi(
                  'Share anything the organizer should know',
                ),
                border: OutlineInputBorder(),
              ),
            ),
            if (widget.requireRecordUpload) ...[
              const SizedBox(height: 12),
              _DocumentsField(
                documents: _documents,
                max: _maxDocuments,
                error: _recordError,
                onAdd: _pickDocuments,
                onRemove: (doc) => setState(() => _documents.remove(doc)),
              ),
            ],
            if (widget.isMinor) ...<Widget>[
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.goldSoft,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.goldBorder),
                ),
                child: const Row(
                  children: <Widget>[
                    Icon(
                      Icons.family_restroom_rounded,
                      color: AppColors.goldDark,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: BrioText(
                        'Guardian approval is required because this boxer is under 18.',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _guardianNameController,
                decoration: InputDecoration(
                  labelText: translateUi('Guardian full name'),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _guardianRelationshipController,
                decoration: InputDecoration(
                  labelText: translateUi('Relationship to boxer'),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _guardianPhoneController,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: translateUi('Guardian phone'),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _guardianEmailController,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: translateUi('Guardian email (optional)'),
                  border: OutlineInputBorder(),
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _guardianConsentAccepted,
                activeColor: AppColors.goldDark,
                title: const BrioText(
                  'The guardian consents to this event registration and document review.',
                ),
                onChanged: (value) =>
                    setState(() => _guardianConsentAccepted = value == true),
              ),
            ],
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
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.white,
          ),
          child: BrioText(
            widget.isPaid
                ? '${tr('Continue to payment', 'Continuar al pago')} • ${widget.formattedFee}'
                : tr('Submit registration', 'Enviar inscripción'),
          ),
        ),
      ],
    );
  }
}

class _RegistrationRequest {
  const _RegistrationRequest({
    required this.message,
    required this.weightClass,
    required this.ageGroup,
    required this.documents,
    required this.guardian,
  });

  final String message;
  final String weightClass;
  final String ageGroup;
  final List<_PickedDocument> documents;
  final Map<String, dynamic>? guardian;
}

class _PickedDocument {
  const _PickedDocument({
    required this.name,
    required this.bytes,
    required this.contentType,
  });

  final String name;
  final Uint8List bytes;
  final String contentType;

  bool get isPdf => contentType == 'application/pdf';
}

/// EVT-UAT-002: "Upload document" with the chosen files listed underneath.
class _DocumentsField extends StatelessWidget {
  const _DocumentsField({
    required this.documents,
    required this.max,
    required this.onAdd,
    required this.onRemove,
    this.error,
  });

  final List<_PickedDocument> documents;
  final int max;
  final VoidCallback onAdd;
  final ValueChanged<_PickedDocument> onRemove;
  final String? error;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BrioText(
          tr('Documents', 'Documentos'),
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        ),
        const SizedBox(height: 2),
        BrioText(
          tr(
            'Boxing record, medical or ID. PDF or photo, up to 10 MB each (max $max).',
            'Récord, médico o identificación. PDF o foto, hasta 10 MB cada uno (máx. $max).',
          ),
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
        ),
        const SizedBox(height: 8),
        for (final doc in documents)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.fromLTRB(10, 4, 2, 4),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.divider),
            ),
            child: Row(
              children: [
                Icon(
                  doc.isPdf ? Icons.picture_as_pdf_outlined : Icons.image_outlined,
                  size: 20,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: BrioText(
                    doc.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: tr('Remove', 'Quitar'),
                  onPressed: () => onRemove(doc),
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
              ],
            ),
          ),
        if (documents.length < max)
          OutlinedButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.upload_file_rounded, size: 18),
            label: BrioText(tr('Upload document', 'Subir documento')),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: BorderSide(color: error != null ? AppColors.error : AppColors.primary),
              minimumSize: const Size.fromHeight(44),
            ),
          ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: BrioText(
              error!,
              style: const TextStyle(color: AppColors.error, fontSize: 12),
            ),
          ),
      ],
    );
  }
}

class _BottomButton extends StatelessWidget {
  const _BottomButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.destructive = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 11, 18, 12),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: SizedBox(
          height: 50,
          child: FilledButton.icon(
            onPressed: onPressed,
            style: FilledButton.styleFrom(
              backgroundColor: destructive
                  ? AppColors.error
                  : AppColors.primary,
              foregroundColor: AppColors.white,
            ),
            icon: Icon(icon),
            label: BrioOneLine(label),
          ),
        ),
      ),
    );
  }
}

class _BottomNotice extends StatelessWidget {
  const _BottomNotice({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.all(15),
        color: AppColors.surface,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: AppColors.textSecondary, size: 19),
            const SizedBox(width: 8),
            Flexible(
              child: BrioText(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return BrioText(
      title,
      style: const TextStyle(
        color: AppColors.textPrimary,
        fontSize: 14,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, this.soft = false});
  final String label;
  final bool soft;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: soft ? AppColors.goldSoft : AppColors.primarySoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: BrioText(
        label,
        style: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 9,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _MiniLabel extends StatelessWidget {
  const _MiniLabel({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return BrioText(
      label,
      style: const TextStyle(
        color: AppColors.textPrimary,
        fontSize: 10,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

BoxDecoration get _cardDecoration {
  return BoxDecoration(
    color: AppColors.surface,
    borderRadius: BorderRadius.circular(13),
    border: Border.all(color: AppColors.border),
  );
}

String _value(String value) {
  return value.trim().isEmpty
      ? tr('Not provided', 'No proporcionado')
      : value.trim();
}

String _timeRange(EventSchedule schedule) {
  if (schedule.startTime.isEmpty) {
    return tr('Not provided', 'No proporcionado');
  }

  if (schedule.endTime.isEmpty) {
    return '${schedule.startTime} ${schedule.timezone}';
  }

  return '${schedule.startTime} – ${schedule.endTime} ${schedule.timezone}';
}

String _deadline(EventRegistrationSettings registration) {
  if (registration.deadlineDate.isEmpty) {
    return tr('Not provided', 'No proporcionado');
  }

  if (registration.deadlineTime.isEmpty) {
    return registration.deadlineDate;
  }

  return '${registration.deadlineDate} • ${registration.deadlineTime}';
}

String _label(String value) {
  return value
      .trim()
      .toLowerCase()
      .split('_')
      .where((part) => part.isNotEmpty)
      .map(
        (part) => '${part.substring(0, 1).toUpperCase()}${part.substring(1)}',
      )
      .join(' ');
}

String _translatedValue(String value) {
  final normalized = value.trim().toUpperCase().replaceAll(' ', '_');

  const spanish = <String, String>{
    'SPARRING': 'Sparring',
    'AMATEUR': 'Amateur',
    'PROFESSIONAL': 'Profesional',
    'BOTH': 'Ambos',
    'MALE': 'Masculino',
    'FEMALE': 'Femenino',
    'MIXED': 'Mixto',
    'KIDS_8_12': 'Niños 8–12',
    'TEENS_13_17': 'Adolescentes 13–17',
    'ADULTS_18_PLUS': 'Adultos 18+',
  };

  if (AppLocaleController.instance.isSpanish) {
    return spanish[normalized] ?? _label(value);
  }

  return _label(value);
}

/// Picks documents for an existing registration.
class _DocumentsDialog extends StatefulWidget {
  const _DocumentsDialog();

  @override
  State<_DocumentsDialog> createState() => _DocumentsDialogState();
}

class _DocumentsDialogState extends State<_DocumentsDialog> {
  final List<_PickedDocument> _documents = <_PickedDocument>[];
  String? _error;

  Future<void> _pick() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
      withData: true,
    );
    if (result == null || !mounted) return;
    String? problem;
    for (final file in result.files) {
      final ext = (file.extension ?? '').toLowerCase();
      final type = const {
        'pdf': 'application/pdf',
        'jpg': 'image/jpeg',
        'jpeg': 'image/jpeg',
        'png': 'image/png',
        'webp': 'image/webp',
      }[ext];
      if (file.bytes == null || type == null || file.bytes!.length > 10 * 1024 * 1024) {
        problem = tr(
          'Use a PDF or image up to 10 MB.',
          'Usa un PDF o una imagen de hasta 10 MB.',
        );
        continue;
      }
      if (_documents.length >= 5) break;
      _documents.add(_PickedDocument(name: file.name, bytes: file.bytes!, contentType: type));
    }
    setState(() => _error = problem);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: BrioText(tr('Upload documents', 'Subir documentos')),
      content: SingleChildScrollView(
        child: _DocumentsField(
          documents: _documents,
          max: 5,
          error: _error,
          onAdd: _pick,
          onRemove: (doc) => setState(() => _documents.remove(doc)),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: BrioText(tr('Cancel', 'Cancelar')),
        ),
        FilledButton(
          onPressed: _documents.isEmpty
              ? null
              : () => Navigator.of(context).pop(List<_PickedDocument>.of(_documents)),
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          child: BrioText(tr('Upload', 'Subir')),
        ),
      ],
    );
  }
}
