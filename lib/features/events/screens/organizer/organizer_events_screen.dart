import '../../../../core/ui/brio_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../services/event_draft_store.dart';

import '../../../../core/localization/app_locale.dart';
import '../../../../core/services/session_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/language_selector.dart';
import '../../../auth/screens/welcome_screen.dart';
import '../../models/brio_event.dart';
import '../../services/event_service.dart';
import '../create_event/create_event_screen.dart';
import 'organizer_event_detail_screen.dart';

class OrganizerEventsScreen extends StatefulWidget {
  const OrganizerEventsScreen({this.onEventSelected, super.key});

  final ValueChanged<BrioEvent>? onEventSelected;

  @override
  State<OrganizerEventsScreen> createState() {
    return _OrganizerEventsScreenState();
  }
}

class _OrganizerEventsScreenState extends State<OrganizerEventsScreen> {
  late final EventService _eventService;

  List<BrioEvent> _events = const <BrioEvent>[];

  bool _isLoading = true;
  String? _errorMessage;
  String _selectedFilter = 'ALL';

  static const List<_EventFilter> _filters = [
    _EventFilter(value: 'ALL', label: 'All'),
    _EventFilter(value: 'DRAFT', label: 'Drafts'),
    _EventFilter(value: 'PUBLISHED', label: 'Published'),
    _EventFilter(value: 'IN_PROGRESS', label: 'Live'),
    _EventFilter(value: 'COMPLETED', label: 'Completed'),
    _EventFilter(value: 'CANCELLED', label: 'Cancelled'),
  ];

  @override
  void initState() {
    super.initState();

    _eventService = EventService();

    _loadEvents().then((_) => _migrateLocalDraft());
  }

  static const int _draftLimit = 3;

  List<BrioEvent> get _drafts {
    final drafts = _events.where((event) => event.isDraft).toList();
    drafts.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return drafts;
  }

  /// Drafts used to live only on the phone (one per account). Move such a
  /// draft to the server once so it shows in Drafts like the others.
  Future<void> _migrateLocalDraft() async {
    final local = await EventDraftStore.load();
    if (local == null || !mounted) return;
    if (_drafts.length >= _draftLimit) return; // kept until a slot frees up
    try {
      await _eventService.saveDraft(
        clientEventId: newEventClientId(),
        event: local.data.toApiJson(),
        step: local.step.clamp(0, 5),
      );
      await EventDraftStore.clear();
      if (mounted) await _loadEvents(showLoading: false);
    } catch (_) {
      // Left on the phone; tried again next time.
    }
  }

  @override
  void dispose() {
    _eventService.dispose();

    super.dispose();
  }

  List<BrioEvent> get _filteredEvents {
    if (_selectedFilter == 'ALL') {
      return _events;
    }

    return _events.where((event) {
      return event.status.toUpperCase() == _selectedFilter;
    }).toList();
  }

  Future<void> _loadEvents({bool showLoading = true}) async {
    if (showLoading) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final events = await _eventService.getMyEvents();

      events.sort((first, second) {
        final firstDate = _eventTimestamp(first);
        final secondDate = _eventTimestamp(second);

        return secondDate.compareTo(firstDate);
      });

      if (!mounted) {
        return;
      }

      setState(() {
        _events = events;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
        _errorMessage = _cleanErrorMessage(error);
      });
    }
  }

  DateTime _eventTimestamp(BrioEvent event) {
    final eventDate = DateTime.tryParse(event.schedule.eventDate);

    final updatedAt = DateTime.tryParse(event.updatedAt);

    return eventDate ?? updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
  }

  String _cleanErrorMessage(Object error) {
    final message = error.toString().replaceFirst('ApiException: ', '').trim();

    if (message.isEmpty) {
      return translateUi('Could not load your events.');
    }

    return message;
  }

  Future<void> _openCreateEvent() async {
    final drafts = _drafts;
    if (drafts.isNotEmpty) {
      final latest = drafts.first;
      final choice = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.edit_note_rounded),
                title: BrioText(
                  tr('Continue latest draft', 'Continuar último borrador'),
                ),
                subtitle: BrioText(_draftName(latest)),
                onTap: () => Navigator.pop(context, 'resume'),
              ),
              ListTile(
                leading: const Icon(Icons.add_rounded),
                title: BrioText(
                  tr('Create a new event', 'Crear un evento nuevo'),
                ),
                onTap: () => Navigator.pop(context, 'new'),
              ),
              ListTile(
                leading: const Icon(Icons.folder_open_outlined),
                title: BrioText(
                  tr(
                    'See all drafts (${drafts.length}/$_draftLimit)',
                    'Ver todos los borradores (${drafts.length}/$_draftLimit)',
                  ),
                ),
                onTap: () => Navigator.pop(context, 'drafts'),
              ),
            ],
          ),
        ),
      );
      if (choice == null || !mounted) return;
      if (choice == 'resume') {
        await _continueDraft(latest);
        return;
      }
      if (choice == 'drafts') {
        _setFilter('DRAFT');
        return;
      }
      if (drafts.length >= _draftLimit) {
        await _showDraftLimit();
        return;
      }
    }
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const CreateEventScreen()),
    );

    if (!mounted) {
      return;
    }

    await _loadEvents(showLoading: false);
  }

  String _draftName(BrioEvent event) => event.eventName.trim().isEmpty
      ? tr('Untitled event', 'Evento sin nombre')
      : event.eventName;

  Future<void> _showDraftLimit() {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.inventory_2_outlined, color: AppColors.primary),
        title: BrioText(tr('Draft limit reached', 'Límite de borradores')),
        content: BrioText(draftLimitMessage()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: BrioText(tr('Close', 'Cerrar')),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              _setFilter('DRAFT');
            },
            child: BrioText(tr('See drafts', 'Ver borradores')),
          ),
        ],
      ),
    );
  }

  /// Unfinished drafts reopen the wizard at their step; finished drafts
  /// open the event page, where they are reviewed and published.
  Future<void> _continueDraft(BrioEvent draft) async {
    if (!draft.isUnfinishedDraft) {
      await _openEvent(draft);
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CreateEventScreen(existing: draft),
      ),
    );
    if (mounted) await _loadEvents(showLoading: false);
  }

  Future<void> _deleteDraft(BrioEvent draft) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: BrioText(tr('Delete this draft?', '¿Eliminar este borrador?')),
        content: BrioText(
          tr(
            '“${_draftName(draft)}” and its files will be permanently deleted. This can’t be undone.',
            '“${_draftName(draft)}” y sus archivos se eliminarán permanentemente. Esta acción no se puede deshacer.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: BrioText(tr('Cancel', 'Cancelar')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(context, true),
            child: BrioText(tr('Delete', 'Eliminar')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _eventService.deleteDraft(draft.eventId);
      if (!mounted) return;
      setState(() {
        _events = _events.where((e) => e.eventId != draft.eventId).toList();
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: BrioText(tr('Draft deleted.', 'Borrador eliminado.'))),
        );
      await _loadEvents(showLoading: false);
    } on ApiException catch (error) {
      if (mounted) _snack(error.message);
    } catch (_) {
      if (mounted) {
        _snack(
          tr(
            'Could not delete the draft. Please try again.',
            'No se pudo eliminar el borrador. Inténtalo de nuevo.',
          ),
        );
      }
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: BrioText(message)));
  }

  Future<void> _openEvent(BrioEvent event) async {
    final callback = widget.onEventSelected;

    if (callback != null) {
      callback(event);
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) {
          return OrganizerEventDetailScreen(initialEvent: event);
        },
      ),
    );

    if (!mounted) {
      return;
    }

    await _loadEvents(showLoading: false);
  }

  void _setFilter(String value) {
    setState(() {
      _selectedFilter = value;
    });
  }

  Future<void> _signOut() async {
    await SessionService.clearSession();

    if (!mounted) {
      return;
    }

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const WelcomeScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () {
            return _loadEvents(showLoading: false);
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: _Header(
                  eventCount: _events.length,
                  onCreateEvent: _openCreateEvent,
                  onSignOut: _signOut,
                ),
              ),

              SliverToBoxAdapter(
                child: _FilterBar(
                  filters: _filters,
                  selectedFilter: _selectedFilter,
                  onSelected: _setFilter,
                ),
              ),

              if (_isLoading)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: _LoadingState(),
                )
              else if (_errorMessage != null)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _ErrorState(
                    message: _errorMessage!,
                    onRetry: _loadEvents,
                  ),
                )
              else if (_events.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _EmptyState(onCreateEvent: _openCreateEvent),
                )
              else if (_filteredEvents.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: _EmptyFilterState(),
                )
              else ...[
                if (_selectedFilter == 'DRAFT')
                  SliverToBoxAdapter(
                    child: _DraftNotice(
                      count: _drafts.length,
                      limit: _draftLimit,
                    ),
                  ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 100),
                  sliver: SliverList.separated(
                    itemCount: _filteredEvents.length,
                    separatorBuilder: (_, __) {
                      return const SizedBox(height: 12);
                    },
                    itemBuilder: (context, index) {
                      final event = _filteredEvents[index];

                      return _EventCard(
                        event: event,
                        onTap: () {
                          if (event.isDraft) {
                            _continueDraft(event);
                          } else {
                            _openEvent(event);
                          }
                        },
                        onContinueDraft: event.isDraft
                            ? () => _continueDraft(event)
                            : null,
                        onDeleteDraft: event.isDraft
                            ? () => _deleteDraft(event)
                            : null,
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      floatingActionButton: _events.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: _openCreateEvent,
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.white,
              icon: const Icon(Icons.add_rounded),
              label: BrioText(
                tr('Create event', 'Crear evento'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.eventCount,
    required this.onCreateEvent,
    required this.onSignOut,
  });

  final int eventCount;
  final VoidCallback onCreateEvent;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BrioText(
                  tr('My events', 'Mis eventos'),
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 27,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 6),

                BrioText(
                  eventCount == 0
                      ? tr(
                          'Create and manage your boxing events.',
                          'Crea y administra tus eventos de boxeo.',
                        )
                      : tr(
                          '$eventCount ${eventCount == 1 ? 'event' : 'events'} in your organization.',
                          '$eventCount ${eventCount == 1 ? 'evento' : 'eventos'} en tu organización.',
                        ),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 12),

          const LanguageSelectorTile(compact: true),

          const SizedBox(width: 8),

          IconButton(
            onPressed: onSignOut,
            style: IconButton.styleFrom(
              backgroundColor: AppColors.surface,
              foregroundColor: AppColors.textPrimary,
              minimumSize: const Size(44, 44),
              side: const BorderSide(color: AppColors.border),
            ),
            icon: const Icon(Icons.logout_rounded),
            tooltip: tr('Sign out', 'Cerrar sesión'),
          ),

          const SizedBox(width: 8),

          IconButton(
            onPressed: onCreateEvent,
            style: IconButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.white,
              minimumSize: const Size(44, 44),
            ),
            icon: const Icon(Icons.add_rounded),
            tooltip: tr('Create event', 'Crear evento'),
          ),
        ],
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.filters,
    required this.selectedFilter,
    required this.onSelected,
  });

  final List<_EventFilter> filters;
  final String selectedFilter;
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

          final selected = filter.value == selectedFilter;

          return ChoiceChip(
            selected: selected,
            label: BrioText(filter.label),
            onSelected: (_) {
              onSelected(filter.value);
            },
            showCheckmark: false,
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
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          );
        },
      ),
    );
  }
}

class _DraftNotice extends StatelessWidget {
  const _DraftNotice({required this.count, required this.limit});

  final int count;
  final int limit;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 6, 18, 2),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: AppColors.textSecondary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: BrioText(
              tr(
                '$count of $limit drafts used. Unpublished drafts are automatically deleted after 60 days.',
                '$count de $limit borradores usados. Los borradores no publicados se eliminan automáticamente después de 60 días.',
              ),
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({
    required this.event,
    required this.onTap,
    this.onContinueDraft,
    this.onDeleteDraft,
  });

  final BrioEvent event;
  final VoidCallback onTap;
  final VoidCallback? onContinueDraft;
  final VoidCallback? onDeleteDraft;

  String? get _draftLine {
    if (!event.isDraft) return null;
    final parts = <String>[];
    if (event.isUnfinishedDraft) {
      parts.add(
        tr(
          'Step ${event.draftStep + 1} of 6',
          'Paso ${event.draftStep + 1} de 6',
        ),
      );
    } else {
      parts.add(tr('Ready to publish', 'Listo para publicar'));
    }
    final deletesOn = event.draftDeletesOn;
    if (deletesOn != null) {
      final d = deletesOn.toLocal();
      final date =
          '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
      parts.add(tr('Deleted on $date if not published',
          'Se elimina el $date si no se publica'));
    }
    return parts.join(' · ');
  }

  String get _statusLabel {
    if (event.isPublished && !event.registration.isOpen) {
      return translateUi('Registration closed');
    }

    if (event.isInProgress) {
      return 'Live';
    }

    return event.statusLabel;
  }

  Color get _statusColor {
    if (event.isCancelled) {
      return Colors.red;
    }

    if (event.isCompleted) {
      return Colors.green;
    }

    if (event.isInProgress) {
      return Colors.orange;
    }

    if (event.isPublished) {
      return AppColors.primary;
    }

    return AppColors.textSecondary;
  }

  String get _eventDate {
    final value = event.schedule.eventDate.trim();

    return value.isEmpty ? 'Date not set' : value;
  }

  String get _eventTime {
    final start = event.schedule.startTime.trim();

    final end = event.schedule.endTime.trim();

    if (start.isEmpty) {
      return translateUi('Time not set');
    }

    if (end.isEmpty) {
      return start;
    }

    return '$start – $end';
  }

  String get _location {
    final value = event.displayLocation.trim();

    return value.isEmpty ? 'Location not set' : value;
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor;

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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.sports_mma_rounded,
                      color: AppColors.primary,
                      size: 22,
                    ),
                  ),

                  const SizedBox(width: 11),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        BrioText(
                          event.eventName.trim().isEmpty
                              ? 'Untitled event'
                              : event.eventName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            height: 1.25,
                          ),
                        ),

                        const SizedBox(height: 5),

                        BrioText(
                          event.eventTypeLabel,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(width: 8),

                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: BrioText(
                      _statusLabel,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 15),

              _EventInformationRow(
                icon: Icons.calendar_today_outlined,
                text: _eventDate,
              ),

              const SizedBox(height: 8),

              _EventInformationRow(
                icon: Icons.schedule_outlined,
                text: _eventTime,
              ),

              const SizedBox(height: 8),

              _EventInformationRow(
                icon: Icons.location_on_outlined,
                text: _location,
              ),

              const SizedBox(height: 15),

              const Divider(height: 1, color: AppColors.border),

              const SizedBox(height: 13),

              Row(
                children: [
                  Expanded(
                    child: _Statistic(
                      value: event.statistics.registrationCount,
                      label: 'Registered',
                    ),
                  ),

                  Expanded(
                    child: _Statistic(
                      value: event.statistics.approvedFighterCount,
                      label: 'Approved',
                    ),
                  ),

                  Expanded(
                    child: _Statistic(
                      value: event.statistics.confirmedMatchCount,
                      label: 'Matches',
                    ),
                  ),

                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: AppColors.textSecondary,
                    size: 14,
                  ),
                ],
              ),

              if (_draftLine != null) ...[
                const SizedBox(height: 12),
                BrioText(
                  _draftLine!,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10,
                    height: 1.35,
                  ),
                ),
              ],

              if (onContinueDraft != null || onDeleteDraft != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (onContinueDraft != null)
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: onContinueDraft,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: AppColors.white,
                            minimumSize: const Size.fromHeight(40),
                          ),
                          icon: const Icon(Icons.edit_rounded, size: 16),
                          label: BrioOneLine(
                            tr('Continue editing', 'Continuar editando'),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    if (onContinueDraft != null && onDeleteDraft != null)
                      const SizedBox(width: 10),
                    if (onDeleteDraft != null)
                      OutlinedButton.icon(
                        onPressed: onDeleteDraft,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.error,
                          side: const BorderSide(color: AppColors.border),
                          minimumSize: const Size(0, 40),
                        ),
                        icon: const Icon(Icons.delete_outline_rounded, size: 16),
                        label: BrioOneLine(
                          tr('Delete', 'Eliminar'),
                          style: const TextStyle(
                            fontSize: 12,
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

class _EventInformationRow extends StatelessWidget {
  const _EventInformationRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.textSecondary),

        const SizedBox(width: 8),

        Expanded(
          child: BrioText(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 10.5,
            ),
          ),
        ),
      ],
    );
  }
}

class _Statistic extends StatelessWidget {
  const _Statistic({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BrioText(
          '$value',
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),

        const SizedBox(height: 2),

        BrioText(
          label,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 9),
        ),
      ],
    );
  }
}

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) {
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
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return _StateContainer(
      icon: Icons.cloud_off_outlined,
      title: 'Could not load events',
      message: message,
      buttonLabel: 'Try again',
      onPressed: onRetry,
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onCreateEvent});

  final VoidCallback onCreateEvent;

  @override
  Widget build(BuildContext context) {
    return _StateContainer(
      icon: Icons.event_note_outlined,
      title: 'No events yet',
      message:
          'Create your first boxing event and begin accepting fighter registrations.',
      buttonLabel: 'Create event',
      onPressed: onCreateEvent,
    );
  }
}

class _EmptyFilterState extends StatelessWidget {
  const _EmptyFilterState();

  @override
  Widget build(BuildContext context) {
    return const _StateContainer(
      icon: Icons.filter_alt_off_outlined,
      title: 'No events found',
      message: 'There are no events in this category.',
    );
  }
}

class _StateContainer extends StatelessWidget {
  const _StateContainer({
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
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: Icon(icon, color: AppColors.primary, size: 34),
            ),

            const SizedBox(height: 18),

            BrioText(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 7),

            BrioText(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11.5,
                height: 1.45,
              ),
            ),

            if (buttonLabel != null && onPressed != null) ...[
              const SizedBox(height: 18),

              FilledButton.icon(
                onPressed: onPressed,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 13,
                  ),
                ),
                icon: const Icon(Icons.add_rounded, size: 19),
                label: BrioOneLine(
                  buttonLabel!,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EventFilter {
  const _EventFilter({required this.value, required this.label});

  final String value;
  final String label;
}
