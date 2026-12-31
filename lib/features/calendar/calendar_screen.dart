import 'package:flutter/material.dart';

import '../../core/localization/app_locale.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_snackbar.dart';
import '../shop/services/shop_service.dart';
import '../shop/widgets/shop_fields.dart';
import '../shop/widgets/shop_ui.dart';

/// My Calendar (RF-077 – RF-089): month view with Today, a day list, and
/// private personal appointments. BRIMX events and shop pickups are added by
/// the server from the official records and can't be edited here.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

const _personal = Color(0xFF1238C8);
const _event = Color(0xFFE5484D);
const _pickup = Color(0xFFF2A900);

String _iso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class _CalendarScreenState extends State<CalendarScreen> {
  static final Map<String, List<Map<String, dynamic>>> _cache = {};
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _day = DateTime.now();
  List<Map<String, dynamic>>? _items;
  bool _failed = false;

  String get _key => _iso(_month).substring(0, 7);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final key = _key;
    setState(() {
      _items = _cache[key];
      _failed = false;
    });
    try {
      final r = await ShopService.instance.calendarMonth(key);
      final list = ((r['items'] as List?) ?? const []).whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
      _cache[key] = list;
      if (mounted && key == _key) setState(() => _items = list);
    } catch (e) {
      if (mounted && key == _key) setState(() => _failed = _items == null);
      if (mounted && _items == null) AppSnackbar.error(context, message: shopErrorText(e));
    }
  }

  void _shift(int months) {
    _month = DateTime(_month.year, _month.month + months);
    _day = _month;
    _load();
  }

  void _today() {
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _day = now;
    _load();
  }

  List<Map<String, dynamic>> _on(DateTime d) {
    final k = _iso(d);
    return (_items ?? const [])
        .where((i) => '${i['startDate']}'.compareTo(k) <= 0 && '${i['endDate'] ?? i['startDate']}'.compareTo(k) >= 0)
        .toList();
  }

  Color _color(Map<String, dynamic> i) => switch ('${i['kind']}') { 'EVENT' => _event, 'PICKUP' => _pickup, _ => _personal };

  Future<void> _edit({Map<String, dynamic>? item}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _AppointmentSheet(day: _day, existing: item, others: _items ?? const []),
    );
    if (saved == true) {
      _cache.clear();
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = MaterialLocalizations.of(context);
    final first = DateTime(_month.year, _month.month, 1);
    final lead = (first.weekday + 6) % 7; // Monday first
    final days = DateUtils.getDaysInMonth(_month.year, _month.month);
    final today = DateTime.now();
    final list = _on(_day)
      ..sort((a, b) => '${a['startTime'] ?? '00:00'}'.compareTo('${b['startTime'] ?? '00:00'}'));
    return Scaffold(
      backgroundColor: ShopColors.page,
      appBar: shopAppBar(tr('My calendar', 'Mi calendario'), actions: [
        TextButton(onPressed: _today, child: Text(tr('Today', 'Hoy'), style: shopText(13, weight: FontWeight.w700, color: ShopColors.blue))),
        Padding(
          padding: const EdgeInsets.only(right: 10),
          child: IconButton.filled(
            onPressed: () => _edit(),
            style: IconButton.styleFrom(backgroundColor: ShopColors.navy, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            icon: const Icon(Icons.add_rounded, color: Colors.white),
          ),
        ),
      ]),
      body: RefreshIndicator(
        color: ShopColors.navy,
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            ShopCard(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(children: [
                Row(children: [
                  IconButton(onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left_rounded, color: ShopColors.navy)),
                  Expanded(child: Center(child: Text(loc.formatMonthYear(_month), style: shopText(14.5, weight: FontWeight.w800)))),
                  IconButton(onPressed: () => _shift(1), icon: const Icon(Icons.chevron_right_rounded, color: ShopColors.navy)),
                ]),
                Row(children: [
                  for (final w in [1, 2, 3, 4, 5, 6, 0])
                    Expanded(child: Center(child: Text(loc.narrowWeekdays[w], style: shopText(10.5, weight: FontWeight.w600, color: ShopColors.faint)))),
                ]),
                const SizedBox(height: 4),
                GridView.count(
                  crossAxisCount: 7,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  childAspectRatio: 1,
                  children: [
                    for (var i = 0; i < lead; i++) const SizedBox.shrink(),
                    for (var d = 1; d <= days; d++) _dayCell(DateTime(_month.year, _month.month, d), today),
                  ],
                ),
                const SizedBox(height: 4),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  _legend(_event, tr('Events', 'Eventos')),
                  const SizedBox(width: 14),
                  _legend(_personal, tr('Personal', 'Personal')),
                  const SizedBox(width: 14),
                  _legend(_pickup, tr('Pickups', 'Entregas')),
                ]),
              ]),
            ),
            const SizedBox(height: 14),
            ShopSectionLabel(loc.formatFullDate(_day).toUpperCase()),
            if (_items == null && !_failed)
              const ShopSkeleton(height: 64, radius: 16)
            else if (list.isEmpty)
              ShopCard(
                child: Row(children: [
                  Expanded(child: Text(tr('Nothing planned.', 'Nada planeado.'), style: shopText(13, color: ShopColors.muted))),
                  TextButton(
                    onPressed: () => _edit(),
                    child: Text(tr('Add appointment', 'Agregar cita'), style: shopText(13, weight: FontWeight.w700, color: ShopColors.blue)),
                  ),
                ]),
              )
            else
              for (final i in list) ...[
                _ItemCard(item: i, color: _color(i), onTap: i['editable'] == true ? () => _edit(item: i) : null),
                const SizedBox(height: 8),
              ],
          ],
        ),
      ),
    );
  }

  Widget _dayCell(DateTime d, DateTime today) {
    final sel = DateUtils.isSameDay(d, _day);
    final isToday = DateUtils.isSameDay(d, today);
    final kinds = _on(d).map(_color).toSet().take(3).toList();
    return GestureDetector(
      onTap: () => setState(() => _day = d),
      child: Center(
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: sel ? ShopColors.navy : null,
            borderRadius: BorderRadius.circular(12),
            border: isToday && !sel ? Border.all(color: ShopColors.gold, width: 1.4) : null,
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('${d.day}', style: shopText(13, weight: sel ? FontWeight.w700 : FontWeight.w500, color: sel ? Colors.white : ShopColors.ink)),
            const SizedBox(height: 2),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final c in kinds)
                Container(
                  width: 5,
                  height: 5,
                  margin: const EdgeInsets.symmetric(horizontal: 1),
                  decoration: BoxDecoration(color: sel ? Colors.white : c, shape: BoxShape.circle),
                ),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _legend(Color c, String t) => Row(children: [
    Container(width: 7, height: 7, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
    const SizedBox(width: 5),
    Text(t, style: shopText(10.5, color: ShopColors.muted)),
  ]);
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({required this.item, required this.color, this.onTap});
  final Map<String, dynamic> item;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final kind = '${item['kind']}';
    final time = item['allDay'] == true || item['startTime'] == null
        ? (kind == 'EVENT' ? tr('TBC', 'Por confirmar') : tr('All day', 'Todo el día'))
        : '${item['startTime']}';
    final tag = switch (kind) {
      'EVENT' => item['tentative'] == true ? tr('Tentative', 'Tentativo') : tr('Event', 'Evento'),
      'PICKUP' => tr('Shop', 'Tienda'),
      _ => tr('Mine', 'Mío'),
    };
    final sub = [
      if ('${item['location'] ?? ''}'.isNotEmpty) '${item['location']}',
      if (kind == 'PICKUP') tr('Pick up your order', 'Recoge tu pedido'),
      if (kind == 'PERSONAL' && '${item['notes'] ?? ''}'.isNotEmpty) '${item['notes']}',
    ].join(' · ');
    return ShopCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
      child: IntrinsicHeight(
        child: Row(children: [
          Container(width: 4, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 12),
          SizedBox(width: 58, child: Text(time, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: shopText(12.5, weight: FontWeight.w800))),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('${kind == 'PICKUP' ? tr('Pick up: ', 'Recoger: ') : ''}${item['title']}', maxLines: 1, softWrap: false,
                  overflow: TextOverflow.ellipsis, style: shopText(13.5, weight: FontWeight.w700)),
              if (sub.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(sub, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: shopText(11.5, color: ShopColors.muted)),
              ],
            ]),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(color: const Color(0xFFF1F4FA), borderRadius: BorderRadius.circular(10)),
            child: Text(tag, maxLines: 1, style: shopText(10.5, weight: FontWeight.w700, color: ShopColors.muted)),
          ),
        ]),
      ),
    );
  }
}

/// RF-082 – RF-084: create / edit / delete a private appointment.
class _AppointmentSheet extends StatefulWidget {
  const _AppointmentSheet({required this.day, required this.others, this.existing});
  final DateTime day;
  final Map<String, dynamic>? existing;
  final List<Map<String, dynamic>> others;

  @override
  State<_AppointmentSheet> createState() => _AppointmentSheetState();
}

class _AppointmentSheetState extends State<_AppointmentSheet> {
  late final Map<String, dynamic>? _e = widget.existing;
  late final _title = TextEditingController(text: _e?['title'] as String? ?? '');
  late final _location = TextEditingController(text: _e?['location'] as String? ?? '');
  late final _notes = TextEditingController(text: _e?['notes'] as String? ?? '');
  late bool _allDay = _e?['allDay'] == true;
  late DateTime _date = DateTime.tryParse('${_e?['startDate']}') ?? widget.day;
  late DateTime _endDate = DateTime.tryParse('${_e?['endDate']}') ?? _date;
  late TimeOfDay _start = _parse(_e?['startTime']) ?? const TimeOfDay(hour: 9, minute: 0);
  late TimeOfDay _end = _parse(_e?['endTime']) ?? const TimeOfDay(hour: 10, minute: 0);
  bool _busy = false;

  static TimeOfDay? _parse(dynamic v) {
    final m = RegExp(r'^(\d{2}):(\d{2})$').firstMatch('${v ?? ''}');
    return m == null ? null : TimeOfDay(hour: int.parse(m[1]!), minute: int.parse(m[2]!));
  }

  String _hm(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    _notes.dispose();
    super.dispose();
  }

  bool _overlaps() {
    if (_allDay) return false;
    final s = '${_iso(_date)}${_hm(_start)}', e = '${_iso(_endDate)}${_hm(_end)}';
    return widget.others.any((o) {
      if (o['id'] == _e?['id'] || o['allDay'] == true || o['startTime'] == null) return false;
      final os = '${o['startDate']}${o['startTime']}';
      final oe = '${o['endDate'] ?? o['startDate']}${o['endTime'] ?? o['startTime']}';
      return s.compareTo(oe) < 0 && os.compareTo(e) < 0;
    });
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      AppSnackbar.error(context, message: tr('Add a title.', 'Agrega un título.'));
      return;
    }
    if (_endDate.isBefore(DateUtils.dateOnly(_date))) {
      AppSnackbar.error(context, message: tr("The end date can't be before the start.", 'La fecha final no puede ser antes del inicio.'));
      return;
    }
    if (!_allDay && '${_iso(_endDate)}${_hm(_end)}'.compareTo('${_iso(_date)}${_hm(_start)}') <= 0) {
      AppSnackbar.error(context, message: tr('The end must be after the start.', 'El fin debe ser después del inicio.'));
      return;
    }
    // RF-083: warn about overlaps, but let the person continue.
    if (_overlaps()) {
      final go = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(tr('This time overlaps another appointment', 'Este horario se cruza con otra cita')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Change time', 'Cambiar hora'))),
            TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Save anyway', 'Guardar de todos modos'))),
          ],
        ),
      );
      if (go != true) return;
    }
    setState(() => _busy = true);
    try {
      await ShopService.instance.saveAppointment({
        'title': _title.text.trim(),
        'location': _location.text.trim(),
        'notes': _notes.text.trim(),
        'allDay': _allDay,
        'startDate': _iso(_date),
        'endDate': _iso(_endDate),
        if (!_allDay) 'startTime': _hm(_start),
        if (!_allDay) 'endTime': _hm(_end),
        'timeZone': DateTime.now().timeZoneName,
      }, id: _e?['id'] as String?);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Delete this appointment?', '¿Borrar esta cita?')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel', 'Cancelar'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Delete', 'Borrar'), style: const TextStyle(color: AppColors.error))),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await ShopService.instance.deleteAppointment('${_e!['id']}');
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = MaterialLocalizations.of(context);
    Widget pickRow(String label, String value, VoidCallback onTap) => ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(label, style: shopText(13, color: ShopColors.muted)),
      trailing: Text(value, style: shopText(13.5, weight: FontWeight.w700)),
      onTap: onTap,
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 18, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_e == null ? tr('New appointment', 'Nueva cita') : tr('Edit appointment', 'Editar cita'), style: shopText(17, weight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(tr('Only you can see it.', 'Solo tú puedes verla.'), style: shopText(11.5, color: ShopColors.faint)),
            const SizedBox(height: 12),
            ShopField(controller: _title, label: tr('Title', 'Título'), hint: tr('e.g. Morning sparring', 'ej. Sparring matutino'), maxLength: 80),
            ShopField(controller: _location, label: tr('Place (optional)', 'Lugar (opcional)')),
            ShopField(controller: _notes, label: tr('Notes (optional)', 'Notas (opcional)')),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('All day', 'Todo el día'), style: shopText(14, weight: FontWeight.w600)),
              value: _allDay,
              onChanged: (v) => setState(() => _allDay = v),
              activeThumbColor: Colors.white,
              activeTrackColor: ShopColors.navy,
            ),
            pickRow(tr('Date', 'Fecha'), loc.formatMediumDate(_date), () async {
              final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2024), lastDate: DateTime(2035));
              if (d != null) setState(() => _date = d);
              if (_endDate.isBefore(_date)) setState(() => _endDate = _date);
            }),
            pickRow(tr('Ends on', 'Termina el'), loc.formatMediumDate(_endDate), () async {
              final d = await showDatePicker(context: context, initialDate: _endDate, firstDate: _date, lastDate: DateTime(2035));
              if (d != null) setState(() => _endDate = d);
            }),
            if (!_allDay) ...[
              pickRow(tr('Starts', 'Inicia'), loc.formatTimeOfDay(_start), () async {
                final t = await showTimePicker(context: context, initialTime: _start);
                if (t != null) setState(() => _start = t);
              }),
              pickRow(tr('Ends', 'Termina'), loc.formatTimeOfDay(_end), () async {
                final t = await showTimePicker(context: context, initialTime: _end);
                if (t != null) setState(() => _end = t);
              }),
            ],
            const SizedBox(height: 12),
            Row(children: [
              if (_e != null) ...[
                Expanded(child: ShopButton(label: tr('Delete', 'Borrar'), outline: true, onTap: _busy ? null : _delete)),
                const SizedBox(width: 10),
              ],
              Expanded(child: ShopButton(label: tr('Save', 'Guardar'), busy: _busy, onTap: _save)),
            ]),
          ]),
        ),
      ),
    );
  }
}
