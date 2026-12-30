import 'package:flutter/material.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../models/shop_models.dart';
import '../services/shop_service.dart';
import '../widgets/shop_fields.dart';
import '../widgets/shop_ui.dart';

/// Audited stock change (RF-017 / RF-095). Restock records quantity and unit
/// cost; an adjustment needs a reason and can add or remove units.
Future<ShopProduct?> showStockSheet(BuildContext context, {required ShopProduct product, required String type}) =>
    showModalBottomSheet<ShopProduct>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _StockSheet(product: product, type: type),
    );

class _StockSheet extends StatefulWidget {
  const _StockSheet({required this.product, required this.type});
  final ShopProduct product;
  final String type;

  @override
  State<_StockSheet> createState() => _StockSheetState();
}

class _StockSheetState extends State<_StockSheet> {
  final _qty = TextEditingController();
  late final _cost = TextEditingController(text: shopMajor(widget.product.unitCostMinor));
  final _note = TextEditingController();
  late String _type = widget.type;
  bool _remove = false;
  bool _saving = false;

  @override
  void dispose() {
    _qty.dispose();
    _cost.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final n = int.tryParse(_qty.text.trim()) ?? 0;
    if (n <= 0) {
      AppSnackbar.error(context, message: tr('Enter how many units.', 'Indica cuántas unidades.'));
      return;
    }
    setState(() => _saving = true);
    try {
      final p = await ShopService.instance.changeStock(widget.product.productId, {
        'type': _type,
        'quantity': _type == 'ADJUSTMENT' && _remove ? -n : n,
        if (_type == 'PURCHASE') 'unitCostMinor': shopMinor(_cost.text) ?? 0,
        'note': _note.text,
      });
      if (mounted) Navigator.pop(context, p);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + MediaQuery.viewInsetsOf(context).bottom + MediaQuery.paddingOf(context).bottom),
    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: ShopColors.line, borderRadius: BorderRadius.circular(4)))),
      const SizedBox(height: 16),
      Text(widget.product.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: shopText(12, color: ShopColors.muted)),
      const SizedBox(height: 2),
      Text(_type == 'ADJUSTMENT' ? tr('Adjust stock', 'Ajustar inventario') : tr('Add stock', 'Agregar inventario'), style: shopText(18, weight: FontWeight.w700)),
      const SizedBox(height: 14),
      if (_type == 'ADJUSTMENT')
        ShopChoice(
          options: const ['ADD', 'REMOVE'],
          labels: [tr('Add units', 'Sumar'), tr('Remove units', 'Quitar')],
          value: _remove ? 'REMOVE' : 'ADD',
          onChanged: (v) => setState(() => _remove = v == 'REMOVE'),
        )
      else
        ShopChoice(
          options: const ['PURCHASE', 'RETURN'],
          labels: [tr('New purchase', 'Compra nueva'), tr('Returned item', 'Devolución')],
          value: _type,
          onChanged: (v) => setState(() => _type = v),
        ),
      const SizedBox(height: 8),
      ShopField(controller: _qty, label: tr('Units', 'Unidades'), hint: '0', digitsOnly: true),
      if (_type == 'PURCHASE')
        ShopField(controller: _cost, label: tr('Unit cost (private)', 'Costo unitario (privado)'), prefix: r'$ ', decimal: true),
      ShopField(
        controller: _note,
        label: _type == 'ADJUSTMENT' ? tr('Reason (required)', 'Motivo (obligatorio)') : tr('Note (optional)', 'Nota (opcional)'),
        hint: _type == 'ADJUSTMENT' ? tr('e.g. damaged item, count correction', 'ej. artículo dañado, corrección de conteo') : null,
        maxLength: 200,
      ),
      const SizedBox(height: 16),
      ShopButton(label: tr('Save', 'Guardar'), busy: _saving, onTap: _save),
    ]),
  );
}

/// Non-deletable stock history (RF-034).
Future<void> showStockHistory(BuildContext context, ShopProduct product) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.white,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
  builder: (_) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: .7,
    maxChildSize: .92,
    builder: (context, controller) => FutureBuilder<List<StockMove>>(
      future: ShopService.instance.stockHistory(product.productId),
      builder: (context, snap) {
        final moves = snap.data;
        return ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
          children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: ShopColors.line, borderRadius: BorderRadius.circular(4)))),
            const SizedBox(height: 16),
            Text(tr('Stock history', 'Historial de inventario'), style: shopText(18, weight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(product.title, style: shopText(12, color: ShopColors.muted)),
            const SizedBox(height: 14),
            if (moves == null && !snap.hasError)
              for (var i = 0; i < 4; i++) const Padding(padding: EdgeInsets.only(bottom: 14), child: ShopSkeleton(height: 38))
            else if (snap.hasError)
              Text(shopErrorText(snap.error!), style: shopText(13, color: AppColors.error))
            else if (moves!.isEmpty)
              Text(tr('No movements yet.', 'Aún no hay movimientos.'), style: shopText(13, color: ShopColors.muted))
            else
              for (final m in moves)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: ShopColors.line))),
                  child: Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text([m.label, ?m.orderCode].join(' · '), style: shopText(13.5, weight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(
                        [shopDate(m.at), if (m.unitCostMinor != null) tr('cost ${shopMoney(m.unitCostMinor!, product.currency)}', 'costo ${shopMoney(m.unitCostMinor!, product.currency)}'), if (m.note.isNotEmpty) m.note].join(' · '),
                        style: shopText(11.5, color: ShopColors.muted),
                      ),
                    ])),
                    Text(m.quantity > 0 ? '+${m.quantity}' : '${m.quantity}',
                        style: shopText(15, weight: FontWeight.w800, color: m.quantity > 0 ? AppColors.success : ShopColors.ink)),
                  ]),
                ),
          ],
        );
      },
    ),
  ),
);
