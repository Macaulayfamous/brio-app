import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';

import '../../../../core/theme/app_colors.dart';
import '../../models/brio_event.dart';
import '../../models/event_registration.dart';
import '../../services/event_registration_service.dart';
import '../../services/event_service.dart';
import 'boxer_event_detail_screen.dart';

class BoxerEventRegistrationsScreen extends StatefulWidget {
  const BoxerEventRegistrationsScreen({super.key});

  @override
  State<BoxerEventRegistrationsScreen> createState() =>
      _BoxerEventRegistrationsScreenState();
}

class _BoxerEventRegistrationsScreenState
    extends State<BoxerEventRegistrationsScreen> {
  late final EventRegistrationService _registrationService;
  late final EventService _eventService;

  List<EventRegistration> _registrations = const <EventRegistration>[];
  bool _isLoading = true;
  bool _isOpeningEvent = false;
  String? _errorMessage;
  String _selectedStatus = 'ALL';

  @override
  void initState() {
    super.initState();
    _registrationService = EventRegistrationService();
    _eventService = EventService();
    _loadRegistrations();
  }

  @override
  void dispose() {
    _registrationService.dispose();
    _eventService.dispose();
    super.dispose();
  }

  List<EventRegistration> get _visibleRegistrations {
    if (_selectedStatus == 'ALL') {
      return _registrations;
    }

    if (_selectedStatus == 'MATCHED') {
      return _registrations.where((item) => item.hasMatch).toList();
    }

    return _registrations.where((item) {
      if (_selectedStatus == 'PENDING') return item.isPending;
      return item.status.toUpperCase() == _selectedStatus;
    }).toList();
  }

  Future<void> _loadRegistrations({bool showLoading = true}) async {
    if (showLoading) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final registrations = await _registrationService.getMyRegistrations();

      registrations.sort((first, second) {
        return second.createdAt.compareTo(first.createdAt);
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
    final value = error.toString().replaceFirst('ApiException: ', '').trim();

    return value.isEmpty ? 'Could not load your event registrations.' : value;
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: BrioText(message)));
  }

  Future<void> _openRegistration(EventRegistration registration) async {
    if (_isOpeningEvent) {
      return;
    }

    setState(() {
      _isOpeningEvent = true;
    });

    try {
      // BR-UAT-V6-002: always open the full event (weight categories, age
      // groups, documents, price), so re-registering from Solicitudes >
      // Eventos shows exactly the same form as the main Events route. The
      // summary inside the registration does not carry those settings.
      BrioEvent? event;
      try {
        event = await _eventService.getEvent(registration.eventId);
      } catch (_) {
        event = registration.event;
      }
      if (event == null) {
        throw Exception(tr('This event is no longer available.', 'Este evento ya no está disponible.'));
      }

      if (!mounted) {
        return;
      }

      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) {
            return BoxerEventDetailScreen(event: event!);
          },
        ),
      );

      if (mounted) {
        await _loadRegistrations(showLoading: false);
      }
    } catch (error) {
      if (mounted) {
        _showMessage(_cleanError(error));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isOpeningEvent = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppColors.background,
        surfaceTintColor: AppColors.background,
        elevation: 0,
        title: const BrioText(
          'My registrations',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 21,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _isLoading
                ? null
                : () => _loadRegistrations(showLoading: false),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            _StatusFilter(
              selectedStatus: _selectedStatus,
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
        child: CircularProgressIndicator(
          color: AppColors.primary,
          strokeWidth: 2.2,
        ),
      );
    }

    if (_errorMessage != null) {
      return _StateView(
        icon: Icons.cloud_off_outlined,
        title: 'Could not load registrations',
        message: _errorMessage!,
        buttonLabel: 'Try again',
        onPressed: _loadRegistrations,
      );
    }

    if (_visibleRegistrations.isEmpty) {
      return _StateView(
        icon: Icons.event_note_outlined,
        title: _selectedStatus == 'ALL'
            ? 'No event registrations'
            : tr(
                'No ${_statusLabel(_selectedStatus).toLowerCase()} registrations',
                'Sin inscripciones: ${translateUi(_statusLabel(_selectedStatus)).toLowerCase()}',
              ),
        message: _selectedStatus == 'ALL'
            ? 'Events you register for will appear here.'
            : 'Choose another status to see your registrations.',
      );
    }

    return Stack(
      children: [
        RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () => _loadRegistrations(showLoading: false),
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 32),
            itemCount: _visibleRegistrations.length,
            separatorBuilder: (_, __) => const SizedBox(height: 13),
            itemBuilder: (context, index) {
              final registration = _visibleRegistrations[index];

              return _RegistrationCard(
                registration: registration,
                onTap: () => _openRegistration(registration),
              );
            },
          ),
        ),
        if (_isOpeningEvent)
          Positioned.fill(
            child: ColoredBox(
              color: Colors.black.withValues(alpha: 0.08),
              child: const Center(
                child: CircularProgressIndicator(
                  color: AppColors.primary,
                  strokeWidth: 2.2,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _StatusFilter extends StatelessWidget {
  const _StatusFilter({required this.selectedStatus, required this.onSelected});

  final String selectedStatus;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    const statuses = <String>[
      'ALL',
      'PENDING',
      'APPROVED',
      'MATCHED',
      'REJECTED',
      'WITHDRAWN',
    ];

    return SizedBox(
      height: 45,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        itemCount: statuses.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final status = statuses[index];
          final selected = status == selectedStatus;

          return ChoiceChip(
            selected: selected,
            showCheckmark: false,
            label: BrioText(_statusLabel(status)),
            onSelected: (_) => onSelected(status),
            selectedColor: AppColors.primary,
            backgroundColor: AppColors.surface,
            side: BorderSide(
              color: selected ? AppColors.primary : AppColors.border,
            ),
            labelStyle: TextStyle(
              color: selected ? AppColors.white : AppColors.textPrimary,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          );
        },
      ),
    );
  }
}

class _RegistrationCard extends StatelessWidget {
  const _RegistrationCard({required this.registration, required this.onTap});

  final EventRegistration registration;
  final VoidCallback onTap;

  Color get _statusColor {
    if (registration.hasMatch || registration.isApproved) {
      return Colors.green;
    }

    if (registration.isRejected || registration.isWithdrawn) {
      return Colors.red;
    }

    return Colors.orange;
  }

  String get _eventName {
    final event = registration.event;
    return event?.eventName.isNotEmpty == true
        ? event!.eventName
        : 'Boxing event';
  }

  @override
  Widget build(BuildContext context) {
    final event = registration.event;
    final color = _statusColor;

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 43,
                    height: 43,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.event_available_outlined,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        BrioText(
                          _eventName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (event != null) ...[
                          const SizedBox(height: 4),
                          BrioText(
                            event.organizer.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 9.5,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Flexible(
                    flex: 3,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: BrioText(
                        registration.hasMatch
                            ? 'Match assigned'
                            : registration.statusLabel,
                        maxLines: 2,
                        style: TextStyle(
                          color: color,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: BrioText(
                      registration.division.boxingLevelLabel,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Wrap(
                  spacing: 13,
                  runSpacing: 7,
                  children: [
                    _Info(
                      icon: Icons.monitor_weight_outlined,
                      value:
                          '${registration.division.weightKg.toStringAsFixed(1)} kg',
                    ),
                    _Info(
                      icon: Icons.cake_outlined,
                      value: '${registration.division.age} years',
                    ),
                    _Info(
                      icon: Icons.groups_outlined,
                      value: registration.division.genderLabel,
                    ),
                    if (event != null)
                      _Info(
                        icon: Icons.calendar_today_outlined,
                        value: event.schedule.eventDate,
                      ),
                  ],
                ),
              ),
              if (registration.isRejected &&
                  registration.rejectionReason.trim().isNotEmpty) ...[
                const SizedBox(height: 11),
                BrioText(
                  'Reason: ${registration.rejectionReason}',
                  style: const TextStyle(
                    color: Colors.red,
                    fontSize: 9.5,
                    height: 1.4,
                  ),
                ),
              ],
              if (registration.hasMatch) ...[
                const SizedBox(height: 11),
                const Row(
                  children: [
                    Icon(
                      Icons.sports_mma_outlined,
                      color: AppColors.primary,
                      size: 17,
                    ),
                    SizedBox(width: 7),
                    Expanded(
                      child: BrioText(
                        'Your organizer has placed you in a match.',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.icon, required this.value});

  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: AppColors.primary, size: 14),
        const SizedBox(width: 5),
        Flexible(
          child: BrioText(
            value,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 9,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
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
            Icon(icon, color: AppColors.primary, size: 48),
            const SizedBox(height: 15),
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
                height: 1.4,
              ),
            ),
            if (buttonLabel != null && onPressed != null) ...[
              const SizedBox(height: 17),
              FilledButton(onPressed: onPressed, child: BrioText(buttonLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

String _statusLabel(String status) {
  if (status == 'ALL') {
    return 'All';
  }
  switch (status) {
    case 'PENDING':
      return tr('Pending', 'Pendiente');
    case 'PENDING_TRAINER_APPROVAL':
      return tr('Pending trainer approval', 'Pendiente de aprobación del entrenador');
    case 'PENDING_PROMOTER_APPROVAL':
      return tr('Pending promoter approval', 'Pendiente de aprobación del promotor');
  }

  return status
      .toLowerCase()
      .split('_')
      .map(
        (part) => '${part.substring(0, 1).toUpperCase()}${part.substring(1)}',
      )
      .join(' ');
}
