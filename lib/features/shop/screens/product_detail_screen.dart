import 'dart:math';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../../core/network/api_client.dart';
import '../models/shop_models.dart';
import '../services/shop_service.dart';
import '../widgets/shop_ui.dart';
import 'purchase_detail_screen.dart';

/// RF-108 / RF-022: product, seller, pickup and the total before paying.
/// Buyers never see commission, processing or seller costs (RF-075).
class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({super.key, required this.initial});
  final ShopProduct initial;

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  late ShopProduct _p = widget.initial;
  int _qty = 1;
  int _photo = 0;
  bool _paying = false;
  bool _gone = false;
  String? _attemptKey;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final p = await ShopService.instance.product(_p.productId);
      if (!mounted) return;
      setState(() {
        _p = p;
        _qty = _qty.clamp(1, max(1, min(20, p.available)));
      });
    } catch (_) {
      // Removed or no longer public: block checkout even from a stale link (RF-109).
      if (mounted) setState(() => _gone = true);
    }
  }

  String _newKey() {
    final r = Random.secure();
    return '${DateTime.now().microsecondsSinceEpoch}-${List.generate(12, (_) => r.nextInt(16).toRadixString(16)).join()}';
  }

  Future<void> _pay() async {
    setState(() => _paying = true);
    _attemptKey ??= _newKey();
    try {
      final order = await ShopService.instance.checkout(
        productId: _p.productId,
        quantity: _qty,
        idempotencyKey: _attemptKey!,
        expectedUnitPriceMinor: _p.finalPriceMinor,
      );
      _attemptKey = null; // next tap is a new purchase
      if (!mounted) return;
      if (order.checkoutUrl != null) {
        await launchUrl(Uri.parse(order.checkoutUrl!), mode: LaunchMode.inAppBrowserView);
      }
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => PurchaseDetailScreen(initial: order, justBought: true)));
    } catch (e) {
      // RF-066: a promotion started or ended since the buyer looked. Show the new
      // price and let them confirm again with a fresh attempt.
      final changed = e is ApiException && e.responseBody?['code'] == 'PRICE_CHANGED';
      if (changed) _attemptKey = null;
      if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
      _refresh();
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  /// "Save $50 · Ends Sun 5 Jan" (savings and validity, RF-059).
  String _promoLine(ShopPromo promo) {
    final save = shopMoney(promo.savingsMinor * _qty, _p.currency);
    final end = promo.endsAt;
    if (end == null) return tr('Save $save', 'Ahorras $save');
    final today = DateUtils.isSameDay(end.subtract(const Duration(seconds: 1)), DateTime.now());
    final when = today
        ? tr('Today only', 'Solo hoy')
        : tr('Ends ${MaterialLocalizations.of(context).formatShortMonthDay(end)}',
            'Termina ${MaterialLocalizations.of(context).formatShortMonthDay(end)}');
    return '${tr('Save', 'Ahorras')} $save · $when';
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final maxQty = max(1, min(20, p.available));
    final canBuy = !_gone && p.purchasable && !p.soldOut;
    final photos = p.photos.isEmpty ? <String?>[null] : p.photos;
    final width = MediaQuery.sizeOf(context).width;
    return Scaffold(
      backgroundColor: ShopColors.page,
      body: CustomScrollView(slivers: [
        SliverAppBar(
          pinned: true,
          expandedHeight: min(width, 460),
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          foregroundColor: ShopColors.navy,
          leading: Padding(
            padding: const EdgeInsets.all(8),
            child: CircleAvatar(
              backgroundColor: Colors.white,
              child: IconButton(icon: const Icon(Icons.arrow_back_rounded, color: ShopColors.navy, size: 20), onPressed: () => Navigator.pop(context)),
            ),
          ),
          flexibleSpace: FlexibleSpaceBar(
            background: Stack(fit: StackFit.expand, children: [
              PageView.builder(
                itemCount: photos.length,
                onPageChanged: (i) => setState(() => _photo = i),
                itemBuilder: (_, i) => ShopPhoto(photos[i], radius: 0, iconSize: 48),
              ),
              if (photos.length > 1)
                Positioned(
                  bottom: 14, left: 0, right: 0,
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (var i = 0; i < photos.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == _photo ? 18 : 6, height: 6,
                        decoration: BoxDecoration(color: i == _photo ? ShopColors.gold : Colors.white.withValues(alpha: .8), borderRadius: BorderRadius.circular(4)),
                      ),
                  ]),
                ),
            ]),
          ),
        ),
        SliverToBoxAdapter(
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (p.category.isNotEmpty) ...[
                Text(p.category.toUpperCase(), style: shopText(11, weight: FontWeight.w700, color: ShopColors.goldDeep, spacing: 1.2)),
                const SizedBox(height: 6),
              ],
              Text(p.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: shopText(21, weight: FontWeight.w700, height: 1.25)),
              const SizedBox(height: 10),
              if (p.onPromo) ...[
                Row(children: [
                  ShopBadge(p.promo!.label, gold: p.promo!.isOffer),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _promoLine(p.promo!),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: shopText(12, weight: FontWeight.w600, color: ShopColors.goldDeep),
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
              ],
              Row(children: [
                Text(shopMoney(p.finalPriceMinor, p.currency, showCode: true), style: shopText(20, weight: FontWeight.w800, color: ShopColors.navy)),
                if (p.onPromo) ...[
                  const SizedBox(width: 8),
                  Text(shopMoney(p.priceMinor, p.currency),
                      style: shopText(13, color: ShopColors.faint).copyWith(decoration: TextDecoration.lineThrough)),
                ],
                const Spacer(),
                Text(
                  _gone ? tr('Unavailable', 'No disponible') : p.soldOut ? tr('Sold out', 'Agotado') : tr('${p.available} available', '${p.available} disponibles'),
                  style: shopText(12, weight: FontWeight.w600, color: p.soldOut || _gone ? AppColors.error : AppColors.success),
                ),
              ]),
              if (p.description.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(p.description, style: shopText(13.5, color: ShopColors.muted, height: 1.55)),
              ],
            ]),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          sliver: SliverList.list(children: [
            ShopCard(
              child: Row(children: [
                Container(
                  width: 44, height: 44,
                  decoration: BoxDecoration(color: ShopColors.navy, borderRadius: BorderRadius.circular(13)),
                  alignment: Alignment.center,
                  child: Text(p.seller.name.isEmpty ? 'B' : p.seller.name[0].toUpperCase(), style: shopText(17, weight: FontWeight.w800, color: ShopColors.gold)),
                ),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.seller.name, style: shopText(14, weight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(tr('Seller on BRIMX Shop', 'Vendedor en BRIMX Shop'), style: shopText(11.5, color: ShopColors.muted)),
                ])),
                const Icon(Icons.verified_rounded, color: ShopColors.blue, size: 20),
              ]),
            ),
            const SizedBox(height: 10),
            ShopCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.storefront_outlined, size: 18, color: ShopColors.navy),
                  const SizedBox(width: 8),
                  Text(tr('Pickup in person', 'Recoge en persona'), style: shopText(13.5, weight: FontWeight.w700)),
                ]),
                const SizedBox(height: 8),
                Text(p.seller.pickupLocation, style: shopText(13, color: ShopColors.ink, height: 1.45)),
                if (p.seller.pickupInstructions.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(p.seller.pickupInstructions, style: shopText(12, color: ShopColors.muted, height: 1.45)),
                ],
                const SizedBox(height: 10),
                Text(tr('After paying you get a pickup QR. The seller scans it when they hand you the order.',
                    'Al pagar recibes un QR de entrega. El vendedor lo escanea al entregarte el pedido.'),
                    style: shopText(11.5, color: ShopColors.faint, height: 1.45)),
              ]),
            ),
          ]),
        ),
      ]),
      bottomNavigationBar: Container(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.paddingOf(context).bottom),
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: ShopColors.line))),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (canBuy)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(children: [
                Text(tr('Quantity', 'Cantidad'), style: shopText(13, weight: FontWeight.w600, color: ShopColors.muted)),
                const Spacer(),
                _Stepper(value: _qty, max: maxQty, onChanged: (v) => setState(() => _qty = v)),
              ]),
            ),
          ShopButton(
            label: canBuy
                ? tr('Pay ${shopMoney(p.finalPriceMinor * _qty, p.currency)}', 'Pagar ${shopMoney(p.finalPriceMinor * _qty, p.currency)}')
                : _gone ? tr('No longer available', 'Ya no disponible') : tr('Sold out', 'Agotado'),
            icon: canBuy ? Icons.lock_outline_rounded : null,
            busy: _paying,
            onTap: canBuy ? _pay : null,
          ),
          const SizedBox(height: 8),
          Text(tr('Card payment, secured by Stripe. No extra fees.', 'Pago con tarjeta, protegido por Stripe. Sin cargos extra.'),
              style: shopText(11, color: ShopColors.faint)),
        ]),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.value, required this.max, required this.onChanged});
  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, bool enabled, VoidCallback onTap) => InkResponse(
      onTap: enabled ? onTap : null,
      radius: 20,
      child: Container(
        width: 34, height: 34,
        decoration: BoxDecoration(border: Border.all(color: ShopColors.line), borderRadius: BorderRadius.circular(11)),
        child: Icon(icon, size: 18, color: enabled ? ShopColors.navy : ShopColors.faint),
      ),
    );
    return Row(children: [
      btn(Icons.remove_rounded, value > 1, () => onChanged(value - 1)),
      SizedBox(width: 40, child: Text('$value', textAlign: TextAlign.center, style: shopText(15, weight: FontWeight.w700))),
      btn(Icons.add_rounded, value < max, () => onChanged(value + 1)),
    ]);
  }
}
