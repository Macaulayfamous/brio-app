import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../models/shop_models.dart';
import '../services/shop_service.dart';
import '../widgets/shop_ui.dart';
import 'brio_scan_screen.dart';
import 'product_editor_screen.dart';
import 'promotions_screen.dart';
import 'reports_screen.dart';
import 'affiliates_screen.dart';
import 'sale_detail_screen.dart';
import 'shop_setup_screen.dart';

/// Seller administration (RF-002 – RF-004, RF-017, RF-026): set-up steps,
/// own products, own sales with the private money breakdown, BRIO Scan.
class SellerHubScreen extends StatefulWidget {
  const SellerHubScreen({super.key});

  @override
  State<SellerHubScreen> createState() => _SellerHubScreenState();
}

class _SellerHubScreenState extends State<SellerHubScreen> with WidgetsBindingObserver {
  final _shop = ShopService.instance;
  int _tab = 0;
  bool _linking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back from Stripe onboarding: payout status may have changed.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _quiet(_shop.loadMyShop());
  }

  static Future<void> _quiet(Future<Object?> f) async {
    try {
      await f;
    } catch (_) {}
  }

  Future<void> _refresh() => Future.wait([
    _quiet(_shop.loadMyShop()),
    _quiet(_shop.loadMyProducts()),
    _quiet(_shop.loadSales()),
  ]);

  Future<void> _payouts() async {
    setState(() => _linking = true);
    try {
      final url = await _shop.payoutsLink();
      await launchUrl(Uri.parse(url), mode: LaunchMode.inAppBrowserView);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
    } finally {
      if (mounted) setState(() => _linking = false);
    }
  }

  Future<void> _push(Widget screen) async {
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => screen));
    _refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ShopColors.page,
    body: ValueListenableBuilder<MyShop?>(
      valueListenable: _shop.myShop,
      builder: (context, shop, _) => RefreshIndicator(
        color: ShopColors.navy,
        onRefresh: _refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _Header(shop: shop)),
            if (shop != null && !shop.canSell)
              SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 0), child: _setup(shop))),
            if (shop?.canSell == true || (_shop.sales.value?.isNotEmpty ?? false))
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: ShopButton(
                    label: tr('Scan pickup QR', 'Escanear QR de entrega'),
                    icon: Icons.qr_code_scanner_rounded,
                    gold: true,
                    onTap: () => _push(const BrioScanScreen()),
                  ),
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
                child: _Segment(
                  index: _tab,
                  labels: [tr('Products', 'Productos'), tr('Sales', 'Ventas')],
                  onChanged: (i) => setState(() => _tab = i),
                ),
              ),
            ),
            if (_tab == 0) ..._products(shop) else ..._sales(),
            const SliverToBoxAdapter(child: SizedBox(height: 40)),
          ],
        ),
      ),
    ),
  );

  Widget _setup(MyShop shop) {
    if (!shop.roleAllowed) {
      // RF-067: boxers sell only when their gym or trainer switches it on.
      if (shop.role == 'BOXER') {
        return ShopCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('Sell with your gym', 'Vende con tu gimnasio'), style: shopText(16, weight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              tr('Your gym or trainer can let you open your own shop in BRIMX Shop. Ask them here.',
                  'Tu gimnasio o entrenador puede permitirte abrir tu propia tienda en BRIMX Shop. Pídeselo aquí.'),
              style: shopText(12.5, color: ShopColors.muted, height: 1.45),
            ),
            const SizedBox(height: 12),
            ShopButton(
              label: tr('Ask my gym to let me sell', 'Pedir a mi gimnasio vender'),
              icon: Icons.storefront_outlined,
              onTap: () async {
                try {
                  await _shop.requestToSell();
                  if (mounted) AppSnackbar.success(context, message: tr('Request sent to your gym.', 'Solicitud enviada a tu gimnasio.'));
                } catch (e) {
                  if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
                }
              },
            ),
          ]),
        );
      }
      return ShopCard(
        child: Text(tr('Selling in BRIMX Shop is for gyms, trainers and promoters.', 'Vender en BRIMX Shop es para gimnasios, entrenadores y promotores.'),
            style: shopText(13, color: ShopColors.muted, height: 1.45)),
      );
    }
    return ShopCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('Open your shop', 'Abre tu tienda'), style: shopText(16, weight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(tr('Three steps and your products go live in BRIMX Shop.', 'Tres pasos y tus productos aparecen en BRIMX Shop.'),
            style: shopText(12.5, color: ShopColors.muted)),
        const SizedBox(height: 12),
        _Step(
          n: 1, done: shop.licensed,
          title: tr('BRIMX Shop licence', 'Licencia BRIMX Shop'),
          body: shop.licensed
              ? tr('Active', 'Activa')
              : tr('BRIMX activates your licence. Contact the BRIMX team to turn it on.', 'BRIMX activa tu licencia. Contacta al equipo BRIMX para activarla.'),
        ),
        _Step(
          n: 2, done: shop.hasShop && shop.pickupReady,
          title: tr('Shop details and pickup place', 'Datos de la tienda y lugar de entrega'),
          body: shop.hasShop ? shop.shopName : tr('Name, pickup address and instructions', 'Nombre, dirección de entrega e instrucciones'),
          action: shop.hasShop ? tr('Edit', 'Editar') : tr('Add', 'Agregar'),
          onAction: () => _push(ShopSetupScreen(initial: shop)),
        ),
        _Step(
          n: 3, done: shop.payoutsReady,
          title: tr('Get paid by card', 'Cobra con tarjeta'),
          body: shop.payoutsReady
              ? tr('Payouts ready with Stripe', 'Pagos listos con Stripe')
              : tr('Verify your details with Stripe so card payments reach your bank account.',
                  'Verifica tus datos con Stripe para que los pagos con tarjeta lleguen a tu cuenta.'),
          action: shop.payoutsReady ? null : (shop.payoutsStarted ? tr('Continue', 'Continuar') : tr('Start', 'Iniciar')),
          busy: _linking,
          onAction: shop.licensed && shop.hasShop ? _payouts : null,
          last: true,
        ),
      ]),
    );
  }

  List<Widget> _products(MyShop? shop) {
    final canAdd = shop?.licensed == true && shop?.hasShop == true;
    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverToBoxAdapter(
          child: ShopButton(
            label: tr('Add product', 'Agregar producto'),
            icon: Icons.add_rounded,
            outline: true,
            onTap: canAdd ? () => _push(ProductEditorScreen(currency: shop!.currency, note: shop.note)) : null,
          ),
        ),
      ),
      if (canAdd) ...[
        // RF-060: promotions are for gyms, trainers and promoters, not affiliate boxers.
        if (shop?.role != 'BOXER') ...[
        const SliverToBoxAdapter(child: SizedBox(height: 10)),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverToBoxAdapter(
            child: ShopButton(label: tr('Promotions', 'Promociones'), icon: Icons.local_offer_outlined, outline: true, onTap: () => _push(const PromotionsScreen())),
          ),
        ),
        ],
        // RF-068: gyms and trainers let their boxers sell.
        if (shop?.role == 'TRAINER') ...[
        const SliverToBoxAdapter(child: SizedBox(height: 10)),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverToBoxAdapter(
            child: ShopButton(label: tr('Affiliate shops', 'Tiendas afiliadas'), icon: Icons.groups_outlined, outline: true, onTap: () => _push(const AffiliatesScreen())),
          ),
        ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 10)),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverToBoxAdapter(
            child: ShopButton(label: tr('Reports', 'Reportes'), icon: Icons.insights_outlined, outline: true, onTap: () => _push(ReportsScreen(currency: shop!.currency))),
          ),
        ),
      ],
      const SliverToBoxAdapter(child: SizedBox(height: 12)),
      ValueListenableBuilder<List<ShopProduct>?>(
        valueListenable: _shop.myProducts,
        builder: (context, list, _) {
          if (list == null) return SliverList.list(children: [for (var i = 0; i < 3; i++) const _RowSkeleton()]);
          if (list.isEmpty) {
            return SliverToBoxAdapter(
              child: ShopEmpty(icon: Icons.inventory_2_outlined, title: tr('No products yet', 'Aún no hay productos'),
                  body: tr('Add your first product with a clear photo, price and stock.', 'Agrega tu primer producto con una foto clara, precio e inventario.')),
            );
          }
          return SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList.separated(
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) => _ProductRow(
                product: list[i],
                onTap: () => _push(ProductEditorScreen(existing: list[i], currency: list[i].currency, note: shop?.note ?? '')),
              ),
            ),
          );
        },
      ),
    ];
  }

  List<Widget> _sales() => [
    ValueListenableBuilder<List<SalesTotals>>(
      valueListenable: _shop.totals,
      builder: (context, totals, _) => SliverList.list(children: [
        for (final t in totals)
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: _TotalsCard(t: t)),
      ]),
    ),
    ValueListenableBuilder<List<ShopOrder>?>(
      valueListenable: _shop.sales,
      builder: (context, list, _) {
        if (list == null) return SliverList.list(children: [for (var i = 0; i < 3; i++) const _RowSkeleton()]);
        if (list.isEmpty) {
          return SliverToBoxAdapter(
            child: ShopEmpty(icon: Icons.point_of_sale_outlined, title: tr('No sales yet', 'Aún no hay ventas'),
                body: tr('Paid orders appear here. Scan the buyer’s QR when you hand over the order.', 'Los pedidos pagados aparecen aquí. Escanea el QR del comprador al entregar.')),
          );
        }
        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.separated(
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) => _SaleRow(order: list[i], onTap: () => _push(SaleDetailScreen(initial: list[i]))),
          ),
        );
      },
    ),
  ];
}

class _Header extends StatelessWidget {
  const _Header({required this.shop});
  final MyShop? shop;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      color: ShopColors.navy,
      child: Stack(children: [
        const Positioned.fill(child: CustomPaint(painter: ShopLineArt())),
        Padding(
          padding: EdgeInsets.fromLTRB(8, top + 4, 20, 22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            IconButton(icon: const Icon(Icons.arrow_back_rounded, color: Colors.white), onPressed: () => Navigator.pop(context)),
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('MY BRIMX SHOP', 'MI BRIMX SHOP'), style: shopText(11, weight: FontWeight.w700, color: ShopColors.gold, spacing: 1.4)),
                const SizedBox(height: 6),
                Text(
                  (shop?.shopName ?? '').isEmpty ? tr('Your shop', 'Tu tienda') : shop!.shopName,
                  style: shopText(24, weight: FontWeight.w800, color: Colors.white),
                ),
                const SizedBox(height: 6),
                Row(children: [
                  Container(
                    width: 8, height: 8,
                    decoration: BoxDecoration(color: shop?.canSell == true ? const Color(0xFF3DDC97) : ShopColors.gold, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    shop == null ? ' ' : shop!.canSell ? tr('Live in BRIMX Shop', 'Visible en BRIMX Shop') : tr('Not live yet', 'Aún no visible'),
                    style: shopText(12.5, weight: FontWeight.w600, color: Colors.white.withValues(alpha: .85)),
                  ),
                ]),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.n, required this.done, required this.title, required this.body, this.action, this.onAction, this.busy = false, this.last = false});
  final int n;
  final bool done;
  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;
  final bool busy;
  final bool last;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 12),
    decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: ShopColors.line))),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        width: 28, height: 28,
        decoration: BoxDecoration(color: done ? AppColors.success : ShopColors.blueSoft, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: done
            ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
            : Text('$n', style: shopText(12, weight: FontWeight.w800, color: ShopColors.blue)),
      ),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: shopText(13.5, weight: FontWeight.w700)),
        const SizedBox(height: 3),
        Text(body, style: shopText(12, color: ShopColors.muted, height: 1.4)),
      ])),
      if (action != null) ...[
        const SizedBox(width: 8),
        busy
            ? const Padding(padding: EdgeInsets.all(8), child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: ShopColors.navy)))
            : TextButton(
                onPressed: onAction,
                child: Text(action!, style: shopText(13, weight: FontWeight.w700, color: onAction == null ? ShopColors.faint : ShopColors.blue)),
              ),
      ],
    ]),
  );
}

class _Segment extends StatelessWidget {
  const _Segment({required this.index, required this.labels, required this.onChanged});
  final int index;
  final List<String> labels;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    height: 44,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(color: const Color(0xFFE9EDF5), borderRadius: BorderRadius.circular(14)),
    child: Row(children: [
      for (var i = 0; i < labels.length; i++)
        Expanded(
          child: GestureDetector(
            onTap: () => onChanged(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: i == index ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(11)),
              child: Text(labels[i], style: shopText(13, weight: FontWeight.w700, color: i == index ? ShopColors.navy : ShopColors.muted)),
            ),
          ),
        ),
    ]),
  );
}

class _ProductRow extends StatelessWidget {
  const _ProductRow({required this.product, required this.onTap});
  final ShopProduct product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final (String label, Color fg, Color bg) = p.isHidden
        ? (tr('Hidden', 'Oculto'), ShopColors.muted, ShopColors.soft)
        : !p.isPublic
            ? (tr('Private', 'Privado'), ShopColors.muted, ShopColors.soft)
            : p.listed
                ? (tr('Live', 'Visible'), AppColors.success, AppColors.successSoft)
                : (tr('Not live yet', 'Aún no visible'), ShopColors.goldDeep, ShopColors.goldSoft);
    return ShopCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(children: [
        SizedBox(width: 60, height: 60, child: ShopPhoto(p.cover, radius: 13, iconSize: 20)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: shopText(13.5, weight: FontWeight.w600)),
          const SizedBox(height: 3),
          Text(
            '${p.price} | ${p.stock - p.reserved <= 0 ? tr('Sold out', 'Agotado') : tr('${p.stock} in stock', '${p.stock} en inventario')} | ${tr('${p.soldUnits} sold', '${p.soldUnits} vendidos')}',
            maxLines: 1, overflow: TextOverflow.ellipsis, style: shopText(11.5, color: ShopColors.muted),
          ),
          const SizedBox(height: 7),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: ShapeDecoration(color: bg, shape: const StadiumBorder()),
            child: Text(label, style: shopText(10.5, weight: FontWeight.w700, color: fg)),
          ),
        ])),
        const Icon(Icons.chevron_right_rounded, color: ShopColors.faint),
      ]),
    );
  }
}

class _SaleRow extends StatelessWidget {
  const _SaleRow({required this.order, required this.onTap});
  final ShopOrder order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final i = order.first;
    return ShopCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(children: [
        SizedBox(width: 52, height: 52, child: ShopPhoto(i?.photo, radius: 12, iconSize: 18)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${order.quantity}× ${i?.title ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: shopText(13.5, weight: FontWeight.w600)),
          const SizedBox(height: 3),
          Text('${order.buyerName} | ${order.code} | ${shopDate(order.paidAt ?? order.createdAt)}',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: shopText(11.5, color: ShopColors.muted)),
          const SizedBox(height: 7),
          ShopStatusPill(order),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(order.total, style: shopText(13.5, weight: FontWeight.w800, color: ShopColors.navy)),
          if (order.breakdown != null && !order.refunded) ...[
            const SizedBox(height: 3),
            Text(tr('You get ${shopMoney(order.breakdown!.proceedsMinor, order.currency)}', 'Recibes ${shopMoney(order.breakdown!.proceedsMinor, order.currency)}'),
                style: shopText(10.5, weight: FontWeight.w600, color: AppColors.success)),
          ],
        ]),
      ]),
    );
  }
}

class _TotalsCard extends StatelessWidget {
  const _TotalsCard({required this.t});
  final SalesTotals t;

  @override
  Widget build(BuildContext context) {
    String m(int v) => shopMoney(v, t.currency);
    Widget stat(String label, String value, {Color color = ShopColors.ink}) => Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: shopText(11, color: ShopColors.muted)),
        const SizedBox(height: 4),
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: shopText(16, weight: FontWeight.w800, color: color))),
      ]),
    );
    return ShopCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(tr('Sales summary · ${t.currency}', 'Resumen de ventas · ${t.currency}'), style: shopText(12, weight: FontWeight.w700, color: ShopColors.muted)),
          const Spacer(),
          const Icon(Icons.lock_outline_rounded, size: 14, color: ShopColors.goldDeep),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          stat(tr('Sold', 'Vendido'), m(t.grossMinor)),
          stat(tr('Your proceeds', 'Tus ingresos'), m(t.proceedsMinor), color: AppColors.success),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          stat(tr('Orders · units', 'Pedidos · unidades'), '${t.orders} · ${t.units}'),
          stat(tr('To deliver', 'Por entregar'), '${t.toDeliver}', color: t.toDeliver > 0 ? ShopColors.goldDeep : ShopColors.ink),
        ]),
        const Divider(height: 22, color: ShopColors.line),
        ShopRow(tr('BRIMX commission + card fee + VAT', 'Comisión BRIMX + cargo por tarjeta + IVA'),
            m(t.commissionMinor + t.processingMinor + t.vatMinor), minus: true),
        if (t.refundedMinor > 0) ShopRow(tr('Refunded (not counted)', 'Reembolsado (no contado)'), m(t.refundedMinor), valueColor: ShopColors.faint),
      ]),
    );
  }
}

class _RowSkeleton extends StatelessWidget {
  const _RowSkeleton();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.fromLTRB(16, 0, 16, 10),
    child: ShopCard(
      padding: EdgeInsets.all(12),
      child: Row(children: [
        ShopSkeleton(width: 60, height: 60, radius: 13),
        SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ShopSkeleton(width: 150), SizedBox(height: 8), ShopSkeleton(width: 110, height: 11), SizedBox(height: 10), ShopSkeleton(width: 70, height: 18, radius: 10),
        ])),
      ]),
    ),
  );
}
