import '../../../../core/ui/brio_ui.dart';
import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';

import '../../../../core/theme/app_colors.dart';
import '../../models/brio_event.dart';
import '../../services/event_service.dart';
import 'event_registrations_screen.dart';
import 'event_match_suggestions_screen.dart';
import 'event_fight_card_screen.dart';
import 'event_weigh_ins_screen.dart';
import 'event_virtual_bell_screen.dart';
import '../../../achievements/screens/organizer/event_achievements_screen.dart';
import '../../../payments/screens/event_payments_screen.dart';
import '../../../event_documents/screens/event_documents_screen.dart';
import '../../../event_documents/screens/safety_documents_screen.dart' show RetentionPolicyNote;
import '../create_event/create_event_screen.dart';
import '../../../../core/widgets/app_snackbar.dart';
import '../../widgets/event_live_section.dart';
import '../../../shop/widgets/shop_ui.dart';
import '../../../staff/event_staff_screen.dart';

class OrganizerEventDetailScreen extends StatefulWidget {
  const OrganizerEventDetailScreen({required this.initialEvent, super.key});

  final BrioEvent initialEvent;

  @override
  State<OrganizerEventDetailScreen> createState() {
    return _OrganizerEventDetailScreenState();
  }
}

class _OrganizerEventDetailScreenState
    extends State<OrganizerEventDetailScreen> {
  late final EventService _eventService;
  late BrioEvent _event;

  bool _isRefreshing = false;
  bool _isUpdating = false;

  @override
  void initState() {
    super.initState();

    _eventService = EventService();
    _event = widget.initialEvent;
  }

  @override
  void dispose() {
    _eventService.dispose();

    super.dispose();
  }

  Future<void> _refreshEvent() async {
    if (_isRefreshing) {
      return;
    }

    setState(() {
      _isRefreshing = true;
    });

    try {
      final event = await _eventService.getEvent(_event.eventId);

      if (!mounted) {
        return;
      }

      setState(() {
        _event = event;
        _isRefreshing = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isRefreshing = false;
      });

      _showMessage(_errorMessage(error));
    }
  }

  void _showChangeHistory() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              BrioText(
                tr(
                  'Published event history • v${_event.publishedVersion}',
                  'Historial del evento publicado • v${_event.publishedVersion}',
                ),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              if (_event.changeHistory.isEmpty)
                const BrioText('No published changes have been recorded yet.')
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _event.changeHistory.length,
                    separatorBuilder: (context, index) => const Divider(),
                    itemBuilder: (context, index) {
                      final change = _event.changeHistory.reversed.elementAt(
                        index,
                      );
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: AppColors.goldSoft,
                          child: BrioText('v${change.version}'),
                        ),
                        title: BrioText(change.fields.join(', ')),
                        subtitle: BrioText(change.changedAt),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _performAction({
    required Future<BrioEvent> Function() action,
    required String successMessage,
  }) async {
    if (_isUpdating) {
      return;
    }

    setState(() {
      _isUpdating = true;
    });

    try {
      final updatedEvent = await action();

      if (!mounted) {
        return;
      }

      setState(() {
        _event = updatedEvent;
        _isUpdating = false;
      });

      _showMessage(successMessage);
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isUpdating = false;
      });

      _showMessage(_errorMessage(error));
    }
  }

  String _errorMessage(Object error) {
    final value = error.toString().replaceFirst('ApiException: ', '').trim();

    return value.isEmpty ? 'Something went wrong.' : value;
  }

  void _showMessage(String message) {
    AppSnackbar.auto(context, message: message);
  }

  Future<bool> _confirmAction({
    required String title,
    required String message,
    required String actionLabel,
    bool destructive = false,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: BrioText(title),
          content: BrioText(message),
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
              style: FilledButton.styleFrom(
                backgroundColor: destructive ? Colors.red : AppColors.primary,
              ),
              child: BrioText(actionLabel),
            ),
          ],
        );
      },
    );

    return confirmed ?? false;
  }

  Future<void> _publishEvent() async {
    final confirmed = await _confirmAction(
      title: 'Publish event?',
      message:
          'Publishing makes this event visible to eligible fighters and opens registration.',
      actionLabel: 'Publish',
    );

    if (!confirmed) {
      return;
    }

    await _performAction(
      action: () {
        return _eventService.publishEvent(_event.eventId);
      },
      successMessage: 'Event published successfully.',
    );
  }

  Future<void> _closeRegistration() async {
    final confirmed = await _confirmAction(
      title: 'Close registration?',
      message: 'Fighters will no longer be able to register for this event.',
      actionLabel: 'Close registration',
    );

    if (!confirmed) {
      return;
    }

    await _performAction(
      action: () {
        return _eventService.closeRegistration(_event.eventId);
      },
      successMessage: 'Event registration closed.',
    );
  }

  Future<void> _startEvent() async {
    final confirmed = await _confirmAction(
      title: 'Start event?',
      message:
          'The event will become live and the virtual bell can be used for assigned rings.',
      actionLabel: 'Start event',
    );

    if (!confirmed) {
      return;
    }

    await _performAction(
      action: () {
        return _eventService.startEvent(_event.eventId);
      },
      successMessage: 'Event started successfully.',
    );
  }

  Future<void> _completeEvent() async {
    final confirmed = await _confirmAction(
      title: 'Complete event?',
      message:
          'Only complete the event after all active matches and results have been handled.',
      actionLabel: 'Complete event',
    );

    if (!confirmed) {
      return;
    }

    await _performAction(
      action: () {
        return _eventService.completeEvent(_event.eventId);
      },
      successMessage: 'Event completed successfully.',
    );
  }

  Future<void> _cancelEvent() async {
    final reasonController = TextEditingController();

    final reason = await showDialog<String?>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const BrioText('Cancel event?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const BrioText(
                'This will cancel the event for organizers, trainers and fighters.',
              ),
              const SizedBox(height: 14),
              TextField(
                controller: reasonController,
                maxLines: 3,
                maxLength: 500,
                decoration: InputDecoration(
                  labelText: translateUi('Reason (optional)'),
                  hintText: translateUi(
                    'Explain why the event is being cancelled',
                  ),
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
              child: const BrioText('Keep event'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(reasonController.text.trim());
              },
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              child: const BrioText('Cancel event'),
            ),
          ],
        );
      },
    );

    reasonController.dispose();

    if (reason == null) {
      return;
    }

    await _performAction(
      action: () {
        return _eventService.cancelEvent(
          eventId: _event.eventId,
          reason: reason,
        );
      },
      successMessage: 'Event cancelled.',
    );
  }

  Future<void> _openFightCard() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) {
          return EventFightCardScreen(event: _event);
        },
      ),
    );

    if (mounted) {
      await _refreshEvent();
    }
  }

  Future<void> _openAchievements() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => EventAchievementsScreen(
          eventId: _event.eventId,
          eventName: _event.eventName,
        ),
      ),
    );
  }

  List<String> get _ringNames {
    final configured = _event.ringConfiguration.ringNames
        .where((name) => name.trim().isNotEmpty)
        .toList();

    if (configured.isNotEmpty) {
      return configured;
    }

    return List<String>.generate(
      _event.ringConfiguration.numberOfRings,
      (index) => 'Ring ${index + 1}',
    );
  }

  Future<void> _openVirtualBell() async {
    final rings = _ringNames;

    if (rings.isEmpty) {
      _showMessage('This event does not have a configured ring.');
      return;
    }

    String? selectedRing;

    if (rings.length == 1) {
      selectedRing = rings.first;
    } else {
      selectedRing = await showDialog<String>(
        context: context,
        builder: (dialogContext) {
          return SimpleDialog(
            title: const BrioText('Select a ring'),
            children: List<Widget>.generate(rings.length, (index) {
              final ringName = rings[index];

              return SimpleDialogOption(
                onPressed: () {
                  Navigator.of(dialogContext).pop(ringName);
                },
                child: Row(
                  children: [
                    const Icon(
                      Icons.sports_mma_outlined,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 12),
                    Flexible(child: BrioText(ringName)),
                  ],
                ),
              );
            }),
          );
        },
      );
    }

    if (!mounted || selectedRing == null) {
      return;
    }

    final ringIndex = rings.indexOf(selectedRing);
    final ringId = 'ring-${ringIndex + 1}';

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) {
          return EventVirtualBellScreen(
            event: _event,
            ringId: ringId,
            ringName: selectedRing!,
          );
        },
      ),
    );

    if (mounted) {
      await _refreshEvent();
    }
  }

  String get _statusLabel {
    if ((_event.isPublished ||
            _event.status.toUpperCase() == 'REGISTRATION_CLOSED') &&
        !_event.registration.isOpen) {
      return translateUi('Registration closed');
    }

    if (_event.isInProgress) {
      return 'Live';
    }

    return _event.statusLabel;
  }

  Color get _statusColor {
    if (_event.isCancelled) {
      return Colors.red;
    }

    if (_event.isCompleted) {
      return Colors.green;
    }

    if (_event.isInProgress) {
      return Colors.orange;
    }

    if (_event.isPublished) {
      return AppColors.primary;
    }

    return AppColors.textSecondary;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isUpdating,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _isUpdating) {
          _showMessage('Please wait for the event update to finish.');
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          surfaceTintColor: AppColors.background,
          elevation: 0,
          title: const BrioText(
            'Manage event',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          actions: [
            if (_event.isPublished)
              IconButton(
                tooltip: translateUi('Published change history'),
                onPressed: _showChangeHistory,
                icon: const Icon(Icons.history_rounded),
              ),
            IconButton(
              tooltip: translateUi('Edit event'),
              onPressed: _isUpdating
                  ? null
                  : () async {
                      final updated = await Navigator.of(context)
                          .push<BrioEvent>(
                            MaterialPageRoute<BrioEvent>(
                              builder: (_) =>
                                  CreateEventScreen(existing: _event),
                            ),
                          );
                      if (updated != null && mounted) {
                        setState(() => _event = updated);
                      }
                    },
              icon: const Icon(Icons.edit_calendar_outlined),
            ),
            IconButton(
              tooltip: translateUi('Event documents'),
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => EventDocumentsScreen(
                    eventId: _event.eventId,
                    organizerMode: true,
                  ),
                ),
              ),
              icon: const Icon(Icons.folder_copy_outlined),
            ),
            IconButton(
              onPressed: _isRefreshing || _isUpdating ? null : _refreshEvent,
              icon: _isRefreshing
                  ? const SizedBox(
                      width: 19,
                      height: 19,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primary,
                      ),
                    )
                  : const Icon(Icons.refresh_rounded),
              tooltip: translateUi('Refresh event'),
            ),
          ],
        ),
        body: Stack(
          children: [
            RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _refreshEvent,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 34),
                children: [
                  _EventHeaderCard(
                    event: _event,
                    statusLabel: _statusLabel,
                    statusColor: _statusColor,
                  ),

                  // PR-UAT-V5-002: document retention policy (not on drafts).
                  if (_event.status.toUpperCase() != 'DRAFT') ...[
                    const SizedBox(height: 12),
                    RetentionPolicyNote(text: RetentionPolicyNote.fallback()),
                  ],

                  const SizedBox(height: 16),

                  _StatisticsGrid(event: _event),

                  // RF-008 – RF-013: what the community sees on the event page.
                  if (_event.status.toUpperCase() != 'DRAFT') ...[
                    const SizedBox(height: 16),
                    EventLiveSection(key: ValueKey(_event.status), event: _event),
                  ],

                  const SizedBox(height: 24),

                  // RF-125: Event staff (after publication, until the event ends).
                  if (!['DRAFT', 'COMPLETED', 'CANCELLED'].contains(_event.status.toUpperCase())) ...[
                    ShopButton(
                      label: tr('Event staff', 'Personal del evento'),
                      icon: Icons.badge_outlined,
                      outline: true,
                      onTap: () => Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(builder: (_) => EventStaffScreen(event: _event)),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  const _SectionTitle(title: 'Event management'),

                  const SizedBox(height: 10),

                  _ManagementGrid(
                    event: _event,
                    onRegistrations: () async {
                      await Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) {
                            return EventRegistrationsScreen(
                              eventId: _event.eventId,
                              eventName: _event.eventName,
                            );
                          },
                        ),
                      );

                      if (!mounted) {
                        return;
                      }

                      await _refreshEvent();
                    },
                    onMatches: () async {
                      await Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) {
                            return EventMatchSuggestionsScreen(
                              eventId: _event.eventId,
                              eventName: _event.eventName,
                            );
                          },
                        ),
                      );

                      if (!mounted) {
                        return;
                      }

                      await _refreshEvent();
                    },
                    onFightCard: _openFightCard,
                    onWeighIns: () async {
                      await Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => EventWeighInsScreen(
                            eventId: _event.eventId,
                            eventName: _event.eventName,
                            eventStatus: _event.status,
                          ),
                        ),
                      );
                    },
                    onVirtualBell: _openVirtualBell,
                    onAchievements: _openAchievements,
                    onPayments: () async {
                      await Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => EventPaymentsScreen(
                            eventId: _event.eventId,
                            eventName: _event.eventName,
                            currency: _event.registration.currency,
                          ),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 24),

                  const _SectionTitle(title: 'Event details'),

                  const SizedBox(height: 10),

                  _DetailCard(
                    children: [
                      _DetailRow(
                        icon: Icons.calendar_today_outlined,
                        label: 'Date',
                        value: _displayValue(_event.schedule.eventDate),
                      ),
                      _DetailRow(
                        icon: Icons.schedule_outlined,
                        label: 'Time',
                        value: _timeValue(_event),
                      ),
                      _DetailRow(
                        icon: Icons.location_on_outlined,
                        label: 'Venue',
                        value: _displayValue(_event.displayLocation),
                      ),
                      _DetailRow(
                        icon: Icons.sports_mma_outlined,
                        label: 'Event type',
                        value: _event.eventTypeLabel,
                      ),
                      _DetailRow(
                        icon: Icons.groups_outlined,
                        label: 'Boxing level',
                        value: _event.divisions.boxingLevelLabel,
                      ),
                      _DetailRow(
                        icon: Icons.payments_outlined,
                        label: 'Registration fee',
                        value: _event.registration.formattedFee,
                        showDivider: false,
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  const _SectionTitle(title: 'Ring and timer'),

                  const SizedBox(height: 10),

                  _DetailCard(
                    children: [
                      _DetailRow(
                        icon: Icons.grid_view_outlined,
                        label: 'Rings',
                        value: _event.ringConfiguration.numberOfRings
                            .toString(),
                      ),
                      _DetailRow(
                        icon: Icons.repeat_rounded,
                        label: 'Rounds',
                        value: _event.timer.numberOfRounds.toString(),
                      ),
                      _DetailRow(
                        icon: Icons.timer_outlined,
                        label: 'Round duration',
                        value: _event.timer.roundDurationLabel,
                      ),
                      _DetailRow(
                        icon: Icons.pause_outlined,
                        label: 'Rest duration',
                        value: _event.timer.restDurationLabel,
                        showDivider: false,
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  const _SectionTitle(title: 'Event actions'),

                  const SizedBox(height: 10),

                  _EventActions(
                    event: _event,
                    isUpdating: _isUpdating,
                    onPublish: _publishEvent,
                    onCloseRegistration: _closeRegistration,
                    onStart: _startEvent,
                    onComplete: _completeEvent,
                    onCancel: _cancelEvent,
                  ),
                ],
              ),
            ),

            if (_isUpdating)
              Positioned.fill(
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: 0.15),
                  child: const Center(
                    child: Card(
                      child: Padding(
                        padding: EdgeInsets.all(18),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 21,
                              height: 21,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.primary,
                              ),
                            ),
                            SizedBox(width: 12),
                            Flexible(
                              child: BrioText(
                                'Updating event...',
                                style: TextStyle(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _EventHeaderCard extends StatelessWidget {
  const _EventHeaderCard({
    required this.event,
    required this.statusLabel,
    required this.statusColor,
  });

  final BrioEvent event;
  final String statusLabel;
  final Color statusColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 50,
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.sports_mma_rounded,
                  color: AppColors.white,
                  size: 26,
                ),
              ),

              const SizedBox(width: 13),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BrioText(
                      event.eventName.trim().isEmpty
                          ? 'Untitled event'
                          : event.eventName,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                      ),
                    ),

                    const SizedBox(height: 5),

                    BrioText(
                      event.eventTypeLabel,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 15),

          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: BrioText(
                        statusLabel,
                        style: TextStyle(
                          color: statusColor,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: BrioText(
                  event.eventId,
                  maxLines: 1,
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 9,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatisticsGrid extends StatelessWidget {
  const _StatisticsGrid({required this.event});

  final BrioEvent event;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _StatisticCard(
                icon: Icons.person_add_alt_outlined,
                value: event.statistics.registrationCount,
                label: 'Registered',
              ),
            ),

            const SizedBox(width: 10),

            Expanded(
              child: _StatisticCard(
                icon: Icons.verified_user_outlined,
                value: event.statistics.approvedFighterCount,
                label: 'Approved',
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        Row(
          children: [
            Expanded(
              child: _StatisticCard(
                icon: Icons.auto_awesome_outlined,
                value: event.statistics.suggestedMatchCount,
                label: 'Suggestions',
              ),
            ),

            const SizedBox(width: 10),

            Expanded(
              child: _StatisticCard(
                icon: Icons.sports_mma_outlined,
                value: event.statistics.confirmedMatchCount,
                label: 'Confirmed',
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatisticCard extends StatelessWidget {
  const _StatisticCard({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 37,
            height: 37,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: AppColors.primary, size: 19),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BrioText(
                  '$value',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                BrioText(
                  label,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 9.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ManagementGrid extends StatelessWidget {
  const _ManagementGrid({
    required this.event,
    required this.onRegistrations,
    required this.onMatches,
    required this.onFightCard,
    required this.onWeighIns,
    required this.onVirtualBell,
    required this.onAchievements,
    required this.onPayments,
  });

  final BrioEvent event;
  final VoidCallback onRegistrations;
  final VoidCallback onMatches;
  final VoidCallback onFightCard;
  final VoidCallback onWeighIns;
  final VoidCallback onVirtualBell;
  final VoidCallback onAchievements;
  final VoidCallback onPayments;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _ManagementTile(
                icon: Icons.groups_outlined,
                title: 'Registered fighters',
                value: '${event.statistics.registrationCount}',
                onTap: onRegistrations,
              ),
            ),

            const SizedBox(width: 10),

            Expanded(
              child: _ManagementTile(
                icon: Icons.auto_awesome_outlined,
                title: 'Match suggestions',
                value: '${event.statistics.suggestedMatchCount}',
                onTap: onMatches,
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        Row(
          children: [
            Expanded(
              child: _ManagementTile(
                icon: Icons.format_list_numbered_rounded,
                title: 'Fight card',
                value: '${event.statistics.confirmedMatchCount}',
                onTap: onFightCard,
              ),
            ),

            const SizedBox(width: 10),

            Expanded(
              child: _ManagementTile(
                icon: Icons.notifications_active_outlined,
                title: 'Virtual bell',
                value: event.isInProgress
                    ? 'Live'
                    : '${event.ringConfiguration.numberOfRings} rings',
                onTap: onVirtualBell,
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        _ManagementTile(
          icon: Icons.monitor_weight_outlined,
          title: 'Official weigh-ins',
          value: 'Record fighter weights',
          onTap: onWeighIns,
        ),

        const SizedBox(height: 10),

        _ManagementTile(
          icon: Icons.payments_outlined,
          title: 'Registration payments',
          value: event.registration.isPaid
              ? event.registration.formattedFee
              : 'Free event',
          onTap: onPayments,
        ),

        const SizedBox(height: 10),

        _ManagementTile(
          icon: Icons.workspace_premium_outlined,
          title: 'Verified achievements',
          value: 'Issue official records',
          onTap: onAchievements,
        ),
      ],
    );
  }
}

class _ManagementTile extends StatelessWidget {
  const _ManagementTile({
    required this.icon,
    required this.title,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 119,
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 35,
                    height: 35,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(icon, color: AppColors.primary, size: 18),
                  ),

                  const Spacer(),

                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: AppColors.textSecondary,
                    size: 13,
                  ),
                ],
              ),

              const Spacer(),

              BrioText(
                value,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),

              const SizedBox(height: 3),

              BrioText(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 9.5,
                ),
              ),
            ],
          ),
        ),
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
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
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

class _EventActions extends StatelessWidget {
  const _EventActions({
    required this.event,
    required this.isUpdating,
    required this.onPublish,
    required this.onCloseRegistration,
    required this.onStart,
    required this.onComplete,
    required this.onCancel,
  });

  final BrioEvent event;
  final bool isUpdating;

  final VoidCallback onPublish;
  final VoidCallback onCloseRegistration;
  final VoidCallback onStart;
  final VoidCallback onComplete;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final actions = <Widget>[];

    if (event.isDraft) {
      actions.add(
        _ActionButton(
          icon: Icons.public_rounded,
          label: 'Publish event',
          onPressed: isUpdating ? null : onPublish,
        ),
      );
    }

    if (event.isPublished && event.registration.isOpen) {
      actions.add(
        _ActionButton(
          icon: Icons.lock_outline_rounded,
          label: 'Close registration',
          onPressed: isUpdating ? null : onCloseRegistration,
        ),
      );
    }

    if ((event.isPublished ||
            event.status.toUpperCase() == 'REGISTRATION_CLOSED') &&
        !event.registration.isOpen) {
      actions.add(
        _ActionButton(
          icon: Icons.play_arrow_rounded,
          label: 'Start event',
          onPressed: isUpdating ? null : onStart,
        ),
      );
    }

    if (event.isInProgress) {
      actions.add(
        _ActionButton(
          icon: Icons.check_circle_outline,
          label: 'Complete event',
          onPressed: isUpdating ? null : onComplete,
        ),
      );
    }

    if (!event.isCompleted && !event.isCancelled) {
      actions.add(
        _ActionButton(
          icon: Icons.cancel_outlined,
          label: 'Cancel event',
          destructive: true,
          onPressed: isUpdating ? null : onCancel,
        ),
      );
    }

    if (actions.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: BrioText(
          event.isCompleted
              ? 'This event has been completed.'
              : 'This event has been cancelled.',
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
        ),
      );
    }

    return Column(
      children: actions.map((action) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: action,
        );
      }).toList(),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: destructive
          ? OutlinedButton.icon(
              onPressed: onPressed,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red,
                side: const BorderSide(color: Colors.red),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              icon: Icon(icon),
              label: BrioOneLine(
                label,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          : FilledButton.icon(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              icon: Icon(icon),
              label: BrioOneLine(
                label,
                style: const TextStyle(fontWeight: FontWeight.w700),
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
        fontSize: 13.5,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

String _displayValue(String value) {
  final cleaned = value.trim();

  return cleaned.isEmpty ? 'Not set' : cleaned;
}

String _timeValue(BrioEvent event) {
  final start = event.schedule.startTime.trim();

  final end = event.schedule.endTime.trim();

  if (start.isEmpty) {
    return translateUi('Not set');
  }

  if (end.isEmpty) {
    return '$start ${event.schedule.timezone}';
  }

  return '$start – $end ${event.schedule.timezone}';
}
