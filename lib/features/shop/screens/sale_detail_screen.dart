import 'package:flutter/material.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../models/shop_models.dart';
import '../services/shop_service.dart';
import '../widgets/shop_fields.dart';
import '../widgets/shop_ui.dart';

/// One sale for the seller (RF-026): what was sold, the private breakdown,
/// delivery record and refunds (RF-031 – RF-034).
class SaleDetailScreen extends StatefulWidget {
  const SaleDetailScreen({super.key, required this.initial});
  final ShopOrder initial;

  @override
  State<SaleDetailScreen> createState() => _SaleDetailScreenState();
}

class _SaleDetailScreenState extends State<SaleDetailScreen> {
  late ShopOrder _o = widget.initial;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final o = await ShopService.instance.order(_o.orderId);
      if (mounted) setState(() => _o = o);
    } catch (_) {}
  }

  Future<void> _refund() async {
    final done = await showModalBottomSheet<ShopOrder>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _RefundSheet(order: _o),
    );
    if (done != null && mounted) {
      setState(() => _o = done);
      AppSnackbar.success(context, message: done.refunded ? tr('Refund sent to the buyer’s card', 'Reembolso enviado a la tarjeta del comprador') : tr('Refund in progress', 'Reembolso en curso'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = _o;
    final i = o.first;
    return Scaffold(
      backgroundColor: ShopColors.page,
      appBar: shopAppBar(o.code),
      body: RefreshIndicator(
        color: ShopColors.navy,
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            ShopCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  SizedBox(width: 60, height: 60, child: ShopPhoto(i?.photo, radius: 13, iconSize: 20)),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${o.quantity}× ${i?.title ?? ''}', maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: shopText(14, weight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(o.buyerName, maxLines: 1, overflow: TextOverflow.ellipsis, style: shopText(12, color: ShopColors.muted)),
                    const SizedBox(height: 7),
                    ShopStatusPill(o),
                  ])),
                ]),
                const Divider(height: 24, color: ShopColors.line),
                ShopRow(tr('Order', 'Pedido'), o.code),
                ShopRow(tr('Paid', 'Pagado'), shopDate(o.paidAt ?? o.createdAt)),
                if (o.deliveredAt != null) ShopRow(tr('Delivered', 'Entregado'), '${shopDate(o.deliveredAt)}${o.deliveredBy != null ? ' · ${o.deliveredBy}' : ''}'),
                if (o.refundedAt != null) ShopRow(tr('Refunded', 'Reembolsado'), shopDate(o.refundedAt)),
                if (o.refundReason != null) ShopRow(tr('Refund reason', 'Motivo del reembolso'), o.refundReason!),
                if (o.refunded) ShopRow(tr('Stock', 'Inventario'), o.restocked ? tr('Units returned to stock', 'Unidades regresadas al inventario') : tr('Not returned to stock', 'No regresó al inventario')),
                ShopRow(tr('Channel', 'Canal'), 'BRIMX Shop'),
                if (o.providerRef != null) ShopRow(tr('Stripe reference', 'Referencia de Stripe'), o.providerRef!, valueColor: ShopColors.faint),
              ]),
            ),
            if (o.refundError != null) ...[
              const SizedBox(height: 10),
              ShopCard(
                child: Row(children: [
                  const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 20),
                  const SizedBox(width: 10),
                  Expanded(child: Text(tr('Last refund attempt failed: ${o.refundError}', 'El último intento de reembolso falló: ${o.refundError}'),
                      style: shopText(12.5, color: AppColors.error, height: 1.4))),
                ]),
              ),
            ],
            if (o.breakdown != null) ...[
              const SizedBox(height: 10),
              ShopBreakdownCard(
                b: o.breakdown!,
                currency: o.currency,
                note: ShopService.instance.myShop.value?.note,
                actualProcessingMinor: o.processingActualMinor,
              ),
            ],
            if (o.paid) ...[
              const SizedBox(height: 14),
              Text(tr('Ready for pickup. Scan the buyer’s QR when you hand over the order.', 'Listo para recoger. Escanea el QR del comprador al entregar el pedido.'),
                  textAlign: TextAlign.center, style: shopText(12, color: ShopColors.muted, height: 1.45)),
            ],
            if (o.canRefund) ...[
              const SizedBox(height: 18),
              ShopButton(label: tr('Refund', 'Reembolsar'), icon: Icons.undo_rounded, outline: true, onTap: _refund),
            ],
          ],
        ),
      ),
    );
  }
}

class _RefundSheet extends StatefulWidget {
  const _RefundSheet({required this.order});
  final ShopOrder order;

  @override
  State<_RefundSheet> createState() => _RefundSheetState();
}

class _RefundSheetState extends State<_RefundSheet> {
  final _reason = TextEditingController();
  bool _returned = false;
  bool _confirm = false;
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_reason.text.trim().length < 3) {
      AppSnackbar.error(context, message: tr('Add the reason for the refund.', 'Agrega el motivo del reembolso.'));
      return;
    }
    if (!_confirm) {
      setState(() => _confirm = true);
      return;
    }
    setState(() => _busy = true);
    try {
      final o = await ShopService.instance.refund(widget.order.orderId, reason: _reason.text.trim(), returned: _returned);
      if (mounted) Navigator.pop(context, o);
    } catch (e) {
      if (mounted) {
        setState(() => _confirm = false);
        AppSnackbar.error(context, message: shopErrorText(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + MediaQuery.viewInsetsOf(context).bottom + MediaQuery.paddingOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: ShopColors.line, borderRadius: BorderRadius.circular(4)))),
        const SizedBox(height: 16),
        Text(tr('Refund ${o.code}', 'Reembolsar ${o.code}'), style: shopText(18, weight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text(tr('The full ${o.total} goes back to the buyer’s card. This can’t be undone.', 'Se devuelven los ${o.total} completos a la tarjeta del comprador. No se puede deshacer.'),
            style: shopText(12.5, color: ShopColors.muted, height: 1.45)),
        const SizedBox(height: 12),
        ShopField(controller: _reason, label: tr('Reason (required)', 'Motivo (obligatorio)'), hint: tr('e.g. wrong size, item unavailable', 'ej. talla equivocada, artículo no disponible'), maxLines: 2, maxLength: 300),
        if (o.delivered)
          CheckboxListTile(
            value: _returned,
            onChanged: (v) => setState(() => _returned = v ?? false),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: ShopColors.navy,
            title: Text(tr('The item came back to me', 'El artículo me fue devuelto'), style: shopText(13.5, weight: FontWeight.w600)),
            subtitle: Text(tr('Units go back to your stock', 'Las unidades regresan a tu inventario'), style: shopText(11.5, color: ShopColors.muted)),
          )
        else
          Text(tr('The units go back to your stock.', 'Las unidades regresan a tu inventario.'), style: shopText(12, color: ShopColors.faint)),
        const SizedBox(height: 16),
        if (_confirm)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(tr('Tap again to confirm the refund.', 'Toca de nuevo para confirmar el reembolso.'),
                style: shopText(12.5, weight: FontWeight.w600, color: AppColors.error)),
          ),
        ShopButton(
          label: _confirm ? tr('Confirm refund of ${o.total}', 'Confirmar reembolso de ${o.total}') : tr('Continue', 'Continuar'),
          busy: _busy,
          onTap: _send,
        ),
      ]),
    );
  }
}
