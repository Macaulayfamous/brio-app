import 'package:flutter/material.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../models/shop_models.dart';
import '../services/shop_service.dart';
import '../widgets/shop_fields.dart';
import '../widgets/shop_ui.dart';

/// Shop name, about, pickup address and instructions, currency.
class ShopSetupScreen extends StatefulWidget {
  const ShopSetupScreen({super.key, required this.initial});
  final MyShop initial;

  @override
  State<ShopSetupScreen> createState() => _ShopSetupScreenState();
}

class _ShopSetupScreenState extends State<ShopSetupScreen> {
  late final _name = TextEditingController(text: widget.initial.shopName);
  late final _about = TextEditingController(text: widget.initial.about);
  late final _pickup = TextEditingController(text: widget.initial.pickupLocation);
  late final _instructions = TextEditingController(text: widget.initial.pickupInstructions);
  late String _currency = widget.initial.currency;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _about, _pickup, _instructions]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ShopService.instance.saveShop({
        'shopName': _name.text,
        'about': _about.text,
        'pickupLocation': _pickup.text,
        'pickupInstructions': _instructions.text,
        'currency': _currency,
      });
      if (!mounted) return;
      AppSnackbar.success(context, message: tr('Shop saved', 'Tienda guardada'));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ShopColors.page,
    appBar: shopAppBar(tr('Shop details', 'Datos de la tienda')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
      children: [
        ShopSectionLabel(tr('Your shop', 'Tu tienda')),
        ShopCard(child: Column(children: [
          ShopField(controller: _name, label: tr('Shop name', 'Nombre de la tienda'), hint: tr('e.g. Lions Boxing Gym Store', 'ej. Tienda Lions Boxing Gym'), maxLength: 60),
          ShopField(controller: _about, label: tr('About (optional)', 'Acerca de (opcional)'), hint: tr('What you sell', 'Qué vendes'), maxLines: 3, maxLength: 400),
        ])),
        const SizedBox(height: 18),
        ShopSectionLabel(tr('Pickup', 'Entrega')),
        ShopCard(child: Column(children: [
          ShopField(controller: _pickup, label: tr('Pickup address', 'Dirección de entrega'), hint: tr('Street, number, neighbourhood, city', 'Calle, número, colonia, ciudad'), maxLines: 2, maxLength: 200),
          ShopField(controller: _instructions, label: tr('Instructions (optional)', 'Instrucciones (opcional)'), hint: tr('e.g. Front desk, Mon–Sat 9:00–20:00', 'ej. Recepción, lun–sáb 9:00–20:00'), maxLines: 2, maxLength: 300),
        ])),
        const SizedBox(height: 18),
        ShopSectionLabel(tr('Currency', 'Moneda')),
        ShopChoice(options: const ['MXN', 'USD'], value: _currency, onChanged: (v) => setState(() => _currency = v)),
        const SizedBox(height: 26),
        ShopButton(label: tr('Save shop', 'Guardar tienda'), busy: _saving, onTap: _save),
      ],
    ),
  );
}
