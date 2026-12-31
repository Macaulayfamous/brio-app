import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/services/viewer.dart';
import '../../home/brio_home_tabs.dart';
import '../models/shop_models.dart';
import '../services/shop_service.dart';
import '../widgets/shop_fields.dart';
import '../widgets/shop_ui.dart';
import 'my_purchases_screen.dart';
import 'product_detail_screen.dart';
import 'seller_hub_screen.dart';

/// Home › BRIO Shop (RF-106 – RF-109): the public catalog of licensed
/// sellers' merchandise. Opens straight away with the last list it saw and
/// refreshes quietly.
class ShopFeedScreen extends StatefulWidget {
  const ShopFeedScreen({super.key, required this.tabs});
  final Widget tabs;

  @override
  State<ShopFeedScreen> createState() => _ShopFeedScreenState();
}

class _ShopFeedScreenState extends State<ShopFeedScreen> {
  final _shop = ShopService.instance;
  final _search = TextEditingController();
  Timer? _debounce;
  List<ShopProduct>? _results; // search/filter results (null = showing the feed)
  bool _failed = false;

  // RF-059 filters and RF-076 Best Sellers.
  String _filter = 'all';
  String _category = '';
  int? _minPrice; // minor units
  int? _maxPrice;
  int _loadSeq = 0;

  bool get _narrowed => _search.text.trim().isNotEmpty || _filter != 'all' || _category.isNotEmpty || _minPrice != null || _maxPrice != null;
  int get _extraFilters => (_category.isNotEmpty ? 1 : 0) + (_minPrice != null || _maxPrice != null ? 1 : 0);

  // Boxers see it too: they can ask their gym to sell, and affiliates run their shop here (RF-067).
  bool get _seller => const ['TRAINER', 'ORGANIZER', 'BOXER'].contains(Viewer.role);

  @override
  void initState() {
    super.initState();
    _refresh();
    _shop.loadPurchases().catchError((_) => const <ShopOrder>[]);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      await _shop.loadFeed();
      if (_narrowed) await _runSearch(_search.text);
      if (mounted) setState(() => _failed = false);
    } catch (_) {
      if (mounted) setState(() => _failed = _shop.feed.value == null);
    }
  }

  void _onSearch(String text) {
    _debounce?.cancel();
    if (!_narrowed) {
      setState(() => _results = null);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () => _runSearch(text));
  }

  Future<void> _runSearch(String text) async {
    final seq = ++_loadSeq;
    try {
      final r = await _shop.loadFeed(
        query: text,
        filter: _filter,
        category: _category,
        minPriceMinor: _minPrice,
        maxPriceMinor: _maxPrice,
      );
      if (mounted && seq == _loadSeq) setState(() => _results = r);
    } catch (_) {}
  }

  void _setFilter(String f) {
    if (f == _filter) return;
    setState(() {
      _filter = f;
      _results = _narrowed ? const [] : null;
    });
    if (_narrowed) _runSearch(_search.text);
  }

  Future<void> _openFilters() async {
    final picked = await showModalBottomSheet<(String, int?, int?)>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _FilterSheet(category: _category, minPrice: _minPrice, maxPrice: _maxPrice),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _category = picked.$1;
      _minPrice = picked.$2;
      _maxPrice = picked.$3;
      _results = _narrowed ? const [] : null;
    });
    if (_narrowed) _runSearch(_search.text);
  }

  Future<void> _openProduct(ShopProduct p) async {
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => ProductDetailScreen(initial: p)));
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.sizeOf(context).width > 700 ? (MediaQuery.sizeOf(context).width - 680) / 2 : 0.0;
    return ColoredBox(
      color: ShopColors.page,
      child: RefreshIndicator(
        color: ShopColors.navy,
        onRefresh: _refresh,
        child: ValueListenableBuilder<List<ShopProduct>?>(
          valueListenable: _shop.feed,
          builder: (context, feed, _) {
            final list = _results ?? feed;
            return CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                BrioHomeHeader(
                  tabs: widget.tabs,
                  actions: [
                    ValueListenableBuilder<List<ShopOrder>?>(
                      valueListenable: _shop.purchases,
                      builder: (context, orders, _) => BrioHeaderButton(
                        icon: Icons.receipt_long_outlined,
                        tooltip: tr('My purchases', 'Mis compras'),
                        badge: (orders ?? const []).where((o) => o.paid).length,
                        onTap: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => const MyPurchasesScreen())),
                      ),
                    ),
                    if (_seller)
                      BrioHeaderButton(
                        icon: Icons.storefront_outlined,
                        tooltip: tr('My shop', 'Mi tienda'),
                        onTap: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => const SellerHubScreen())),
                      ),
                  ],
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16 + inset, 14, 16 + inset, 6),
                    child: _SearchField(controller: _search, onChanged: _onSearch),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: EdgeInsets.fromLTRB(16 + inset, 4, 16 + inset, 4),
                      children: [
                        _FilterChip(
                          label: _extraFilters > 0 ? tr('Filters · $_extraFilters', 'Filtros · $_extraFilters') : tr('Filters', 'Filtros'),
                          icon: Icons.tune_rounded,
                          selected: _extraFilters > 0,
                          onTap: _openFilters,
                        ),
                        for (final f in const [
                          ('all', 'All', 'Todo'),
                          ('discounts', 'Discounts', 'Descuentos'),
                          ('offers', 'Special offers', 'Ofertas especiales'),
                          ('best', 'Best sellers', 'Más vendidos'),
                        ])
                          _FilterChip(label: tr(f.$2, f.$3), selected: _filter == f.$1, onTap: () => _setFilter(f.$1)),
                      ],
                    ),
                  ),
                ),
                if (list == null && !_failed)
                  _grid(inset, [for (var i = 0; i < 6; i++) const _ProductSkeleton()])
                else if (list == null)
                  SliverToBoxAdapter(
                    child: ShopEmpty(
                      icon: Icons.wifi_off_rounded,
                      title: tr("The shop didn't load", 'La tienda no se cargó'),
                      body: tr('Check your connection and try again.', 'Revisa tu conexión e inténtalo de nuevo.'),
                      action: tr('Try again', 'Reintentar'),
                      onAction: _refresh,
                    ),
                  )
                else if (list.isEmpty)
                  SliverToBoxAdapter(
                    child: _results != null
                        ? ShopEmpty(
                            icon: Icons.search_off_rounded,
                            title: tr('No matches', 'Sin resultados'),
                            body: _filter == 'all' && _extraFilters == 0
                                ? tr('Try another product or seller name.', 'Prueba con otro producto o vendedor.')
                                : tr('Nothing matches these filters right now.', 'Nada coincide con estos filtros por ahora.'),
                          )
                        : ShopEmpty(
                            icon: Icons.storefront_outlined,
                            title: tr('The shop is opening soon', 'La tienda abre pronto'),
                            body: tr('Gloves, wraps and gear from BRIMX gyms, trainers and promoters will appear here.',
                                'Guantes, vendas y equipo de gimnasios, entrenadores y promotores BRIMX aparecerán aquí.'),
                          ),
                  )
                else
                  _grid(inset, [for (final p in list) _ProductCard(product: p, onTap: () => _openProduct(p))]),
                const SliverToBoxAdapter(child: SizedBox(height: 28)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _grid(double inset, List<Widget> children) => SliverPadding(
    padding: EdgeInsets.fromLTRB(16 + inset, 10, 16 + inset, 0),
    sliver: SliverGrid.count(
      crossAxisCount: 2,
      mainAxisSpacing: 14,
      crossAxisSpacing: 12,
      childAspectRatio: .70,
      children: children,
    ),
  );
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 48,
    child: TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: shopText(14),
      decoration: InputDecoration(
        hintText: tr('Search products or sellers', 'Busca productos o vendedores'),
        hintStyle: shopText(13.5, color: ShopColors.faint),
        prefixIcon: const Icon(Icons.search_rounded, color: ShopColors.faint, size: 21),
        filled: true,
        fillColor: Colors.white,
        contentPadding: EdgeInsets.zero,
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: ShopColors.line)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: ShopColors.blue, width: 1.2)),
      ),
    ),
  );
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.onTap});
  final ShopProduct product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final low = !p.soldOut && p.available <= 3;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AspectRatio(
          aspectRatio: 1,
          child: Stack(fit: StackFit.expand, children: [
            Opacity(opacity: p.soldOut ? .55 : 1, child: ShopPhoto(p.cover, radius: 16)),
            if (p.onPromo || p.bestSeller)
              Positioned(
                left: 8,
                top: 8,
                child: ShopBadge(
                  p.onPromo ? p.promo!.label : tr('Best seller', 'Más vendido'),
                  gold: p.onPromo ? p.promo!.isOffer : true,
                ),
              ),
          ]),
        ),
        const SizedBox(height: 10),
        Text(p.title, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: shopText(13.5, weight: FontWeight.w600, height: 1.3)),
        const SizedBox(height: 3),
        Text(p.seller.name, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: shopText(11.5, color: ShopColors.muted)),
        const Spacer(),
        Row(children: [
          Text(p.finalPrice, maxLines: 1, style: shopText(15, weight: FontWeight.w800, color: ShopColors.navy)),
          const SizedBox(width: 6),
          if (p.onPromo)
            Flexible(
              child: Text(p.price, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis,
                  style: shopText(11.5, color: ShopColors.faint).copyWith(decoration: TextDecoration.lineThrough)),
            )
          else ...[
          if (p.soldOut)
            Text(tr('| Sold out', '| Agotado'), style: shopText(11.5, weight: FontWeight.w600, color: ShopColors.faint))
          else if (low)
            Text(tr('| ${p.available} left', '| Quedan ${p.available}'), style: shopText(11.5, weight: FontWeight.w600, color: ShopColors.goldDeep)),
          ],
        ]),
      ]),
    );
  }
}

class _ProductSkeleton extends StatelessWidget {
  const _ProductSkeleton();

  @override
  Widget build(BuildContext context) => const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    AspectRatio(aspectRatio: 1, child: ShopSkeleton(radius: 16)),
    SizedBox(height: 12),
    ShopSkeleton(width: 120),
    SizedBox(height: 7),
    ShopSkeleton(width: 80, height: 11),
    Spacer(),
    ShopSkeleton(width: 60, height: 16),
  ]);
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onTap, this.icon});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? ShopColors.navy : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? ShopColors.navy : ShopColors.line),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: selected ? Colors.white : ShopColors.ink),
            const SizedBox(width: 6),
          ],
          Text(label, maxLines: 1, softWrap: false,
              style: shopText(12.5, weight: FontWeight.w600, color: selected ? Colors.white : ShopColors.ink)),
        ]),
      ),
    ),
  );
}

/// Category and price range (on the price buyers pay now).
class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.category, required this.minPrice, required this.maxPrice});
  final String category;
  final int? minPrice;
  final int? maxPrice;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  static const _categories = ['Gloves', 'Wraps', 'Apparel', 'Equipment', 'Protection', 'Other'];
  static const _categoriesEs = ['Guantes', 'Vendas', 'Ropa', 'Equipo', 'Protección', 'Otro'];
  late String _category = widget.category;
  late final _min = TextEditingController(text: shopMajor(widget.minPrice));
  late final _max = TextEditingController(text: shopMajor(widget.maxPrice));

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('Filters', 'Filtros'), style: shopText(17, weight: FontWeight.w800)),
        const SizedBox(height: 16),
        Text(tr('Category', 'Categoría'), style: shopText(12, weight: FontWeight.w600, color: ShopColors.muted)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (var i = 0; i < _categories.length; i++)
            ChoiceChip(
              label: Text(tr(_categories[i], _categoriesEs[i])),
              selected: _category == _categories[i],
              onSelected: (_) => setState(() => _category = _category == _categories[i] ? '' : _categories[i]),
              labelStyle: shopText(12.5, weight: FontWeight.w600, color: _category == _categories[i] ? Colors.white : ShopColors.ink),
              selectedColor: ShopColors.navy,
              backgroundColor: Colors.white,
              showCheckmark: false,
              side: BorderSide(color: _category == _categories[i] ? ShopColors.navy : ShopColors.line),
              shape: const StadiumBorder(),
            ),
        ]),
        const SizedBox(height: 18),
        Text(tr('Price', 'Precio'), style: shopText(12, weight: FontWeight.w600, color: ShopColors.muted)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: _priceField(_min, tr('Min', 'Mín'))),
          const SizedBox(width: 12),
          Expanded(child: _priceField(_max, tr('Max', 'Máx'))),
        ]),
        const SizedBox(height: 22),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () => Navigator.pop(context, ('', null, null)),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                side: const BorderSide(color: ShopColors.line),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(tr('Clear', 'Limpiar'), style: shopText(14, weight: FontWeight.w700)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ShopButton(
              label: tr('Show results', 'Ver resultados'),
              onTap: () {
                var lo = shopMinor(_min.text);
                var hi = shopMinor(_max.text);
                if (lo != null && hi != null && lo > hi) (lo, hi) = (hi, lo);
                Navigator.pop(context, (_category, lo, hi));
              },
            ),
          ),
        ]),
      ]),
    ),
  );

  Widget _priceField(TextEditingController c, String hint) => TextField(
    controller: c,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    style: shopText(14),
    decoration: InputDecoration(
      hintText: hint,
      prefixText: r'$ ',
      hintStyle: shopText(13.5, color: ShopColors.faint),
      filled: true,
      fillColor: ShopColors.page,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
    ),
  );
}
