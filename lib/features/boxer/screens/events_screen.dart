import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

class EventsScreen extends StatefulWidget {
  const EventsScreen({
    super.key,
  });

  @override
  State<EventsScreen> createState() {
    return _EventsScreenState();
  }
}

class _EventsScreenState extends State<EventsScreen> {
  String _selectedFilter = 'All';

  static const List<String> _filters = [
    'All',
    'Tournaments',
    'Sparring',
    'Training',
  ];

  static const List<_EventData> _events = [
    _EventData(
      title: 'Brio Fight Night Lagos',
      type: 'Tournament',
      date: '24 AUG',
      time: '6:00 PM',
      venue: 'National Stadium, Lagos',
      description:
          'An evening of competitive boxing featuring rising amateur and professional fighters.',
      accent: AppColors.accentBlue,
    ),
    _EventData(
      title: 'Edo Boxing Open',
      type: 'Tournament',
      date: '31 AUG',
      time: '10:00 AM',
      venue: 'Samuel Ogbemudia Stadium',
      description:
          'Open boxing competition for clubs and independent fighters across Edo State.',
      accent: AppColors.accentCream,
    ),
    _EventData(
      title: 'Saturday Sparring Club',
      type: 'Sparring',
      date: '07 SEP',
      time: '8:00 AM',
      venue: 'Ring House Gym, Benin City',
      description:
          'Controlled sparring sessions for intermediate and experienced boxers.',
      accent: const Color(0xFFE4F0E8),
    ),
    _EventData(
      title: 'Footwork & Defence Clinic',
      type: 'Training',
      date: '14 SEP',
      time: '9:00 AM',
      venue: 'Brio Performance Centre',
      description:
          'Technical training focused on movement, distance management and defensive reactions.',
      accent: AppColors.accentGrey,
    ),
  ];

  List<_EventData> get _visibleEvents {
    if (_selectedFilter == 'All') {
      return _events;
    }

    return _events
        .where(
          (event) => event.type == _selectedFilter,
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        20,
        22,
        20,
        32,
      ),
      children: [
        Text(
          'Events',
          style: Theme.of(context)
              .textTheme
              .headlineLarge,
        ),
        const SizedBox(height: 8),
        Text(
          'Discover tournaments, sparring sessions and training opportunities.',
          style: Theme.of(context)
              .textTheme
              .bodyLarge
              ?.copyWith(
                color: AppColors.textSecondary,
              ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _filters.length,
            separatorBuilder: (_, __) {
              return const SizedBox(width: 9);
            },
            itemBuilder: (context, index) {
              final filter = _filters[index];
              final isSelected =
                  filter == _selectedFilter;

              return ChoiceChip(
                selected: isSelected,
                label: Text(filter),
                showCheckmark: false,
                backgroundColor:
                    AppColors.background,
                selectedColor:
                    AppColors.primary,
                side: BorderSide(
                  color: isSelected
                      ? AppColors.primary
                      : AppColors.border,
                ),
                labelStyle: TextStyle(
                  color: isSelected
                      ? AppColors.white
                      : AppColors.textSecondary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
                onSelected: (_) {
                  setState(() {
                    _selectedFilter = filter;
                  });
                },
              );
            },
          ),
        ),
        const SizedBox(height: 24),
        ..._visibleEvents.map(
          (event) => Padding(
            padding: const EdgeInsets.only(
              bottom: 14,
            ),
            child: _EventCard(
              event: event,
            ),
          ),
        ),
      ],
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({
    required this.event,
  });

  final _EventData event;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Container(
            height: 145,
            decoration: BoxDecoration(
              color: event.accent,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(13),
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  right: 20,
                  bottom: 15,
                  child: Icon(
                    event.type == 'Training'
                        ? Icons.fitness_center_rounded
                        : event.type == 'Sparring'
                            ? Icons.sports_mma_rounded
                            : Icons.emoji_events_outlined,
                    color: AppColors.primary,
                    size: 76,
                  ),
                ),
                Positioned(
                  top: 17,
                  left: 17,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius:
                          BorderRadius.circular(100),
                    ),
                    child: Text(
                      event.type.toUpperCase(),
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 17,
                  bottom: 18,
                  child: Text(
                    event.date,
                    style: Theme.of(context)
                        .textTheme
                        .headlineLarge
                        ?.copyWith(
                          fontSize: 28,
                        ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              17,
              17,
              17,
              16,
            ),
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  event.title,
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(
                      Icons.schedule_outlined,
                      size: 16,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      event.time,
                      style: const TextStyle(
                        color:
                            AppColors.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 16,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        event.venue,
                        style: const TextStyle(
                          color:
                              AppColors.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 13),
                Text(
                  event.description,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11.8,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 42,
                  child: OutlinedButton(
                    onPressed: () {},
                    child: const Text(
                      'View event details',
                    ),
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

class _EventData {
  const _EventData({
    required this.title,
    required this.type,
    required this.date,
    required this.time,
    required this.venue,
    required this.description,
    required this.accent,
  });

  final String title;
  final String type;
  final String date;
  final String time;
  final String venue;
  final String description;
  final Color accent;
}