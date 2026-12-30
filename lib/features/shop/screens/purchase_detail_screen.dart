import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../models/shop_models.dart';
import '../services/shop_service.dart';
import '../widgets/shop_ui.dart';

/// One purchase for the buyer: finish payment, pickup QR, completed or
/// refunded. Only commercial information, never seller fees (RF-075).
class PurchaseDetailScreen extends StatefulWidget {
  const PurchaseDetailScreen({super.key, required this.initial, this.justBought = false});
  final ShopOrder initial;
  final bool justBought;

  @override
  State<PurchaseDetailScreen> createState() => _PurchaseDetailScreenState();
}

class _PurchaseDetailScreenState extends State<PurchaseDetailScreen> with WidgetsBindingObserver {
  late ShopOrder _o = widget.initial;
  Timer? _poll;
  bool _cancelling = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
    _startPolling();
  }

  @override
  void dispose() {
    _poll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
      _startPolling();
    } else if (state == AppLifecycleState.paused) {
      _poll?.cancel();
    }
  }

  // While waiting for the card payment (or a refund), check quietly every few seconds.
  void _startPolling() {
    _poll?.cancel();
    if (!(_o.pendingPayment || _o.refundPending || (_o.paid && widget.justBought))) return;
    _poll = Timer.periodic(const Duration(seconds: 3), (_) => _refresh());
  }

  Future<void> _refresh() async {
    try {
      final o = await ShopService.instance.order(_o.orderId);
      if (!mounted) return;
      final becamePaid = _o.pendingPayment && o.paid;
      setState(() => _o = o);
      if (becamePaid) {
        AppSnackbar.success(context, message: tr('Payment confirmed. Your pickup QR is ready.', 'Pago confirmado. Tu QR de entrega está listo.'));
        ShopService.instance.loadPurchases().catchError((_) => const <ShopOrder>[]);
      }
      if (!(o.pendingPayment || o.refundPending)) _poll?.cancel();
    } catch (_) {}
  }

  Future<void> _openPayment() async {
    final url = _o.checkoutUrl;
    if (url != null) await launchUrl(Uri.parse(url), mode: LaunchMode.inAppBrowserView);
  }

  Future<void> _cancel() async {
    setState(() => _cancelling = true);
    try {
      final o = await ShopService.instance.cancel(_o.orderId);
      if (mounted) setState(() => _o = o);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = _o;
    return Scaffold(
      backgroundColor: ShopColors.page,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: ShopColors.navy,
        elevation: 0,
        centerTitle: false,
        title: Text(o.code.isEmpty ? tr('Purchase', 'Compra') : o.code, style: shopText(17, weight: FontWeight.w700)),
        bottom: const PreferredSize(preferredSize: Size.fromHeight(1), child: Divider(height: 1, color: ShopColors.line)),
      ),
      body: RefreshIndicator(
        color: ShopColors.navy,
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            _hero(o),
            const SizedBox(height: 14),
            ShopCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final i in o.items)
                  Row(children: [
                    SizedBox(width: 56, height: 56, child: ShopPhoto(i.photo, radius: 12, iconSize: 20)),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(i.title, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: shopText(13.5, weight: FontWeight.w600)),
                      const SizedBox(height: 3),
                      Text('${i.quantity} × ${shopMoney(i.unitPriceMinor, o.currency)}', style: shopText(12, color: ShopColors.muted)),
                    ])),
                  ]),
                const Divider(height: 24, color: ShopColors.line),
                ShopRow(tr('Total paid', 'Total pagado'), shopMoney(o.totalMinor, o.currency, showCode: true), strong: true),
                ShopRow(tr('Shop', 'Tienda'), o.sellerName),
                ShopRow(tr('Order', 'Pedido'), o.code),
                if (o.createdAt != null) ShopRow(tr('Date', 'Fecha'), shopDate(o.paidAt ?? o.createdAt)),
                ShopRow(tr('Payment', 'Pago'), tr('Card', 'Tarjeta')),
              ]),
            ),
            if (o.pickupLocation.isNotEmpty && !o.closed) ...[
              const SizedBox(height: 10),
              ShopCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Icon(Icons.place_outlined, size: 18, color: ShopColors.navy),
                    const SizedBox(width: 8),
                    Text(tr('Pickup location', 'Lugar de entrega'), style: shopText(13.5, weight: FontWeight.w700)),
                  ]),
                  const SizedBox(height: 8),
                  Text(o.pickupLocation, style: shopText(13, height: 1.45)),
                  if (o.pickupInstructions.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(o.pickupInstructions, style: shopText(12, color: ShopColors.muted, height: 1.45)),
                  ],
                ]),
              ),
            ],
            const SizedBox(height: 14),
            Text(tr('A receipt was sent to your email.', 'Te enviamos el recibo a tu correo.'),
                textAlign: TextAlign.center, style: shopText(11.5, color: ShopColors.faint)),
          ],
        ),
      ),
    );
  }

  Widget _hero(ShopOrder o) {
    if (o.paid && o.pickupQr != null) {
      return Container(
        decoration: BoxDecoration(color: ShopColors.navy, borderRadius: BorderRadius.circular(22)),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          const Positioned.fill(child: CustomPaint(painter: ShopLineArt())),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
            child: Column(children: [
              Text(tr('Your pickup QR', 'Tu QR de entrega'), style: shopText(16, weight: FontWeight.w700, color: Colors.white)),
              const SizedBox(height: 4),
              Text(tr('Show it to the seller when you collect your order', 'Muéstralo al vendedor al recoger tu pedido'),
                  textAlign: TextAlign.center, style: shopText(12, color: Colors.white.withValues(alpha: .75))),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
                child: QrImageView(
                  data: o.pickupQr!,
                  size: 210,
                  padding: EdgeInsets.zero,
                  eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: ShopColors.navy),
                  dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: ShopColors.navy),
                ),
              ),
              const SizedBox(height: 14),
              Text(o.code, style: shopText(20, weight: FontWeight.w800, color: ShopColors.gold, spacing: 2)),
            ]),
          ),
        ]),
      );
    }
    final (IconData icon, Color fg, Color bg, String title, String body) = switch (o.status) {
      'PENDING_PAYMENT' => (Icons.credit_card_rounded, ShopColors.blue, ShopColors.blueSoft,
          tr('Finish your payment', 'Termina tu pago'),
          tr('We are holding your items for a few minutes. Complete the card payment to get your pickup QR.',
              'Apartamos tus artículos unos minutos. Completa el pago con tarjeta para recibir tu QR de entrega.')),
      'DELIVERED' => (Icons.check_circle_rounded, AppColors.success, AppColors.successSoft,
          tr('Completed', 'Completado'),
          tr('Collected ${shopDate(o.deliveredAt)}. Enjoy it!', 'Entregado ${shopDate(o.deliveredAt)}. ¡Disfrútalo!')),
      'REFUND_PENDING' => (Icons.hourglass_top_rounded, ShopColors.blue, ShopColors.blueSoft,
          tr('Refund in progress', 'Reembolso en curso'),
          tr('The seller started a refund to your card.', 'El vendedor inició un reembolso a tu tarjeta.')),
      'REFUNDED' => (Icons.undo_rounded, AppColors.error, AppColors.errorSoft,
          tr('Refunded', 'Reembolsado'),
          tr('${shopMoney(o.totalMinor, o.currency)} was sent back to your card. Banks usually show it within 5–10 business days.',
              '${shopMoney(o.totalMinor, o.currency)} regresó a tu tarjeta. Los bancos suelen reflejarlo en 5 a 10 días hábiles.')),
      _ => (Icons.do_not_disturb_on_outlined, ShopColors.muted, ShopColors.soft,
          tr('Payment not completed', 'Pago no completado'),
          tr('No charge was made and the items went back to the shop.', 'No se hizo ningún cargo y los artículos regresaron a la tienda.')),
    };
    return ShopCard(
      padding: const EdgeInsets.all(20),
      child: Column(children: [
        Container(width: 56, height: 56, decoration: BoxDecoration(color: bg, shape: BoxShape.circle), child: Icon(icon, color: fg, size: 28)),
        const SizedBox(height: 14),
        Text(title, style: shopText(17, weight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text(body, textAlign: TextAlign.center, style: shopText(13, color: ShopColors.muted, height: 1.5)),
        if (o.pendingPayment) ...[
          const SizedBox(height: 18),
          ShopButton(label: tr('Open card payment', 'Abrir pago con tarjeta'), icon: Icons.lock_outline_rounded, onTap: _openPayment),
          const SizedBox(height: 6),
          TextButton(
            onPressed: _cancelling ? null : _cancel,
            child: Text(_cancelling ? tr('Cancelling…', 'Cancelando…') : tr('Cancel this order', 'Cancelar este pedido'),
                style: shopText(13, weight: FontWeight.w600, color: ShopColors.muted)),
          ),
        ],
      ]),
    );
  }
}
