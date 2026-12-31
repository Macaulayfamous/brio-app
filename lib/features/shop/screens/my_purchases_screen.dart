import 'package:flutter/material.dart';

import '../../../core/localization/app_locale.dart';
import '../models/shop_models.dart';
import '../services/shop_service.dart';
import '../widgets/shop_ui.dart';
import 'purchase_detail_screen.dart';

/// My purchases: ready for pickup first, then everything else.
class MyPurchasesScreen extends StatefulWidget {
  const MyPurchasesScreen({super.key});

  @override
  State<MyPurchasesScreen> createState() => _MyPurchasesScreenState();
}

class _MyPurchasesScreenState extends State<MyPurchasesScreen> {
  final _shop = ShopService.instance;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      await _shop.loadPurchases();
      if (mounted) setState(() => _failed = false);
    } catch (_) {
      if (mounted) setState(() => _failed = _shop.purchases.value == null);
    }
  }

  Future<void> _open(ShopOrder o) async {
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => PurchaseDetailScreen(initial: o)));
    _refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ShopColors.page,
    appBar: AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      foregroundColor: ShopColors.navy,
      elevation: 0,
      centerTitle: false,
      title: Text(tr('My purchases', 'Mis compras'), style: shopText(17, weight: FontWeight.w700)),
      bottom: const PreferredSize(preferredSize: Size.fromHeight(1), child: Divider(height: 1, color: ShopColors.line)),
    ),
    body: RefreshIndicator(
      color: ShopColors.navy,
      onRefresh: _refresh,
      child: ValueListenableBuilder<List<ShopOrder>?>(
        valueListenable: _shop.purchases,
        builder: (context, orders, _) {
          if (orders == null) {
            return _failed
                ? ListView(children: [
                    ShopEmpty(icon: Icons.wifi_off_rounded, title: tr("Couldn't load your purchases", 'No se cargaron tus compras'),
                        body: tr('Check your connection and try again.', 'Revisa tu conexión e inténtalo de nuevo.'),
                        action: tr('Try again', 'Reintentar'), onAction: _refresh),
                  ])
                : ListView(padding: const EdgeInsets.all(16), children: [for (var i = 0; i < 3; i++) const _RowSkeleton()]);
          }
          if (orders.isEmpty) {
            return ListView(children: [
              ShopEmpty(icon: Icons.shopping_bag_outlined, title: tr('No purchases yet', 'Aún no tienes compras'),
                  body: tr('What you buy in BRIMX Shop appears here with its pickup QR.', 'Lo que compres en BRIMX Shop aparece aquí con su QR de entrega.')),
            ]);
          }
          final ready = orders.where((o) => o.paid || o.pendingPayment).toList();
          final rest = orders.where((o) => !(o.paid || o.pendingPayment)).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
            children: [
              if (ready.isNotEmpty) ...[
                ShopSectionLabel(tr('To collect', 'Por recoger')),
                for (final o in ready) _OrderRow(order: o, onTap: () => _open(o)),
                const SizedBox(height: 14),
              ],
              if (rest.isNotEmpty) ...[
                ShopSectionLabel(tr('History', 'Historial')),
                for (final o in rest) _OrderRow(order: o, onTap: () => _open(o)),
              ],
            ],
          );
        },
      ),
    ),
  );
}

class _OrderRow extends StatelessWidget {
  const _OrderRow({required this.order, required this.onTap});
  final ShopOrder order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final i = order.first;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ShopCard(
        onTap: onTap,
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          SizedBox(width: 60, height: 60, child: ShopPhoto(i?.photo, radius: 13, iconSize: 20)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(i == null ? order.code : '${i.quantity > 1 ? '${i.quantity}× ' : ''}${i.title}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: shopText(13.5, weight: FontWeight.w600)),
            const SizedBox(height: 3),
            Text('${order.sellerName} | ${order.total}', maxLines: 1, overflow: TextOverflow.ellipsis, style: shopText(12, color: ShopColors.muted)),
            const SizedBox(height: 7),
            ShopStatusPill(order),
          ])),
          Icon(order.paid ? Icons.qr_code_2_rounded : Icons.chevron_right_rounded, color: order.paid ? ShopColors.navy : ShopColors.faint),
        ]),
      ),
    );
  }
}

class _RowSkeleton extends StatelessWidget {
  const _RowSkeleton();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(bottom: 10),
    child: ShopCard(
      padding: EdgeInsets.all(12),
      child: Row(children: [
        ShopSkeleton(width: 60, height: 60, radius: 13),
        SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ShopSkeleton(width: 150), SizedBox(height: 8), ShopSkeleton(width: 110, height: 11), SizedBox(height: 10), ShopSkeleton(width: 80, height: 18, radius: 10),
        ])),
      ]),
    ),
  );
}
