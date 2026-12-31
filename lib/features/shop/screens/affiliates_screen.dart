import 'package:flutter/material.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../models/shop_models.dart';
import '../services/shop_service.dart';
import '../widgets/shop_fields.dart';
import '../widgets/shop_ui.dart';

/// Seller Hub › Affiliate shops (RF-067 – RF-074). Gyms and trainers switch
/// a selling shop on or off for each approved boxer. Off by default; turning
/// it off removes their listings at once and keeps past orders.
class AffiliatesScreen extends StatefulWidget {
  const AffiliatesScreen({super.key});

  @override
  State<AffiliatesScreen> createState() => _AffiliatesScreenState();
}

class _AffiliatesScreenState extends State<AffiliatesScreen> {
  final _shop = ShopService.instance;
  final Set<String> _busy = {};
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      await _shop.loadAffiliates();
      if (mounted) setState(() => _failed = false);
    } catch (_) {
      if (mounted) setState(() => _failed = _shop.affiliates.value == null);
    }
  }

  Future<void> _set(String id, bool on) async {
    setState(() => _busy.add(id));
    try {
      await _shop.setAffiliate(id, on);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _setCalendar(String id, bool on) async {
    setState(() => _busy.add(id));
    try {
      await _shop.setAffiliateCalendar(id, on);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _decline(String id) async {
    setState(() => _busy.add(id));
    try {
      await _shop.declineAffiliate(id);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ShopColors.page,
    appBar: shopAppBar(tr('Affiliate shops', 'Tiendas afiliadas')),
    body: RefreshIndicator(
      color: ShopColors.navy,
      onRefresh: _refresh,
      child: ValueListenableBuilder<List<Map<String, dynamic>>?>(
        valueListenable: _shop.affiliates,
        builder: (context, list, _) {
          if (list == null && _failed) {
            return ListView(children: [
              ShopEmpty(
                icon: Icons.wifi_off_rounded,
                title: tr("Affiliates didn't load", 'Los afiliados no se cargaron'),
                body: tr('Check your connection and try again.', 'Revisa tu conexión e inténtalo de nuevo.'),
                action: tr('Try again', 'Reintentar'),
                onAction: _refresh,
              ),
            ]);
          }
          final members = list ?? const <Map<String, dynamic>>[];
          final requests = members.where((m) => m['requested'] == true && m['enabled'] != true).toList();
          final active = members.where((m) => m['enabled'] == true).toList();
          final sales = active.fold<int>(0, (a, m) => a + ((m['monthSalesMinor'] as num?) ?? 0).toInt());
          final currency = active.isNotEmpty ? '${active.first['currency']}' : 'MXN';
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: ShopColors.navy, borderRadius: BorderRadius.circular(20)),
                child: Row(children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(color: ShopColors.gold.withValues(alpha: .18), borderRadius: BorderRadius.circular(14)),
                    child: const Icon(Icons.storefront_outlined, color: ShopColors.gold),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('Let your boxers sell', 'Deja vender a tus boxeadores'), style: shopText(14.5, weight: FontWeight.w700, color: Colors.white)),
                      const SizedBox(height: 3),
                      Text(
                        tr('Approved members open their own shop in BRIMX Shop. You can switch it off any time.',
                            'Los miembros aprobados abren su propia tienda en BRIMX Shop. Puedes apagarla cuando quieras.'),
                        style: shopText(11.5, color: Colors.white70, height: 1.45),
                      ),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: _Kpi(tr('Active', 'Activos'), '${active.length}')),
                const SizedBox(width: 8),
                Expanded(child: _Kpi(tr('Requests', 'Solicitudes'), '${requests.length}', color: requests.isEmpty ? null : ShopColors.goldDeep)),
                const SizedBox(width: 8),
                Expanded(child: _Kpi(tr('Their sales', 'Sus ventas'), shopMoney(sales, currency))),
              ]),
              if (list == null) ...[
                const SizedBox(height: 16),
                for (var i = 0; i < 3; i++) ...[const ShopSkeleton(height: 66, radius: 16), const SizedBox(height: 10)],
              ] else if (members.isEmpty) ...[
                const SizedBox(height: 8),
                ShopEmpty(
                  icon: Icons.groups_outlined,
                  title: tr('No affiliated boxers yet', 'Aún no hay boxeadores afiliados'),
                  body: tr('Boxers who accept you as their trainer on BRIMX appear here.',
                      'Los boxeadores que te aceptan como entrenador en BRIMX aparecen aquí.'),
                ),
              ] else ...[
                if (requests.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  ShopSectionLabel(tr('Requests', 'Solicitudes')),
                  for (final m in requests) ...[
                    ShopCard(
                      child: Column(children: [
                        _Person(m: m),
                        const SizedBox(height: 12),
                        Row(children: [
                          Expanded(
                            child: ShopButton(
                              label: tr('Decline', 'Rechazar'),
                              outline: true,
                              busy: _busy.contains(m['userId']),
                              onTap: () => _decline('${m['userId']}'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ShopButton(
                              label: tr('Approve', 'Aprobar'),
                              busy: _busy.contains(m['userId']),
                              onTap: () => _set('${m['userId']}', true),
                            ),
                          ),
                        ]),
                      ]),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
                const SizedBox(height: 4),
                ShopSectionLabel(tr('Your affiliates', 'Tus afiliados')),
                ShopCard(
                  padding: const EdgeInsets.fromLTRB(14, 2, 8, 2),
                  child: Column(children: [
                    for (final m in members.where((m) => !requests.contains(m)))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(children: [
                          Expanded(child: _Person(m: m, showSales: true)),
                          // RF-068 shop switch and RF-078 calendar switch, independent of each other.
                          Column(mainAxisSize: MainAxisSize.min, children: [
                            _MiniSwitch(
                              label: tr('Shop', 'Tienda'),
                              value: m['enabled'] == true,
                              onChanged: _busy.contains(m['userId']) || m['enabledElsewhere'] == true
                                  ? null
                                  : (v) => _set('${m['userId']}', v),
                            ),
                            _MiniSwitch(
                              label: tr('Calendar', 'Calendario'),
                              value: m['calendarEnabled'] == true,
                              onChanged: _busy.contains(m['userId']) ? null : (v) => _setCalendar('${m['userId']}', v),
                            ),
                          ]),
                        ]),
                      ),
                  ]),
                ),
              ],
            ],
          );
        },
      ),
    ),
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
        child: Text(value, maxLines: 1, style: shopText(17, weight: FontWeight.w800, color: color ?? ShopColors.ink)),
      ),
    ]),
  );
}

class _Person extends StatelessWidget {
  const _Person({required this.m, this.showSales = false});
  final Map<String, dynamic> m;
  final bool showSales;

  @override
  Widget build(BuildContext context) {
    final name = '${m['name']}';
    final photo = '${m['photo'] ?? ''}';
    final on = m['enabled'] == true;
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final initials = parts.isEmpty ? '?' : (parts.first[0] + (parts.length > 1 ? parts[1][0] : '')).toUpperCase();
    final sub = m['enabledElsewhere'] == true
        ? tr('Selling with another gym', 'Vende con otro gimnasio')
        : on
        ? tr('Boxer · ${m['products']} products', 'Boxeador · ${m['products']} productos')
        : m['requested'] == true
        ? tr('Wants to sell in BRIMX Shop', 'Quiere vender en BRIMX Shop')
        : tr('Shop off · past orders kept', 'Tienda apagada · pedidos guardados');
    return Row(children: [
      CircleAvatar(
        radius: 21,
        backgroundColor: on || m['requested'] == true ? ShopColors.navy : const Color(0xFF9AA3B5),
        backgroundImage: photo.isNotEmpty ? NetworkImage(photo) : null,
        child: photo.isEmpty ? Text(initials, style: shopText(13.5, weight: FontWeight.w800, color: Colors.white)) : null,
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis,
              style: shopText(13.5, weight: FontWeight.w700, color: on || m['requested'] == true ? ShopColors.ink : ShopColors.muted)),
          const SizedBox(height: 2),
          Text(sub, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: shopText(11.5, color: ShopColors.muted)),
        ]),
      ),
      if (showSales && on) ...[
        const SizedBox(width: 8),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(shopMoney(((m['monthSalesMinor'] as num?) ?? 0).toInt(), '${m['currency']}'), maxLines: 1,
              style: shopText(12.5, weight: FontWeight.w700)),
          Text(tr('this month', 'este mes'), style: shopText(10, color: ShopColors.faint)),
        ]),
      ],
    ]);
  }
}

class _MiniSwitch extends StatelessWidget {
  const _MiniSwitch({required this.label, required this.value, required this.onChanged});
  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    Text(label, style: shopText(10.5, weight: FontWeight.w600, color: ShopColors.muted)),
    Transform.scale(
      scale: .78,
      child: Switch(
        value: value,
        onChanged: onChanged,
        activeThumbColor: Colors.white,
        activeTrackColor: AppColors.success,
      ),
    ),
  ]);
}
