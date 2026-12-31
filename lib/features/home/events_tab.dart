import 'package:flutter/material.dart';

import '../../core/localization/app_locale.dart';
import '../../core/services/viewer.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_snackbar.dart';
import '../events/models/brio_event.dart';
import '../events/screens/boxer/boxer_event_detail_screen.dart';
import '../events/screens/organizer/organizer_event_detail_screen.dart';
import '../events/services/event_service.dart';
import '../calendar/calendar_screen.dart';
import '../staff/event_staff_screen.dart';
import '../shop/services/shop_service.dart';
import '../shop/widgets/shop_ui.dart';
import 'brio_home_tabs.dart';

enum _EventFilter { all, live, upcoming, past }

/// RF-007 / RF-009: published events only — live first, then upcoming
/// (soonest first), then completed (latest first). Drafts and cancelled
/// events never show.
class EventsTab extends StatefulWidget {
  const EventsTab({super.key, required this.tabs});
  final Widget tabs;

  @override
  State<EventsTab> createState() => _EventsTabState();
}

class _EventsTabState extends State<EventsTab> {
  static List<BrioEvent>? _cache; // instant on return
  final _service = EventService();
  _EventFilter _filter = _EventFilter.all;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await _service.exploreEvents(feed: true);
      _cache = list.where((e) => !e.isDraft && !e.isCancelled).toList();
      if (mounted) setState(() => _failed = false);
    } catch (_) {
      if (mounted) setState(() => _failed = _cache == null);
    }
  }

  static String _today() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  _EventFilter _kind(BrioEvent e) {
    if (e.isInProgress) return _EventFilter.live;
    if (e.isCompleted) return _EventFilter.past;
    return _EventFilter.upcoming;
  }

  List<BrioEvent> _visible() {
    final all = _cache ?? const <BrioEvent>[];
    String key(BrioEvent e) => '${e.schedule.eventDate} ${e.schedule.startTime}';
    final live = all.where((e) => _kind(e) == _EventFilter.live).toList()..sort((a, b) => key(a).compareTo(key(b)));
    final upcoming = all.where((e) => _kind(e) == _EventFilter.upcoming).toList()..sort((a, b) => key(a).compareTo(key(b)));
    final past = all.where((e) => _kind(e) == _EventFilter.past).toList()..sort((a, b) => key(b).compareTo(key(a)));
    return switch (_filter) {
      _EventFilter.all => [...live, ...upcoming, ...past],
      _EventFilter.live => live,
      _EventFilter.upcoming => upcoming,
      _EventFilter.past => past,
    };
  }

  Future<void> _openCalendar() async {
    if (Viewer.role == 'BOXER') {
      try {
        if (!await ShopService.instance.calendarAccess()) {
          if (mounted) {
            AppSnackbar.error(context,
                message: tr('Ask your gym or trainer to turn on My Calendar for you.', 'Pide a tu gimnasio o entrenador que active tu calendario.'));
          }
          return;
        }
      } catch (e) {
        if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
        return;
      }
    }
    if (!mounted) return;
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => const CalendarScreen()));
  }

  Future<void> _open(BrioEvent event) async {
    try {
      final fresh = await _service.getEvent(event.eventId);
      if (!mounted) return;
      await Navigator.of(context).push<void>(MaterialPageRoute<void>(
        builder: (_) => Viewer.isMe(fresh.organizerUserId)
            ? OrganizerEventDetailScreen(initialEvent: fresh)
            : BoxerEventDetailScreen(event: fresh),
      ));
      _load();
    } catch (e) {
      if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _visible();
    final loading = _cache == null && !_failed;
    return ColoredBox(
      color: ShopColors.page,
      child: RefreshIndicator(
        color: ShopColors.navy,
        onRefresh: _load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            BrioHomeHeader(
              tabs: widget.tabs,
              actions: [
                // RF-077: My Calendar (boxers only when their gym turns it on).
                // RF-121: staff code and the events I help with.
                BrioHeaderButton(
                  icon: Icons.badge_outlined,
                  tooltip: tr('Event staff', 'Personal de eventos'),
                  onTap: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => const StaffHomeScreen())),
                ),
                BrioHeaderButton(
                  icon: Icons.calendar_month_outlined,
                  tooltip: tr('My calendar', 'Mi calendario'),
                  onTap: _openCalendar,
                ),
              ],
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 58,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  children: [
                    for (final f in _EventFilter.values) ...[
                      _Chip(
                        label: switch (f) {
                          _EventFilter.all => tr('All', 'Todos'),
                          _EventFilter.live => tr('Live', 'En vivo'),
                          _EventFilter.upcoming => tr('Upcoming', 'Próximos'),
                          _EventFilter.past => tr('Past', 'Pasados'),
                        },
                        live: f == _EventFilter.live,
                        selected: _filter == f,
                        onTap: () => setState(() => _filter = f),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
            ),
            if (loading)
              SliverList.list(children: [for (var i = 0; i < 4; i++) const _EventSkeleton()])
            else if (_failed)
              SliverToBoxAdapter(
                child: ShopEmpty(
                  icon: Icons.wifi_off_rounded,
                  title: tr("Events didn't load", 'No se cargaron los eventos'),
                  body: tr('Check your connection and try again.', 'Revisa tu conexión e inténtalo de nuevo.'),
                  action: tr('Try again', 'Reintentar'),
                  onAction: _load,
                ),
              )
            else if (list.isEmpty)
              SliverToBoxAdapter(
                child: ShopEmpty(
                  icon: Icons.event_outlined,
                  title: switch (_filter) {
                    _EventFilter.live => tr('Nothing live right now', 'Nada en vivo ahora'),
                    _EventFilter.past => tr('No past events yet', 'Aún no hay eventos pasados'),
                    _ => tr('No events yet', 'Aún no hay eventos'),
                  },
                  body: tr('Published events appear here as soon as organizers share them.',
                      'Los eventos publicados aparecen aquí en cuanto los organizadores los comparten.'),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                sliver: SliverList.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => _EventCard(event: list[i], today: _today(), onTap: () => _open(list[i])),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.selected, required this.onTap, this.live = false});
  final String label;
  final bool selected;
  final bool live;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? ShopColors.navy : Colors.white,
    shape: StadiumBorder(side: BorderSide(color: selected ? ShopColors.navy : ShopColors.line)),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (live) ...[
            Container(width: 7, height: 7, decoration: const BoxDecoration(color: Color(0xFFE5484D), shape: BoxShape.circle)),
            const SizedBox(width: 6),
          ],
          Text(label, style: shopText(12.5, weight: FontWeight.w600, color: selected ? Colors.white : ShopColors.ink)),
        ]),
      ),
    ),
  );
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.event, required this.today, required this.onTap});
  final BrioEvent event;
  final String today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final date = DateTime.tryParse(event.schedule.eventDate);
    const en = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];
    const es = ['ENE', 'FEB', 'MAR', 'ABR', 'MAY', 'JUN', 'JUL', 'AGO', 'SEP', 'OCT', 'NOV', 'DIC'];
    final live = event.isInProgress;
    final past = event.isCompleted;
    final todayNotStarted = !live && !past && event.schedule.eventDate == today;
    final (String label, Color fg, Color bg) = live
        ? (tr('Live', 'En vivo'), Colors.white, const Color(0xFFE5484D))
        : past
            ? (tr('Completed', 'Finalizado'), ShopColors.muted, ShopColors.soft)
            : todayNotStarted
                ? (tr('Today · Not started', 'Hoy · Sin iniciar'), ShopColors.goldDeep, ShopColors.goldSoft)
                : (tr('Upcoming', 'Próximo'), ShopColors.blue, ShopColors.blueSoft);
    final place = [event.displayLocation, event.location.city].where((s) => s.trim().isNotEmpty).toSet().join(' · ');
    return ShopCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(children: [
        Container(
          width: 62, height: 70,
          decoration: BoxDecoration(
            color: past ? ShopColors.soft : ShopColors.navy,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(date == null ? '--' : '${date.day}',
                style: shopText(24, weight: FontWeight.w800, color: past ? ShopColors.muted : Colors.white, height: 1)),
            const SizedBox(height: 4),
            Text(date == null ? '' : tr(en[date.month - 1], es[date.month - 1]),
                style: shopText(10.5, weight: FontWeight.w700, color: past ? ShopColors.faint : ShopColors.gold, spacing: 1.2)),
          ]),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(event.eventName, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: shopText(14.5, weight: FontWeight.w700)),
            const SizedBox(height: 3),
            Text(
              [event.organizer.displayName, if (event.schedule.startTime.isNotEmpty) event.schedule.startTime].where((s) => s.isNotEmpty).join(' · '),
              maxLines: 1, overflow: TextOverflow.ellipsis, style: shopText(12, color: ShopColors.muted),
            ),
            if (place.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(place, maxLines: 1, overflow: TextOverflow.ellipsis, style: shopText(11.5, color: ShopColors.faint)),
            ],
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: ShapeDecoration(color: bg, shape: const StadiumBorder()),
              child: Text(label, style: shopText(10.5, weight: FontWeight.w700, color: fg)),
            ),
          ]),
        ),
        const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
      ]),
    );
  }
}

class _EventSkeleton extends StatelessWidget {
  const _EventSkeleton();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.fromLTRB(16, 0, 16, 10),
    child: ShopCard(
      padding: EdgeInsets.all(12),
      child: Row(children: [
        ShopSkeleton(width: 62, height: 70, radius: 14),
        SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ShopSkeleton(width: 180),
          SizedBox(height: 8),
          ShopSkeleton(width: 120, height: 11),
          SizedBox(height: 12),
          ShopSkeleton(width: 70, height: 18, radius: 10),
        ])),
      ]),
    ),
  );
}
