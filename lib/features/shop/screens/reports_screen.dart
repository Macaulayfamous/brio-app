import 'package:flutter/material.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../models/shop_models.dart';
import '../services/shop_service.dart';
import '../widgets/shop_fields.dart';
import '../widgets/shop_ui.dart';

/// Seller Hub › Reports (RF-090 – RF-098). Day / Week / Month / Year buttons
/// (Month first), arrows, tap the title for a calendar, tap a bar to open that
/// part of the period. Owner-only numbers, worked out on the server.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key, required this.currency});
  final String currency;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  static final Map<String, ShopReport> _cache = {};
  String _period = 'month';
  DateTime _ref = DateTime.now();
  final List<(String, DateTime)> _trail = []; // drill-down breadcrumb
  ShopReport? _report;
  bool _failed = false;
  int _seq = 0;

  String get _key => '$_period|${_iso(_ref)}|${widget.currency}';
  static String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final key = _key;
    setState(() {
      _report = _cache[key]; // open straight away with what we saw before
      _failed = false;
    });
    final seq = ++_seq;
    try {
      final r = await ShopService.instance.report(period: _period, date: _iso(_ref), currency: widget.currency);
      _cache[key] = r;
      if (mounted && seq == _seq) setState(() => _report = r);
    } catch (_) {
      if (mounted && seq == _seq) setState(() => _failed = _report == null);
    }
  }

  void _setPeriod(String p) {
    if (p == _period) return;
    _trail.clear();
    _period = p;
    _load();
  }

  void _step(int dir) {
    final d = _ref;
    _ref = switch (_period) {
      'day' => d.add(Duration(days: dir)),
      'week' => d.add(Duration(days: 7 * dir)),
      'year' => DateTime(d.year + dir, d.month, 1),
      _ => DateTime(d.year, d.month + dir, 1),
    };
    _trail.clear();
    _load();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _ref,
      firstDate: DateTime(2025),
      lastDate: DateTime.now().add(const Duration(days: 366)),
    );
    if (picked == null) return;
    _ref = picked;
    _trail.clear();
    _load();
  }

  /// RF-098: Year → month, Month → week, Week → day, Day → movements of that hour.
  void _drill(Map<String, dynamic> bar) {
    final next = bar['drill'] as String?;
    final key = '${bar['key']}';
    if (next == null) {
      _showHour(int.tryParse(key) ?? 0);
      return;
    }
    final d = DateTime.tryParse(key.length == 7 ? '$key-01' : key);
    if (d == null) return;
    _trail.add((_period, _ref));
    _period = next;
    _ref = d;
    _load();
  }

  void _up() {
    if (_trail.isEmpty) return;
    final (p, r) = _trail.removeLast();
    _period = p;
    _ref = r;
    _load();
  }

  void _showHour(int hour) {
    final r = _report;
    if (r == null) return;
    final rows = r.movements.where((m) => DateTime.tryParse('${m['at']}')?.toLocal().hour == hour).toList();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${hour.toString().padLeft(2, '0')}:00 – ${hour.toString().padLeft(2, '0')}:59', style: shopText(16, weight: FontWeight.w800)),
            const SizedBox(height: 10),
            if (rows.isEmpty)
              Text(tr('No sales or refunds in this hour.', 'Sin ventas ni reembolsos en esta hora.'), style: shopText(13, color: ShopColors.muted))
            else
              for (final m in rows) _MoveRow(m: m, currency: r.currency),
          ]),
        ),
      ),
    );
  }

  String _title(BuildContext context) {
    final loc = MaterialLocalizations.of(context);
    final r = _report;
    switch (_period) {
      case 'day':
        return loc.formatMediumDate(_ref);
      case 'week':
        final from = r?.from?.toLocal() ?? _ref;
        final to = (r?.to?.toLocal() ?? _ref).subtract(const Duration(days: 1));
        return '${loc.formatShortMonthDay(from)} – ${loc.formatShortMonthDay(to)}';
      case 'year':
        return '${_ref.year}';
      default:
        return loc.formatMonthYear(_ref);
    }
  }

  String _barLabel(BuildContext context, Map<String, dynamic> b) {
    final key = '${b['key']}';
    final loc = MaterialLocalizations.of(context);
    switch (_period) {
      case 'year':
        final d = DateTime.tryParse('$key-01');
        return d == null ? key : loc.formatMonthYear(d).substring(0, 3);
      case 'month':
        final d = DateTime.tryParse(key);
        return d == null ? key : '${d.day}';
      case 'week':
        final d = DateTime.tryParse(key);
        return d == null ? key : loc.narrowWeekdays[d.weekday % 7];
      default:
        return key;
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _report;
    String m(int v) => shopMoney(v, r?.currency ?? widget.currency);
    return Scaffold(
      backgroundColor: ShopColors.page,
      appBar: shopAppBar(tr('Reports', 'Reportes'), actions: [
        Padding(
          padding: const EdgeInsets.only(right: 14),
          child: Center(child: ShopBadge(widget.currency, gold: false)),
        ),
      ]),
      body: RefreshIndicator(
        color: ShopColors.navy,
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            _Segment(
              value: _period,
              onChanged: _setPeriod,
              options: [
                ('day', tr('Day', 'Día')),
                ('week', tr('Week', 'Semana')),
                ('month', tr('Month', 'Mes')),
                ('year', tr('Year', 'Año')),
              ],
            ),
            const SizedBox(height: 10),
            Row(children: [
              IconButton(onPressed: () => _step(-1), icon: const Icon(Icons.chevron_left_rounded, color: ShopColors.navy)),
              Expanded(
                child: InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(10),
                  child: Column(children: [
                    Text(_title(context), maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis,
                        style: shopText(15, weight: FontWeight.w800)),
                    Text(tr('BRIMX Shop · Mexico City time', 'BRIMX Shop · hora de Ciudad de México'), maxLines: 1,
                        style: shopText(10.5, color: ShopColors.faint)),
                  ]),
                ),
              ),
              IconButton(onPressed: () => _step(1), icon: const Icon(Icons.chevron_right_rounded, color: ShopColors.navy)),
            ]),
            if (_trail.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _up,
                  icon: const Icon(Icons.arrow_upward_rounded, size: 16, color: ShopColors.blue),
                  label: Text(tr('Back to the ${_trail.last.$1}', 'Volver a ${_es(_trail.last.$1)}'),
                      style: shopText(12.5, weight: FontWeight.w700, color: ShopColors.blue)),
                ),
              ),
            const SizedBox(height: 6),
            if (r == null && _failed)
              ShopEmpty(
                icon: Icons.wifi_off_rounded,
                title: tr("The report didn't load", 'El reporte no se cargó'),
                body: tr('Check your connection and try again.', 'Revisa tu conexión e inténtalo de nuevo.'),
                action: tr('Try again', 'Reintentar'),
                onAction: _load,
              )
            else if (r == null) ...[
              const ShopSkeleton(height: 110, radius: 20),
              const SizedBox(height: 10),
              const ShopSkeleton(height: 72, radius: 16),
              const SizedBox(height: 10),
              const ShopSkeleton(height: 200, radius: 18),
            ] else ...[
              _Hero(report: r, money: m),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: _Kpi(tr('Net sales', 'Ventas netas'), m(r.k('netSalesMinor')))),
                const SizedBox(width: 8),
                Expanded(child: _Kpi(tr('Refunds', 'Reembolsos'), r.k('refundsMinor') == 0 ? m(0) : '−${m(r.k('refundsMinor'))}',
                    color: r.k('refundsMinor') > 0 ? AppColors.error : null)),
                const SizedBox(width: 8),
                Expanded(child: _Kpi(tr('Orders', 'Pedidos'), '${r.k('paidOrders')}')),
              ]),
              const SizedBox(height: 10),
              _ChartCard(
                report: r,
                period: _period,
                label: (b) => _barLabel(context, b),
                onBar: _drill,
                money: m,
              ),
              const SizedBox(height: 10),
              _FinanceCard(report: r, money: m),
              const SizedBox(height: 10),
              _MoreKpis(report: r, money: m),
              if (r.products.isNotEmpty) ...[
                ShopSectionLabel(tr('Best products', 'Productos más vendidos')),
                ShopCard(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
                  child: Column(children: [
                    for (final p in r.products.take(5))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child: Row(children: [
                          Expanded(
                            child: Text('${p['title']}', maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis,
                                style: shopText(13, weight: FontWeight.w600)),
                          ),
                          const SizedBox(width: 10),
                          Text(tr('${p['netUnits']} sold', '${p['netUnits']} vendidos'), maxLines: 1,
                              style: shopText(12, weight: FontWeight.w700)),
                        ]),
                      ),
                  ]),
                ),
              ],
              if (r.movements.isNotEmpty) ...[
                const SizedBox(height: 4),
                ShopSectionLabel(tr('Movements', 'Movimientos')),
                ShopCard(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
                  child: Column(children: [for (final mv in r.movements.take(12)) _MoveRow(m: mv, currency: r.currency)]),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

String _es(String p) => switch (p) { 'day' => 'el día', 'week' => 'la semana', 'year' => 'el año', _ => 'el mes' };

class _Segment extends StatelessWidget {
  const _Segment({required this.value, required this.onChanged, required this.options});
  final String value;
  final ValueChanged<String> onChanged;
  final List<(String, String)> options;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(color: const Color(0xFFEEF1F7), borderRadius: BorderRadius.circular(12)),
    child: Row(children: [
      for (final o in options)
        Expanded(
          child: GestureDetector(
            onTap: () => onChanged(o.$1),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: value == o.$1 ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                boxShadow: value == o.$1 ? const [BoxShadow(color: Color(0x1F0A1E66), blurRadius: 3, offset: Offset(0, 1))] : null,
              ),
              child: Text(o.$2, maxLines: 1,
                  style: shopText(12.5, weight: FontWeight.w600, color: value == o.$1 ? ShopColors.navy : ShopColors.muted)),
            ),
          ),
        ),
    ]),
  );
}

class _Hero extends StatelessWidget {
  const _Hero({required this.report, required this.money});
  final ShopReport report;
  final String Function(int) money;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
    decoration: BoxDecoration(color: ShopColors.navy, borderRadius: BorderRadius.circular(20)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(tr('Your net proceeds', 'Tu pago neto'), style: shopText(11.5, color: Colors.white70)),
      const SizedBox(height: 2),
      Text(money(report.k('proceedsMinor')), maxLines: 1, style: shopText(28, weight: FontWeight.w800, color: Colors.white)),
      const SizedBox(height: 4),
      Text(
        tr('After the BRIMX fee · not a bank deposit or profit', 'Después del cargo BRIMX · no es depósito ni ganancia'),
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: shopText(11, color: Colors.white60),
      ),
    ]),
  );
}

class _Kpi extends StatelessWidget {
  const _Kpi(this.label, this.value, {this.color});
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) => ShopCard(
    padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
    radius: 16,
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: shopText(11, weight: FontWeight.w600, color: ShopColors.muted)),
      const SizedBox(height: 4),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(value, maxLines: 1, style: shopText(16, weight: FontWeight.w800, color: color ?? ShopColors.ink)),
      ),
    ]),
  );
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.report, required this.period, required this.label, required this.onBar, required this.money});
  final ShopReport report;
  final String period;
  final String Function(Map<String, dynamic>) label;
  final ValueChanged<Map<String, dynamic>> onBar;
  final String Function(int) money;

  @override
  Widget build(BuildContext context) {
    final bars = report.chart;
    final top = bars.fold<int>(1, (a, b) => [a, (b['collectionsMinor'] as num? ?? 0).toInt()].reduce((x, y) => x > y ? x : y));
    final peak = report.kOrNull('peakHour');
    final title = switch (period) {
      'year' => tr('Sales by month', 'Ventas por mes'),
      'week' => tr('Sales by day', 'Ventas por día'),
      'day' => tr('Sales by hour', 'Ventas por hora'),
      _ => tr('Sales by week', 'Ventas por semana'),
    };
    final many = bars.length > 12;
    return ShopCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(title, maxLines: 1, style: shopText(13, weight: FontWeight.w700))),
          Text(period == 'day' ? tr('Tap an hour', 'Toca una hora') : tr('Tap a bar to open it', 'Toca una barra para abrirla'),
              maxLines: 1, style: shopText(10.5, color: ShopColors.faint)),
        ]),
        const SizedBox(height: 12),
        SizedBox(
          height: 150,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final b in bars)
              Expanded(
                child: Tooltip(
                  message: '${label(b)} · ${money((b['collectionsMinor'] as num? ?? 0).toInt())}',
                  child: InkWell(
                    onTap: () => onBar(b),
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Flexible(
                          child: Container(
                            width: many ? 6 : 20,
                            height: 4 + 116 * ((b['collectionsMinor'] as num? ?? 0) / top).clamp(0, 1).toDouble(),
                            decoration: BoxDecoration(color: ShopColors.blue, borderRadius: BorderRadius.circular(many ? 3 : 6)),
                          ),
                        ),
                        if ((b['refundsMinor'] as num? ?? 0) > 0) ...[
                          const SizedBox(width: 2),
                          Container(
                            width: many ? 3 : 7,
                            height: 4 + 116 * ((b['refundsMinor'] as num) / top).clamp(0, 1).toDouble(),
                            decoration: BoxDecoration(color: AppColors.error, borderRadius: BorderRadius.circular(3)),
                          ),
                        ],
                      ]),
                      const SizedBox(height: 6),
                      Text(many && bars.indexOf(b) % 4 != 0 ? '' : label(b), maxLines: 1, softWrap: false,
                          style: shopText(10, color: ShopColors.faint)),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 8),
        Row(children: [
          _legend(ShopColors.blue, tr('Sales', 'Ventas')),
          const SizedBox(width: 14),
          _legend(AppColors.error, tr('Refunds', 'Reembolsos')),
          const Spacer(),
          if (peak != null)
            Text(tr('Peak hour ${peak.toString().padLeft(2, '0')}:00', 'Hora pico ${peak.toString().padLeft(2, '0')}:00'),
                maxLines: 1, style: shopText(10.5, color: ShopColors.muted)),
        ]),
      ]),
    );
  }

  Widget _legend(Color c, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
    Container(width: 8, height: 8, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2))),
    const SizedBox(width: 5),
    Text(t, style: shopText(10.5, color: ShopColors.muted)),
  ]);
}

class _FinanceCard extends StatelessWidget {
  const _FinanceCard({required this.report, required this.money});
  final ShopReport report;
  final String Function(int) money;

  @override
  Widget build(BuildContext context) {
    final inv = report.k('investmentMinor');
    final sales = report.k('netSalesMinor');
    final top = [inv, sales, 1].reduce((a, b) => a > b ? a : b);
    final margin = report.kOrNull('marginMinor');
    Widget bar(String l, int v, Color c, Color vc) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(l, maxLines: 1, style: shopText(11.5, color: ShopColors.muted))),
        Text(money(v), maxLines: 1, style: shopText(12, weight: FontWeight.w700, color: vc)),
      ]),
      const SizedBox(height: 5),
      FractionallySizedBox(
        widthFactor: (v / top).clamp(0.02, 1).toDouble(),
        child: Container(height: 8, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(4))),
      ),
      const SizedBox(height: 10),
    ]);
    return ShopCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('Investment vs sales', 'Inversión vs ventas'), style: shopText(13, weight: FontWeight.w700)),
        const SizedBox(height: 10),
        bar(tr('Invested in stock', 'Invertido en inventario') + (report.flag('investmentPending') ? tr(' · cost pending', ' · costo pendiente') : ''),
            inv, ShopColors.gold, ShopColors.goldDeep),
        bar(tr('Net sales', 'Ventas netas'), sales, ShopColors.blue, ShopColors.navy),
        const Divider(height: 8, color: ShopColors.line),
        const SizedBox(height: 4),
        ShopRow(tr('Cost of goods sold', 'Costo de lo vendido'), money(report.k('cogsMinor'))),
        ShopRow(
          tr('Margin after cost of goods', 'Margen después del costo'),
          margin == null ? tr('Cost pending', 'Costo pendiente') : money(margin),
          strong: true,
          valueColor: margin == null ? ShopColors.faint : (margin >= 0 ? AppColors.success : AppColors.error),
        ),
        const SizedBox(height: 4),
        Text(
          tr('Stock bought this period isn’t always sold this period, so investment is never subtracted from sales.',
              'El inventario comprado no siempre se vende en el mismo periodo; la inversión no se resta de las ventas.'),
          style: shopText(10.5, color: ShopColors.faint, height: 1.45),
        ),
      ]),
    );
  }
}

class _MoreKpis extends StatelessWidget {
  const _MoreKpis({required this.report, required this.money});
  final ShopReport report;
  final String Function(int) money;

  @override
  Widget build(BuildContext context) {
    final avg = report.kOrNull('averageOrderMinor');
    return ShopCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Column(children: [
        ShopRow(tr('Confirmed payments', 'Pagos confirmados'), money(report.k('collectionsMinor'))),
        ShopRow(tr('Promotion discounts', 'Descuentos por promoción'), money(report.k('discountMinor'))),
        ShopRow(tr('BRIMX commission + card fee + VAT', 'Comisión BRIMX + cargo por tarjeta + IVA'), money(report.k('feesMinor')), minus: true),
        ShopRow(tr('Units sold · refunded · net', 'Unidades vendidas · reembolsadas · netas'),
            '${report.k('unitsSold')} · ${report.k('refundedUnits')} · ${report.k('netUnits')}'),
        ShopRow(tr('Average order', 'Pedido promedio'), avg == null ? tr('No data', 'Sin datos') : money(avg)),
        ShopRow(tr('To pick up · picked up', 'Por entregar · entregados'), '${report.k('toPickUp')} · ${report.k('pickedUp')}'),
      ]),
    );
  }
}

class _MoveRow extends StatelessWidget {
  const _MoveRow({required this.m, required this.currency});
  final Map<String, dynamic> m;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final refund = m['type'] == 'REFUND';
    final at = DateTime.tryParse('${m['at']}')?.toLocal();
    final loc = MaterialLocalizations.of(context);
    final when = at == null ? '' : '${loc.formatShortMonthDay(at)} · ${loc.formatTimeOfDay(TimeOfDay.fromDateTime(at))}';
    final amount = (m['amountMinor'] as num? ?? 0).toInt();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Icon(refund ? Icons.undo_rounded : Icons.shopping_bag_outlined, size: 18, color: refund ? AppColors.error : ShopColors.blue),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${m['title']}', maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: shopText(12.5, weight: FontWeight.w600)),
            Text('${refund ? tr('Refund', 'Reembolso') : tr('Sale', 'Venta')} · ×${m['quantity']} · $when', maxLines: 1,
                softWrap: false, overflow: TextOverflow.ellipsis, style: shopText(11, color: ShopColors.muted)),
          ]),
        ),
        const SizedBox(width: 10),
        Text(amount < 0 ? '−${shopMoney(-amount, currency)}' : shopMoney(amount, currency), maxLines: 1,
            style: shopText(12.5, weight: FontWeight.w700, color: refund ? AppColors.error : ShopColors.ink)),
      ]),
    );
  }
}
