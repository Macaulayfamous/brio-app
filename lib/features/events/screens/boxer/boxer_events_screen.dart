import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';

import '../../../../core/theme/app_colors.dart';
import '../../models/brio_event.dart';
import '../../services/event_service.dart';
import 'boxer_event_detail_screen.dart';

class BoxerEventsScreen extends StatefulWidget {
  const BoxerEventsScreen({super.key});

  @override
  State<BoxerEventsScreen> createState() => _BoxerEventsScreenState();
}

class _BoxerEventsScreenState extends State<BoxerEventsScreen> {
  late final EventService _eventService;
  final TextEditingController _searchController = TextEditingController();

  List<BrioEvent> _events = const <BrioEvent>[];
  bool _isLoading = true;
  String? _errorMessage;

  String _city = '';
  String _state = '';
  String _country = '';
  String _eventType = '';
  String _boxingLevel = '';

  @override
  void initState() {
    super.initState();
    _eventService = EventService();
    _searchController.addListener(_refreshView);
    _loadEvents();
  }

  @override
  void dispose() {
    _searchController
      ..removeListener(_refreshView)
      ..dispose();
    _eventService.dispose();
    super.dispose();
  }

  void _refreshView() {
    if (mounted) {
      setState(() {});
    }
  }

  List<BrioEvent> get _visibleEvents {
    final query = _searchController.text.trim().toLowerCase();

    if (query.isEmpty) {
      return _events;
    }

    return _events.where((event) {
      final haystack = <String>[
        event.eventName,
        event.eventTypeLabel,
        event.organizer.displayName,
        event.location.locationName,
        event.location.city,
        event.location.state,
        event.location.country,
        event.description,
      ].join(' ').toLowerCase();

      return haystack.contains(query);
    }).toList();
  }

  int get _activeFilterCount {
    return <String>[
      _city,
      _state,
      _country,
      _eventType,
      _boxingLevel,
    ].where((value) => value.isNotEmpty).length;
  }

  Future<void> _loadEvents({bool showLoading = true}) async {
    if (showLoading) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final events = await _eventService.exploreEvents(
        city: _city,
        state: _state,
        country: _country,
        eventType: _eventType,
        boxingLevel: _boxingLevel,
        status: 'PUBLISHED',
      );

      events.sort((first, second) {
        return first.schedule.eventDate.compareTo(second.schedule.eventDate);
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
        _errorMessage = _cleanError(error);
      });
    }
  }

  String _cleanError(Object error) {
    final value = error.toString().replaceFirst('ApiException: ', '').trim();

    return value.isEmpty ? 'Could not load events.' : value;
  }

  Future<void> _openFilters() async {
    final result = await showModalBottomSheet<_EventFilters>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (sheetContext) {
        return _EventFilterSheet(
          initialFilters: _EventFilters(
            city: _city,
            state: _state,
            country: _country,
            eventType: _eventType,
            boxingLevel: _boxingLevel,
          ),
        );
      },
    );

    if (result == null || !mounted) {
      return;
    }

    setState(() {
      _city = result.city;
      _state = result.state;
      _country = result.country;
      _eventType = result.eventType;
      _boxingLevel = result.boxingLevel;
    });

    await _loadEvents();
  }

  Future<void> _openEvent(BrioEvent event) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) {
          return BoxerEventDetailScreen(event: event);
        },
      ),
    );

    if (mounted) {
      await _loadEvents(showLoading: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: AppColors.background,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: const BrioText(
          'Events',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _isLoading
                ? null
                : () => _loadEvents(showLoading: false),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 13),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: translateUi('Search events or locations'),
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _searchController.text.isEmpty
                            ? null
                            : IconButton(
                                onPressed: _searchController.clear,
                                icon: const Icon(Icons.close_rounded),
                              ),
                        filled: true,
                        fillColor: AppColors.surface,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 13,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Badge(
                    isLabelVisible: _activeFilterCount > 0,
                    label: BrioText(_activeFilterCount.toString()),
                    child: IconButton.filledTonal(
                      onPressed: _openFilters,
                      icon: const Icon(Icons.tune_rounded),
                      tooltip: translateUi('Filter events'),
                    ),
                  ),
                ],
              ),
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
        title: 'Could not load events',
        message: _errorMessage!,
        buttonLabel: 'Try again',
        onPressed: _loadEvents,
      );
    }

    if (_visibleEvents.isEmpty) {
      return _StateView(
        icon: Icons.event_busy_outlined,
        title:
            _searchController.text.trim().isNotEmpty || _activeFilterCount > 0
            ? 'No matching events'
            : 'No events available',
        message: _activeFilterCount > 0
            ? 'Change your filters to discover more boxing events.'
            : 'Published boxing events will appear here.',
        buttonLabel: _activeFilterCount > 0 ? 'Change filters' : null,
        onPressed: _activeFilterCount > 0 ? _openFilters : null,
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => _loadEvents(showLoading: false),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 5, 18, 32),
        itemCount: _visibleEvents.length,
        separatorBuilder: (_, __) => const SizedBox(height: 13),
        itemBuilder: (context, index) {
          final event = _visibleEvents[index];

          return _EventCard(event: event, onTap: () => _openEvent(event));
        },
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.event, required this.onTap});

  final BrioEvent event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.sports_mma_outlined,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        BrioText(
                          event.eventName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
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
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  _Tag(label: event.eventTypeLabel),
                  _Tag(label: event.divisions.boxingLevelLabel),
                  _Tag(label: event.divisions.genderLabel),
                ],
              ),
              const SizedBox(height: 13),
              _InfoRow(
                icon: Icons.calendar_today_outlined,
                value:
                    '${_value(event.schedule.eventDate)} • '
                    '${_value(event.schedule.startTime)}',
              ),
              const SizedBox(height: 7),
              _InfoRow(
                icon: Icons.location_on_outlined,
                value: _value(event.displayLocation),
              ),
              const SizedBox(height: 7),
              _InfoRow(
                icon: Icons.payments_outlined,
                value: event.registration.formattedFee,
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: BrioText(
                      event.registration.isOpen
                          ? 'Registration open'
                          : 'Registration closed',
                      style: TextStyle(
                        color: event.registration.isOpen
                            ? Colors.green
                            : Colors.red,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Flexible(
                    child: BrioText(
                      '${event.statistics.registrationCount} registered',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 9.5,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.value});

  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: AppColors.primary, size: 16),
        const SizedBox(width: 7),
        Expanded(
          child: BrioText(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 10,
            ),
          ),
        ),
      ],
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: BrioText(
        label,
        style: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 8.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _EventFilterSheet extends StatefulWidget {
  const _EventFilterSheet({required this.initialFilters});

  final _EventFilters initialFilters;

  @override
  State<_EventFilterSheet> createState() => _EventFilterSheetState();
}

class _EventFilterSheetState extends State<_EventFilterSheet> {
  late final TextEditingController _cityController;
  late final TextEditingController _stateController;
  late final TextEditingController _countryController;
  late String _eventType;
  late String _boxingLevel;

  @override
  void initState() {
    super.initState();
    _cityController = TextEditingController(text: widget.initialFilters.city);
    _stateController = TextEditingController(text: widget.initialFilters.state);
    _countryController = TextEditingController(
      text: widget.initialFilters.country,
    );
    _eventType = widget.initialFilters.eventType;
    _boxingLevel = widget.initialFilters.boxingLevel;
  }

  @override
  void dispose() {
    _cityController.dispose();
    _stateController.dispose();
    _countryController.dispose();
    super.dispose();
  }

  void _apply() {
    Navigator.of(context).pop(
      _EventFilters(
        city: _cityController.text.trim(),
        state: _stateController.text.trim(),
        country: _countryController.text.trim(),
        eventType: _eventType,
        boxingLevel: _boxingLevel,
      ),
    );
  }

  void _clear() {
    Navigator.of(context).pop(const _EventFilters());
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          18,
          20,
          18 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: BrioText(
                      'Filter events',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  TextButton(onPressed: _clear, child: const BrioText('Clear')),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _FilterField(
                      controller: _cityController,
                      label: 'City',
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: _FilterField(
                      controller: _stateController,
                      label: 'State',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _FilterField(controller: _countryController, label: 'Country'),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: _eventType,
                decoration: InputDecoration(
                  labelText: translateUi('Event type'),
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: '', child: BrioText('All types')),
                  DropdownMenuItem(
                    value: 'SPARRING',
                    child: BrioText('Sparring'),
                  ),
                  DropdownMenuItem(
                    value: 'TOURNAMENT',
                    child: BrioText('Tournament'),
                  ),
                  DropdownMenuItem(
                    value: 'EXHIBITION',
                    child: BrioText('Exhibition'),
                  ),
                ],
                onChanged: (value) {
                  setState(() {
                    _eventType = value ?? '';
                  });
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: _boxingLevel,
                decoration: InputDecoration(
                  labelText: translateUi('Boxing level'),
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: '', child: BrioText('All levels')),
                  DropdownMenuItem(
                    value: 'BEGINNER',
                    child: BrioText('Beginner'),
                  ),
                  DropdownMenuItem(
                    value: 'AMATEUR',
                    child: BrioText('Amateur'),
                  ),
                  DropdownMenuItem(
                    value: 'PROFESSIONAL',
                    child: BrioText('Professional'),
                  ),
                ],
                onChanged: (value) {
                  setState(() {
                    _boxingLevel = value ?? '';
                  });
                },
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 49,
                child: FilledButton(
                  onPressed: _apply,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                  ),
                  child: const BrioText('Apply filters'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterField extends StatelessWidget {
  const _FilterField({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      decoration: InputDecoration(
        labelText: translateUi(label),
        border: const OutlineInputBorder(),
      ),
    );
  }
}

class _EventFilters {
  const _EventFilters({
    this.city = '',
    this.state = '',
    this.country = '',
    this.eventType = '',
    this.boxingLevel = '',
  });

  final String city;
  final String state;
  final String country;
  final String eventType;
  final String boxingLevel;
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

String _value(String value) {
  return value.trim().isEmpty ? 'Not provided' : value.trim();
}
