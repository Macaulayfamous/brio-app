import 'package:flutter/material.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../models/shop_models.dart';
import '../services/shop_service.dart';
import '../widgets/shop_fields.dart';
import '../widgets/shop_ui.dart';

/// Seller Hub › Promotions (RF-060 – RF-062): discounts and special offers on
/// the seller's own products. Opens with the last list it saw and refreshes
/// quietly.
class PromotionsScreen extends StatefulWidget {
  const PromotionsScreen({super.key});

  @override
  State<PromotionsScreen> createState() => _PromotionsScreenState();
}

class _PromotionsScreenState extends State<PromotionsScreen> {
  final _shop = ShopService.instance;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _refresh();
    if (_shop.myProducts.value == null) _shop.loadMyProducts().catchError((_) => const <ShopProduct>[]);
  }

  Future<void> _refresh() async {
    try {
      await _shop.loadPromotions();
      if (mounted) setState(() => _failed = false);
    } catch (e) {
      if (mounted) setState(() => _failed = _shop.promotions.value == null);
    }
  }

  Future<void> _edit([ShopPromotion? p]) async {
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => PromotionEditorScreen(existing: p)));
  }

  Future<void> _toggle(ShopPromotion p, bool on) async {
    try {
      await _shop.setPromotionActive(p.promoId, on);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ShopColors.page,
    appBar: shopAppBar(tr('Promotions', 'Promociones')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => _edit(),
      backgroundColor: ShopColors.navy,
      icon: const Icon(Icons.add_rounded, color: Colors.white),
      label: Text(tr('New promotion', 'Nueva promoción'), style: shopText(13.5, weight: FontWeight.w700, color: Colors.white)),
    ),
    body: RefreshIndicator(
      color: ShopColors.navy,
      onRefresh: _refresh,
      child: ValueListenableBuilder<List<ShopPromotion>?>(
        valueListenable: _shop.promotions,
        builder: (context, list, _) {
          if (list == null && _failed) {
            return ListView(children: [
              ShopEmpty(
                icon: Icons.wifi_off_rounded,
                title: tr("Promotions didn't load", 'Las promociones no se cargaron'),
                body: tr('Check your connection and try again.', 'Revisa tu conexión e inténtalo de nuevo.'),
                action: tr('Try again', 'Reintentar'),
                onAction: _refresh,
              ),
            ]);
          }
          if (list == null) {
            return ListView(padding: const EdgeInsets.all(16), children: [
              for (var i = 0; i < 3; i++) ...[const ShopSkeleton(height: 82, radius: 16), const SizedBox(height: 12)],
            ]);
          }
          if (list.isEmpty) {
            return ListView(children: [
              ShopEmpty(
                icon: Icons.local_offer_outlined,
                title: tr('No promotions yet', 'Aún no hay promociones'),
                body: tr('Run a discount, like 5% Today Only, or a special offer such as Christmas 10%.',
                    'Haz un descuento, como 5% Solo hoy, o una oferta especial como Navidad 10%.'),
              ),
            ]);
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (_, i) => _PromoCard(promo: list[i], onTap: () => _edit(list[i]), onToggle: (on) => _toggle(list[i], on)),
          );
        },
      ),
    ),
  );
}

String _stateLabel(String s) => switch (s) {
  'RUNNING' => tr('Running', 'Activa'),
  'SCHEDULED' => tr('Scheduled', 'Programada'),
  'ENDED' => tr('Ended', 'Terminada'),
  _ => tr('Off', 'Apagada'),
};

class _PromoCard extends StatelessWidget {
  const _PromoCard({required this.promo, required this.onTap, required this.onToggle});
  final ShopPromotion promo;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final p = promo;
    final loc = MaterialLocalizations.of(context);
    final name = p.title.isNotEmpty ? p.title : (p.isOffer ? tr('Special offer', 'Oferta especial') : tr('Discount', 'Descuento'));
    final when = p.todayOnly
        ? tr('Today only', 'Solo hoy')
        : '${p.startsAt == null ? '' : loc.formatShortMonthDay(p.startsAt!)} – ${p.endsAt == null ? '' : loc.formatShortMonthDay(p.endsAt!)}';
    final scope = p.productIds.isEmpty
        ? tr('All products', 'Todos los productos')
        : tr('${p.productIds.length} products', '${p.productIds.length} productos');
    final running = p.state == 'RUNNING';
    return ShopCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: InkWell(
        onTap: onTap,
        child: Row(children: [
          Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: p.isOffer ? ShopColors.gold.withValues(alpha: .18) : ShopColors.navy.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text('${p.percent}%', style: shopText(15, weight: FontWeight.w800, color: p.isOffer ? ShopColors.goldDeep : ShopColors.navy)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: shopText(14, weight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text('$when · $scope', maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis,
                  style: shopText(11.5, color: ShopColors.muted)),
              const SizedBox(height: 3),
              Text(_stateLabel(p.state), maxLines: 1,
                  style: shopText(11.5, weight: FontWeight.w700, color: running ? AppColors.success : ShopColors.faint)),
            ]),
          ),
          Switch(
            value: p.active,
            onChanged: p.state == 'ENDED' ? null : onToggle,
            activeThumbColor: Colors.white,
            activeTrackColor: ShopColors.navy,
          ),
        ]),
      ),
    );
  }
}

/// Create or edit a Discount (title optional) or Special offer (title required).
class PromotionEditorScreen extends StatefulWidget {
  const PromotionEditorScreen({super.key, this.existing});
  final ShopPromotion? existing;

  @override
  State<PromotionEditorScreen> createState() => _PromotionEditorScreenState();
}

class _PromotionEditorScreenState extends State<PromotionEditorScreen> {
  late final ShopPromotion? _p = widget.existing;
  late String _type = _p?.type ?? 'DISCOUNT';
  late final _title = TextEditingController(text: _p?.title ?? '');
  late final _percent = TextEditingController(text: _p == null ? '' : '${_p!.percent}');
  late bool _todayOnly = _p?.todayOnly ?? false;
  late DateTime _start = _p?.startsAt ?? DateTime.now();
  late DateTime _end = _p?.endsAt ?? DateTime.now().add(const Duration(days: 7));
  late bool _allProducts = _p?.productIds.isEmpty ?? true;
  late final Set<String> _chosen = {...?_p?.productIds};
  bool _saving = false;

  bool get _offer => _type == 'SPECIAL_OFFER';

  @override
  void dispose() {
    _title.dispose();
    _percent.dispose();
    super.dispose();
  }

  Future<void> _pick(bool start) async {
    final base = start ? _start : _end;
    final day = await showDatePicker(
      context: context,
      initialDate: base.isBefore(DateTime.now()) ? DateTime.now() : base,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 366)),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(base));
    if (!mounted) return;
    final t = time ?? TimeOfDay.fromDateTime(base);
    final picked = DateTime(day.year, day.month, day.day, t.hour, t.minute);
    setState(() => start ? _start = picked : _end = picked);
  }

  Future<void> _save() async {
    final pct = int.tryParse(_percent.text.trim());
    if (pct == null || pct < 1 || pct > 99) {
      AppSnackbar.error(context, message: tr('Enter a percentage from 1 to 99.', 'Ingresa un porcentaje de 1 a 99.'));
      return;
    }
    if (_offer && _title.text.trim().length < 2) {
      AppSnackbar.error(context, message: tr('A special offer needs a title, e.g. Christmas.', 'Una oferta especial necesita un título, ej. Navidad.'));
      return;
    }
    if (!_todayOnly && !_end.isAfter(_start)) {
      AppSnackbar.error(context, message: tr('The end must be after the start.', 'El fin debe ser después del inicio.'));
      return;
    }
    if (!_allProducts && _chosen.isEmpty) {
      AppSnackbar.error(context, message: tr('Choose at least one product.', 'Elige al menos un producto.'));
      return;
    }
    setState(() => _saving = true);
    try {
      await ShopService.instance.savePromotion(promoId: _p?.promoId, body: {
        'type': _type,
        'title': _title.text.trim(),
        'percent': pct,
        'todayOnly': _todayOnly,
        if (!_todayOnly) 'startsAt': _start.toUtc().toIso8601String(),
        if (!_todayOnly) 'endsAt': _end.toUtc().toIso8601String(),
        'productIds': _allProducts ? <String>[] : _chosen.toList(),
        if (_p == null) 'active': true,
      });
      if (!mounted) return;
      AppSnackbar.success(context, message: tr('Promotion saved', 'Promoción guardada'));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = MaterialLocalizations.of(context);
    String stamp(DateTime d) => '${loc.formatShortMonthDay(d)} · ${loc.formatTimeOfDay(TimeOfDay.fromDateTime(d))}';
    final pct = int.tryParse(_percent.text.trim()) ?? 0;
    return Scaffold(
      backgroundColor: ShopColors.page,
      appBar: shopAppBar(_p == null ? tr('New promotion', 'Nueva promoción') : tr('Edit promotion', 'Editar promoción')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
        children: [
          ShopSectionLabel(tr('Type', 'Tipo')),
          ShopChoice(
            options: [tr('Discount', 'Descuento'), tr('Special offer', 'Oferta especial')],
            value: _offer ? tr('Special offer', 'Oferta especial') : tr('Discount', 'Descuento'),
            onChanged: (v) => setState(() => _type = v == tr('Special offer', 'Oferta especial') ? 'SPECIAL_OFFER' : 'DISCOUNT'),
          ),
          const SizedBox(height: 18),
          ShopCard(child: Column(children: [
            ShopField(
              controller: _title,
              label: _offer ? tr('Offer title (required)', 'Título de la oferta (obligatorio)') : tr('Title (optional)', 'Título (opcional)'),
              hint: _offer ? tr("e.g. Mother's Day", 'ej. Día de las Madres') : tr('e.g. Weekend deal', 'ej. Fin de semana'),
              maxLength: 40,
            ),
            ShopField(
              controller: _percent,
              label: tr('Discount percentage', 'Porcentaje de descuento'),
              hint: '10',
              digitsOnly: true,
              onChanged: (_) => setState(() {}),
            ),
          ])),
          const SizedBox(height: 18),
          ShopSectionLabel(tr('When', 'Cuándo')),
          ShopCard(
            padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
            child: Column(children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr('Today only', 'Solo hoy'), style: shopText(14, weight: FontWeight.w600)),
                subtitle: Text(tr('Ends at midnight today', 'Termina hoy a medianoche'), style: shopText(11.5, color: ShopColors.muted)),
                value: _todayOnly,
                onChanged: (v) => setState(() => _todayOnly = v),
                activeThumbColor: Colors.white,
                activeTrackColor: ShopColors.navy,
              ),
              if (!_todayOnly) ...[
                const Divider(height: 1, color: ShopColors.line),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('Starts', 'Inicia'), style: shopText(13, color: ShopColors.muted)),
                  trailing: Text(stamp(_start), style: shopText(13.5, weight: FontWeight.w700)),
                  onTap: () => _pick(true),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('Ends', 'Termina'), style: shopText(13, color: ShopColors.muted)),
                  trailing: Text(stamp(_end), style: shopText(13.5, weight: FontWeight.w700)),
                  onTap: () => _pick(false),
                ),
              ],
            ]),
          ),
          const SizedBox(height: 18),
          ShopSectionLabel(tr('Products', 'Productos')),
          ShopCard(
            padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
            child: ValueListenableBuilder<List<ShopProduct>?>(
              valueListenable: ShopService.instance.myProducts,
              builder: (context, products, _) => Column(children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('All my products', 'Todos mis productos'), style: shopText(14, weight: FontWeight.w600)),
                  value: _allProducts,
                  onChanged: (v) => setState(() => _allProducts = v),
                  activeThumbColor: Colors.white,
                  activeTrackColor: ShopColors.navy,
                ),
                if (!_allProducts)
                  for (final prod in products ?? const <ShopProduct>[])
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      activeColor: ShopColors.navy,
                      value: _chosen.contains(prod.productId),
                      onChanged: (v) => setState(() => v == true ? _chosen.add(prod.productId) : _chosen.remove(prod.productId)),
                      title: Text(prod.title, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis,
                          style: shopText(13.5, weight: FontWeight.w600)),
                      subtitle: Text(
                        pct >= 1 && pct <= 99
                            ? '${prod.price} → ${shopMoney((prod.priceMinor * (100 - pct) / 100).round().clamp(100, prod.priceMinor), prod.currency)}'
                            : prod.price,
                        maxLines: 1,
                        style: shopText(11.5, color: ShopColors.muted),
                      ),
                    ),
              ]),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            tr('The base price stays the same. Buyers see the regular price, the discount and the final price while it runs. Your BRIMX fee is worked out on the price actually charged.',
                'El precio base no cambia. Los compradores ven el precio regular, el descuento y el precio final mientras está activa. Tu cargo BRIMX se calcula sobre el precio cobrado.'),
            style: shopText(11.5, color: ShopColors.faint, height: 1.45),
          ),
          const SizedBox(height: 22),
          ShopButton(label: tr('Save promotion', 'Guardar promoción'), busy: _saving, onTap: _save),
        ],
      ),
    );
  }
}
