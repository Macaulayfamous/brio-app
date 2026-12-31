import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/services/viewer.dart';
import '../../home/brio_home_tabs.dart';
import '../models/shop_models.dart';
import '../services/shop_service.dart';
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
  List<ShopProduct>? _results; // search results (null = showing the feed)
  bool _failed = false;

  bool get _seller => const ['TRAINER', 'ORGANIZER'].contains(Viewer.role);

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
      if (_search.text.trim().isNotEmpty) await _runSearch(_search.text);
      if (mounted) setState(() => _failed = false);
    } catch (_) {
      if (mounted) setState(() => _failed = _shop.feed.value == null);
    }
  }

  void _onSearch(String text) {
    _debounce?.cancel();
    if (text.trim().isEmpty) {
      setState(() => _results = null);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () => _runSearch(text));
  }

  Future<void> _runSearch(String text) async {
    try {
      final r = await _shop.loadFeed(query: text);
      if (mounted && _search.text.trim() == text.trim()) setState(() => _results = r);
    } catch (_) {}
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
                            body: tr('Try another product or seller name.', 'Prueba con otro producto o vendedor.'),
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
          child: Opacity(opacity: p.soldOut ? .55 : 1, child: ShopPhoto(p.cover, radius: 16)),
        ),
        const SizedBox(height: 10),
        Text(p.title, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: shopText(13.5, weight: FontWeight.w600, height: 1.3)),
        const SizedBox(height: 3),
        Text(p.seller.name, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: shopText(11.5, color: ShopColors.muted)),
        const Spacer(),
        Row(children: [
          Text(p.price, maxLines: 1, style: shopText(15, weight: FontWeight.w800, color: ShopColors.navy)),
          const SizedBox(width: 6),
          if (p.soldOut)
            Text(tr('| Sold out', '| Agotado'), style: shopText(11.5, weight: FontWeight.w600, color: ShopColors.faint))
          else if (low)
            Text(tr('| ${p.available} left', '| Quedan ${p.available}'), style: shopText(11.5, weight: FontWeight.w600, color: ShopColors.goldDeep)),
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
