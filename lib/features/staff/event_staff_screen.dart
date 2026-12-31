import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/localization/app_locale.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_snackbar.dart';
import '../events/models/brio_event.dart';
import '../events/screens/organizer/event_virtual_bell_screen.dart';
import '../events/services/event_service.dart';
import '../shop/services/shop_service.dart';
import '../shop/widgets/shop_fields.dart';
import '../shop/widgets/shop_ui.dart';

/// The four independent staff permissions (RF-126).
const _perms = [
  ('ACCESS', Icons.qr_code_2_rounded, 'Scan entries', 'Escanear entradas', 'Check tickets at the door', 'Revisar boletos en la puerta'),
  ('MERCH', Icons.storefront_outlined, 'Arena merchandise', 'Mercancía de la arena', 'Sell and deliver event products', 'Vender y entregar productos del evento'),
  ('TIMER', Icons.timer_outlined, 'Timer and bell', 'Cronómetro y campana', 'Run rounds during fights', 'Controlar rounds durante las peleas'),
  ('REPORTS', Icons.bar_chart_rounded, 'View reports', 'Ver reportes', 'See event sales and entries', 'Ver ventas y entradas del evento'),
];

String _permName(String p) {
  for (final x in _perms) {
    if (x.$1 == p) return tr(x.$3, x.$4);
  }
  return p;
}

/// Organizer › Event staff (RF-125 – RF-126): invite people with only the
/// tools they need, see who joined, cancel invites and remove staff.
class EventStaffScreen extends StatefulWidget {
  const EventStaffScreen({super.key, required this.event});
  final BrioEvent event;

  @override
  State<EventStaffScreen> createState() => _EventStaffScreenState();
}

class _EventStaffScreenState extends State<EventStaffScreen> {
  static final Map<String, Map<String, dynamic>> _cache = {};
  final _name = TextEditingController();
  final _contact = TextEditingController();
  final Set<String> _picked = {};
  Map<String, dynamic>? _data;
  bool _busy = false;

  String get _id => widget.event.eventId;

  @override
  void initState() {
    super.initState();
    _data = _cache[_id];
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _contact.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = await ShopService.instance.eventStaff(_id);
      _cache[_id] = d;
      if (mounted) setState(() => _data = d);
    } catch (e) {
      if (mounted && _data == null) AppSnackbar.error(context, message: shopErrorText(e));
    }
  }

  Future<void> _invite() async {
    if (_name.text.trim().length < 2) {
      AppSnackbar.error(context, message: tr("Add the person's name.", 'Agrega el nombre de la persona.'));
      return;
    }
    if (_picked.isEmpty) {
      AppSnackbar.error(context, message: tr('Choose at least one permission.', 'Elige al menos un permiso.'));
      return;
    }
    setState(() => _busy = true);
    try {
      final r = await ShopService.instance.inviteStaff(_id, {
        'name': _name.text.trim(),
        'contact': _contact.text.trim(),
        'permissions': _picked.toList(),
      });
      if (!mounted) return;
      _name.clear();
      _contact.clear();
      setState(() => _picked.clear());
      await _showCode('${r['code']}', '${r['message']}');
      _load();
    } catch (e) {
      if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showCode(String code, String message) => showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(tr('Invite ready', 'Invitación lista'), style: shopText(17, weight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(tr('Send this code to the person. It works once and expires in 48 hours.',
              'Envía este código a la persona. Funciona una vez y expira en 48 horas.'),
              textAlign: TextAlign.center, style: shopText(12.5, color: ShopColors.muted, height: 1.45)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
            decoration: BoxDecoration(color: ShopColors.navy, borderRadius: BorderRadius.circular(16)),
            child: Text(code, style: shopText(24, weight: FontWeight.w800, color: ShopColors.gold, spacing: 3)),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: ShopButton(
                label: tr('Copy', 'Copiar'),
                outline: true,
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: code));
                  if (c.mounted) AppSnackbar.success(c, message: tr('Code copied', 'Código copiado'));
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ShopButton(
                label: tr('Share', 'Compartir'),
                gold: true,
                onTap: () => SharePlus.instance.share(ShareParams(text: message)),
              ),
            ),
          ]),
        ]),
      ),
    ),
  );

  Future<void> _cancel(Map<String, dynamic> inv) async {
    try {
      await ShopService.instance.cancelStaffInvite(_id, '${inv['inviteId']}');
      _load();
    } catch (e) {
      if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
    }
  }

  Future<void> _remove(Map<String, dynamic> s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Remove ${s['name']} from the team?', '¿Quitar a ${s['name']} del equipo?')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel', 'Cancelar'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Remove', 'Quitar'), style: const TextStyle(color: AppColors.error))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ShopService.instance.removeStaff(_id, '${s['userId']}');
      _load();
    } catch (e) {
      if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.event;
    final staff = ((_data?['staff'] as List?) ?? const []).whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
    final invites = ((_data?['invites'] as List?) ?? const []).whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
    final date = DateTime.tryParse(e.schedule.eventDate);
    final loc = MaterialLocalizations.of(context);
    return Scaffold(
      backgroundColor: ShopColors.page,
      appBar: shopAppBar(tr('Event staff', 'Personal del evento')),
      body: RefreshIndicator(
        color: ShopColors.navy,
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
          children: [
            ShopCard(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                Container(
                  width: 46,
                  height: 52,
                  decoration: BoxDecoration(color: ShopColors.navy, borderRadius: BorderRadius.circular(12)),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(date == null ? '–' : '${date.day}', style: shopText(18, weight: FontWeight.w800, color: Colors.white)),
                    Text(date == null ? '' : loc.formatShortMonthDay(date).split(' ').first.toUpperCase(),
                        style: shopText(9.5, weight: FontWeight.w700, color: ShopColors.gold, spacing: 1)),
                  ]),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(e.eventName, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: shopText(14, weight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(tr("You're the promoter · ${staff.length} staff", 'Eres el promotor · ${staff.length} en el equipo'),
                        maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: shopText(11.5, color: ShopColors.muted)),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            ShopSectionLabel(tr('New invite · what they can do', 'Nueva invitación · qué puede hacer')),
            ShopCard(child: Column(children: [
              ShopField(controller: _name, label: tr('Full name', 'Nombre completo')),
              ShopField(controller: _contact, label: tr('Email or phone (optional)', 'Correo o teléfono (opcional)')),
              for (final p in _perms)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: InkWell(
                    onTap: () => setState(() => _picked.contains(p.$1) ? _picked.remove(p.$1) : _picked.add(p.$1)),
                    child: Row(children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(color: const Color(0xFFEEF2FF), borderRadius: BorderRadius.circular(12)),
                        child: Icon(p.$2, size: 19, color: ShopColors.blue),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(tr(p.$3, p.$4), maxLines: 1, style: shopText(13.5, weight: FontWeight.w700)),
                          Text(tr(p.$5, p.$6), maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis,
                              style: shopText(11.5, color: ShopColors.muted)),
                        ]),
                      ),
                      // RF-126: unchecked by default; checked = solid black square with a white tick.
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: _picked.contains(p.$1) ? Colors.black : Colors.white,
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: _picked.contains(p.$1) ? Colors.black : ShopColors.line, width: 1.6),
                        ),
                        child: _picked.contains(p.$1) ? const Icon(Icons.check_rounded, size: 18, color: Colors.white) : null,
                      ),
                    ]),
                  ),
                ),
            ])),
            const SizedBox(height: 12),
            ShopButton(label: tr('Create invite code', 'Crear código de invitación'), icon: Icons.link_rounded, gold: true, busy: _busy, onTap: _invite),
            const SizedBox(height: 6),
            Center(
              child: Text(tr('Works once · expires in 48 hours · you can cancel it', 'Funciona una vez · expira en 48 horas · puedes cancelarla'),
                  style: shopText(11, color: ShopColors.faint)),
            ),
            if (staff.isNotEmpty || invites.isNotEmpty) ...[
              const SizedBox(height: 18),
              ShopSectionLabel(tr('Team', 'Equipo')),
              ShopCard(
                padding: const EdgeInsets.fromLTRB(14, 2, 6, 2),
                child: Column(children: [
                  for (final s in staff)
                    _row(
                      name: '${s['name']}',
                      sub: ((s['permissions'] as List?) ?? const []).map((p) => _permName('$p')).join(' · '),
                      pill: tr('Active', 'Activo'),
                      pillColor: AppColors.success,
                      onMore: () => _remove(s),
                    ),
                  for (final i in invites)
                    _row(
                      name: '${i['name']}',
                      sub: i['expired'] == true
                          ? tr('Invite expired', 'Invitación expirada')
                          : ((i['permissions'] as List?) ?? const []).map((p) => _permName('$p')).join(' · '),
                      pill: i['expired'] == true ? tr('Expired', 'Expirada') : tr('Pending', 'Pendiente'),
                      pillColor: ShopColors.goldDeep,
                      onMore: () => _cancel(i),
                      moreIcon: Icons.close_rounded,
                    ),
                ]),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _row({
    required String name,
    required String sub,
    required String pill,
    required Color pillColor,
    required VoidCallback onMore,
    IconData moreIcon = Icons.person_remove_outlined,
  }) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final initials = parts.isEmpty ? '?' : (parts.first[0] + (parts.length > 1 ? parts[1][0] : '')).toUpperCase();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        CircleAvatar(radius: 19, backgroundColor: ShopColors.navy, child: Text(initials, style: shopText(12.5, weight: FontWeight.w800, color: Colors.white))),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: shopText(13.5, weight: FontWeight.w700)),
            Text(sub, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: shopText(11.5, color: ShopColors.muted)),
          ]),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(color: pillColor.withValues(alpha: .12), borderRadius: BorderRadius.circular(10)),
          child: Text(pill, style: shopText(10.5, weight: FontWeight.w700, color: pillColor)),
        ),
        IconButton(onPressed: onMore, icon: Icon(moreIcon, size: 19, color: ShopColors.faint)),
      ]),
    );
  }
}

/// Staff side (RF-121, RF-127): enter a staff code, then see the events you
/// help with and only the tools you were given.
class StaffHomeScreen extends StatefulWidget {
  const StaffHomeScreen({super.key});

  @override
  State<StaffHomeScreen> createState() => _StaffHomeScreenState();
}

class _StaffHomeScreenState extends State<StaffHomeScreen> {
  static List<Map<String, dynamic>>? _cache;
  final _code = TextEditingController();
  List<Map<String, dynamic>>? _events = _cache;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await ShopService.instance.myStaffEvents();
      _cache = list;
      if (mounted) setState(() => _events = list);
    } catch (_) {
      if (mounted) setState(() => _events ??= const []);
    }
  }

  Future<void> _claim() async {
    setState(() => _busy = true);
    try {
      final r = await ShopService.instance.claimStaffCode(_code.text.trim());
      _code.clear();
      if (!mounted) return;
      AppSnackbar.success(context, message: tr("You're on the team for ${r['eventName']}.", 'Ya eres parte del equipo de ${r['eventName']}.'));
      _load();
    } catch (e) {
      if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _tool(Map<String, dynamic> ev, String perm) async {
    if (perm == 'TIMER') {
      try {
        final event = await EventService().getEvent('${ev['eventId']}');
        if (!mounted) return;
        await Navigator.of(context).push<void>(MaterialPageRoute<void>(
          builder: (_) => EventVirtualBellScreen(event: event, ringId: 'ring-1', ringName: tr('Ring 1', 'Ring 1')),
        ));
      } catch (e) {
        if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
      }
      return;
    }
    AppSnackbar.success(context,
        message: tr('This tool opens when tickets and the Arena Shop are turned on for this event.',
            'Esta herramienta se abre cuando los boletos y la tienda de la arena estén activos para este evento.'));
  }

  @override
  Widget build(BuildContext context) {
    final events = _events;
    return Scaffold(
      backgroundColor: ShopColors.page,
      appBar: shopAppBar(tr('Event staff', 'Personal de eventos')),
      body: RefreshIndicator(
        color: ShopColors.navy,
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
          children: [
            ShopCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('Have a staff code?', '¿Tienes un código de personal?'), style: shopText(15, weight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(tr('Enter the code the organizer sent you.', 'Ingresa el código que te envió el organizador.'),
                  style: shopText(12, color: ShopColors.muted)),
              const SizedBox(height: 10),
              TextField(
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                style: shopText(17, weight: FontWeight.w800, spacing: 2),
                decoration: InputDecoration(
                  hintText: 'ABCDE-FGHJK',
                  hintStyle: shopText(17, weight: FontWeight.w600, color: ShopColors.faint, spacing: 2),
                  filled: true,
                  fillColor: ShopColors.page,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 10),
              ShopButton(label: tr('Join the team', 'Unirme al equipo'), busy: _busy, onTap: _claim),
            ])),
            const SizedBox(height: 16),
            ShopSectionLabel(tr('Events you help with', 'Eventos donde ayudas')),
            if (events == null)
              const ShopSkeleton(height: 90, radius: 16)
            else if (events.isEmpty)
              Text(tr('None yet.', 'Ninguno por ahora.'), style: shopText(12.5, color: ShopColors.muted))
            else
              for (final ev in events) ...[
                ShopCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${ev['name']}', maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: shopText(14, weight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text([ev['date'], ev['time'], ev['venue']].where((x) => x != null && '$x'.isNotEmpty).join(' · '),
                      maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: shopText(11.5, color: ShopColors.muted)),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final p in _perms.where((p) => ((ev['permissions'] as List?) ?? const []).contains(p.$1)))
                      ActionChip(
                        avatar: Icon(p.$2, size: 17, color: ShopColors.navy),
                        label: Text(tr(p.$3, p.$4), style: shopText(12.5, weight: FontWeight.w700)),
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: ShopColors.line),
                        shape: const StadiumBorder(),
                        onPressed: () => _tool(ev, p.$1),
                      ),
                  ]),
                ])),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }
}
