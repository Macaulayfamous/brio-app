import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/localization/app_locale.dart';
import '../../core/network/api_client.dart';
import '../../core/services/session_service.dart';
import '../../core/services/viewer.dart';
import '../../core/theme/app_colors.dart';
import '../../core/ui/brio_ui.dart';
import '../events/screens/boxer/boxer_event_detail_screen.dart';
import '../events/screens/organizer/organizer_event_detail_screen.dart';
import '../events/services/event_service.dart';
import '../social/screens/social_feed_screen.dart' show openBrioProfile;

/// GT-UAT-009: search from Home, for every role.
///
/// People (boxers, trainers/gyms, promoters) and published events, by name.
/// The server never returns blocked accounts, inactive profiles, drafts or
/// cancelled events. Explore keeps its own matchmaking search.
class GlobalSearchScreen extends StatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

enum _Filter { all, boxers, trainers, promoters, events }

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  final _api = ApiClient();
  final _controller = TextEditingController();
  Timer? _debounce;
  _Filter _filter = _Filter.all;
  String _query = '';
  List<Map<String, dynamic>> _people = const [];
  List<Map<String, dynamic>> _events = const [];
  bool _searching = false;
  bool _failed = false;
  int _request = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _api.close();
    super.dispose();
  }

  String get _type => switch (_filter) {
    _Filter.all => 'ALL',
    _Filter.boxers => 'BOXER',
    _Filter.trainers => 'TRAINER',
    _Filter.promoters => 'PROMOTER',
    _Filter.events => 'EVENT',
  };

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(value));
  }

  Future<void> _search(String raw) async {
    final q = raw.trim();
    final id = ++_request;
    setState(() {
      _query = q;
      _failed = false;
      if (q.length < 2) {
        _people = const [];
        _events = const [];
        _searching = false;
      } else {
        _searching = true;
      }
    });
    if (q.length < 2) return;
    try {
      final token = (await SessionService.getIdToken())?.trim() ?? '';
      final uri = Uri.parse('${ApiEndpoints.baseUrl}/search').replace(
        queryParameters: {'q': q, 'type': _type},
      );
      final r = await _api.get(uri.toString(), accessToken: token);
      if (!mounted || id != _request) return;
      List<Map<String, dynamic>> list(Object? v) => v is List
          ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _people = list(r['people']);
        _events = list(r['events']);
        _searching = false;
      });
    } catch (_) {
      if (!mounted || id != _request) return;
      setState(() {
        _searching = false;
        _failed = true;
      });
    }
  }

  Future<void> _openEvent(String eventId) async {
    final service = EventService();
    try {
      final event = await service.getEvent(eventId);
      if (!mounted) return;
      final isOwner = event.organizerUserId == Viewer.userId;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => isOwner
              ? OrganizerEventDetailScreen(initialEvent: event)
              : BoxerEventDetailScreen(event: event),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: BrioText(
              tr(
                'This event is no longer available.',
                'Este evento ya no está disponible.',
              ),
            ),
          ),
        );
      }
    } finally {
      service.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final showPeople = _filter != _Filter.events;
    final showEvents = _filter == _Filter.all || _filter == _Filter.events;
    final nothing = _people.isEmpty && _events.isEmpty;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        surfaceTintColor: AppColors.white,
        titleSpacing: 0,
        title: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: _onChanged,
          onSubmitted: _search,
          decoration: InputDecoration(
            hintText: tr(
              'Search people and events',
              'Buscar personas y eventos',
            ),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: tr('Clear', 'Borrar'),
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _controller.clear();
                      _search('');
                    },
                  ),
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(50),
          child: SizedBox(
            height: 50,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
              children: [
                for (final f in _Filter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: BrioOneLine(switch (f) {
                        _Filter.all => tr('All', 'Todo'),
                        _Filter.boxers => tr('Boxers', 'Boxeadores'),
                        _Filter.trainers => tr('Trainers & gyms', 'Entrenadores y gimnasios'),
                        _Filter.promoters => tr('Promoters', 'Promotores'),
                        _Filter.events => tr('Events', 'Eventos'),
                      }),
                      selected: _filter == f,
                      showCheckmark: false,
                      onSelected: (_) {
                        setState(() => _filter = f);
                        _search(_controller.text);
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      body: _query.length < 2
          ? BrioEmptyState(
              icon: Icons.search_rounded,
              title: tr('Search BRIO', 'Busca en BRIO'),
              message: tr(
                'Type at least 2 letters of a name: boxers, trainers, gyms, promoters or events.',
                'Escribe al menos 2 letras de un nombre: boxeadores, entrenadores, gimnasios, promotores o eventos.',
              ),
            )
          : _failed && nothing
          ? BrioEmptyState(
              icon: Icons.cloud_off_rounded,
              title: tr('Search is not available', 'La búsqueda no está disponible'),
              actionLabel: tr('Try again', 'Reintentar'),
              onAction: () => _search(_controller.text),
            )
          : _searching && nothing
          ? const LinearProgressIndicator(minHeight: 2)
          : nothing
          ? BrioEmptyState(
              icon: Icons.person_search_outlined,
              title: tr('No results', 'Sin resultados'),
              message: tr(
                'Try another name or spelling.',
                'Prueba con otro nombre o escritura.',
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
              children: [
                if (_searching) const LinearProgressIndicator(minHeight: 2),
                if (showPeople && _people.isNotEmpty) ...[
                  BrioSectionTitle(tr('People', 'Personas')),
                  for (final p in _people)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _PersonTile(
                        person: p,
                        onTap: () => openBrioProfile(context, '${p['userId']}'),
                      ),
                    ),
                ],
                if (showEvents && _events.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  BrioSectionTitle(tr('Events', 'Eventos')),
                  for (final e in _events)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _EventTile(
                        event: e,
                        onTap: () => _openEvent('${e['eventId']}'),
                      ),
                    ),
                ],
              ],
            ),
    );
  }
}

class _PersonTile extends StatelessWidget {
  const _PersonTile({required this.person, required this.onTap});

  final Map<String, dynamic> person;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = '${person['displayName'] ?? ''}';
    final subtitle = [
      roleLabel('${person['role'] ?? ''}'),
      '${person['subtitle'] ?? ''}'.trim(),
      '${person['location'] ?? ''}'.trim(),
    ].where((v) => v.isNotEmpty && v != 'null').join(' · ');
    final avatar = '${person['avatarUrl'] ?? ''}'.trim();
    return BrioCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          BrioAvatar(
            name: name,
            url: avatar.isEmpty || avatar == 'null' ? null : avatar,
            radius: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BrioText(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                if (subtitle.isNotEmpty)
                  BrioText(
                    subtitle,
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
          const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
        ],
      ),
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile({required this.event, required this.onTap});

  final Map<String, dynamic> event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    String v(String k) {
      final s = '${event[k] ?? ''}'.trim();
      return s == 'null' ? '' : s;
    }

    final details = [v('date'), v('venueName'), v('city')]
        .where((s) => s.isNotEmpty)
        .join(' · ');
    return BrioCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.event_rounded, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BrioText(
                  v('eventName'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                if (details.isNotEmpty)
                  BrioText(
                    details,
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
          if (v('status') == 'IN_PROGRESS')
            BrioPill(
              tr('Live', 'En vivo'),
              color: AppColors.error,
              background: AppColors.errorSoft,
            ),
        ],
      ),
    );
  }
}
