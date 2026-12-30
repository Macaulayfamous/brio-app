import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../models/shop_models.dart';
import '../services/shop_service.dart';
import '../widgets/shop_fields.dart';
import '../widgets/shop_ui.dart';
import 'stock_sheets.dart';

/// Create or edit a product (RF-015 – RF-017). Cost, commission and
/// proceeds stay private to the seller; buyers only see name, photos,
/// price and availability.
class ProductEditorScreen extends StatefulWidget {
  const ProductEditorScreen({super.key, this.existing, required this.currency, required this.note});
  final ShopProduct? existing;
  final String currency;
  final String note;

  @override
  State<ProductEditorScreen> createState() => _ProductEditorScreenState();
}

class _Photo {
  _Photo.remote(this.key, this.url) : bytes = null;
  _Photo.local(this.bytes) : key = null, url = null;
  String? key;
  final String? url;
  final Uint8List? bytes;
  bool failed = false;
  bool get uploading => key == null && !failed;
}

class _ProductEditorScreenState extends State<ProductEditorScreen> {
  late final ShopProduct? _p = widget.existing;
  late ShopProduct? _live = widget.existing;
  late final _title = TextEditingController(text: _p?.title ?? '');
  late final _description = TextEditingController(text: _p?.description ?? '');
  late final _price = TextEditingController(text: shopMajor(_p?.priceMinor));
  late final _quantity = TextEditingController();
  late final _cost = TextEditingController(text: shopMajor(_p?.unitCostMinor));
  late String _category = _p?.category ?? '';
  late String _currency = _p?.currency ?? widget.currency;
  late bool _public = _p?.isPublic ?? true;
  late bool _hidden = _p?.isHidden ?? false;
  late final List<_Photo> _photos = [
    if (_p != null)
      for (var i = 0; i < _p!.photoKeys.length; i++) _Photo.remote(_p!.photoKeys[i], i < _p!.photos.length ? _p!.photos[i] : null),
  ];
  bool _saving = false;

  static const _categories = ['Gloves', 'Wraps', 'Apparel', 'Equipment', 'Protection', 'Other'];
  static const _categoriesEs = ['Guantes', 'Vendas', 'Ropa', 'Equipo', 'Protección', 'Otro'];

  bool get _isNew => _p == null;

  @override
  void dispose() {
    for (final c in [_title, _description, _price, _quantity, _cost]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _addPhoto(ImageSource source) async {
    final picked = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 85);
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    final type = picked.name.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg';
    final photo = _Photo.local(bytes);
    setState(() => _photos.add(photo));
    // Upload right away so Save is instant.
    try {
      photo.key = await ShopService.instance.uploadPhoto(bytes, type);
    } catch (e) {
      photo.failed = true;
      if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
    }
    if (mounted) setState(() {});
  }

  void _pickSource() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined, color: ShopColors.navy),
              title: Text(tr('Take photo', 'Tomar foto'), style: shopText(14, weight: FontWeight.w600)),
              onTap: () { Navigator.pop(sheet); _addPhoto(ImageSource.camera); },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: ShopColors.navy),
              title: Text(tr('Choose from gallery', 'Elegir de la galería'), style: shopText(14, weight: FontWeight.w600)),
              onTap: () { Navigator.pop(sheet); _addPhoto(ImageSource.gallery); },
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> _save() async {
    final price = shopMinor(_price.text);
    if (_photos.any((p) => p.uploading)) {
      AppSnackbar.info(context, message: tr('Wait a moment, the photo is still uploading.', 'Espera un momento, la foto aún se está subiendo.'));
      return;
    }
    final keys = [for (final p in _photos) if (p.key != null) p.key!];
    if (keys.isEmpty) {
      AppSnackbar.error(context, message: tr('Add at least one photo.', 'Agrega al menos una foto.'));
      return;
    }
    if (price == null || price < 100) {
      AppSnackbar.error(context, message: tr('Add a price of at least 1.', 'Agrega un precio de al menos 1.'));
      return;
    }
    setState(() => _saving = true);
    try {
      final body = <String, dynamic>{
        'title': _title.text,
        'description': _description.text,
        'category': _category,
        'priceMinor': price,
        'currency': _currency,
        'visibility': _public ? 'PUBLIC' : 'PRIVATE',
        'status': _hidden ? 'HIDDEN' : 'ACTIVE',
        'photoKeys': keys,
        if (_isNew) 'quantity': int.tryParse(_quantity.text.trim()) ?? 0,
        if (_isNew && shopMinor(_cost.text) != null) 'unitCostMinor': shopMinor(_cost.text),
      };
      await ShopService.instance.saveProduct(productId: _p?.productId, body: body);
      if (!mounted) return;
      AppSnackbar.success(context, message: _isNew ? tr('Product added', 'Producto agregado') : tr('Changes saved', 'Cambios guardados'));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _stock(String type) async {
    final updated = await showStockSheet(context, product: _live!, type: type);
    if (updated != null && mounted) setState(() => _live = updated);
  }

  @override
  Widget build(BuildContext context) {
    final price = shopMinor(_price.text) ?? 0;
    return Scaffold(
      backgroundColor: ShopColors.page,
      appBar: shopAppBar(_isNew ? tr('New product', 'Nuevo producto') : tr('Edit product', 'Editar producto')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
        children: [
          ShopSectionLabel(tr('Photos', 'Fotos'), trailing: Text('${_photos.length}/6', style: shopText(11, color: ShopColors.faint))),
          SizedBox(
            height: 96,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final p in _photos) _PhotoTile(photo: p, onRemove: () => setState(() => _photos.remove(p))),
              if (_photos.length < 6)
                InkWell(
                  onTap: _pickSource,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    width: 96,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: ShopColors.blue.withValues(alpha: .35), width: 1.2),
                    ),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.add_a_photo_outlined, color: ShopColors.blue, size: 24),
                      const SizedBox(height: 6),
                      Text(tr('Add', 'Agregar'), style: shopText(11.5, weight: FontWeight.w600, color: ShopColors.blue)),
                    ]),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 18),
          ShopSectionLabel(tr('Product', 'Producto')),
          ShopCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ShopField(controller: _title, label: tr('Name', 'Nombre'), hint: tr('e.g. 16 oz training gloves', 'ej. Guantes de entrenamiento 16 oz'), maxLength: 80),
            ShopField(controller: _description, label: tr('Description', 'Descripción'), hint: tr('Size, colour, material…', 'Talla, color, material…'), maxLines: 4, maxLength: 1000),
            const SizedBox(height: 6),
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
          ])),
          const SizedBox(height: 18),
          ShopSectionLabel(tr('Price', 'Precio')),
          ShopCard(child: Column(children: [
            ShopField(controller: _price, label: tr('Sale price per unit', 'Precio de venta por unidad'), prefix: r'$ ', decimal: true, onChanged: (_) => setState(() {})),
            const SizedBox(height: 6),
            ShopChoice(options: const ['MXN', 'USD'], value: _currency, onChanged: (v) => setState(() => _currency = v)),
          ])),
          if (price > 0) ...[
            const SizedBox(height: 10),
            ShopBreakdownCard(
              b: ShopBreakdown.estimate(price),
              currency: _currency,
              title: tr('If one unit sells · only you see this', 'Si se vende una unidad · solo tú ves esto'),
              note: widget.note,
            ),
          ],
          const SizedBox(height: 18),
          ShopSectionLabel(tr('Stock', 'Inventario')),
          if (_isNew)
            ShopCard(child: Column(children: [
              ShopField(controller: _quantity, label: tr('Units available', 'Unidades disponibles'), hint: '0', digitsOnly: true),
              ShopField(controller: _cost, label: tr('Unit cost (private, optional)', 'Costo unitario (privado, opcional)'), prefix: r'$ ', decimal: true),
            ]))
          else
            _StockCard(product: _live!, onAdd: () => _stock('PURCHASE'), onAdjust: () => _stock('ADJUSTMENT'),
                onHistory: () => showStockHistory(context, _live!)),
          const SizedBox(height: 18),
          ShopSectionLabel(tr('Visibility', 'Visibilidad')),
          ShopCard(
            padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
            child: Column(children: [
              _SwitchRow(
                title: _public ? tr('Public', 'Público') : tr('Private', 'Privado'),
                body: _public
                    ? tr('This product will appear in BRIO Shop.', 'Este producto aparecerá en BRIO Shop.')
                    : tr('Authorized affiliated members only.', 'Solo miembros afiliados autorizados.'),
                value: _public,
                onChanged: (v) => setState(() => _public = v),
              ),
              if (!_isNew) ...[
                const Divider(height: 1, color: ShopColors.line),
                _SwitchRow(
                  title: tr('Listing on', 'Publicación activa'),
                  body: _hidden
                      ? tr('Hidden. Sales history is kept.', 'Oculto. El historial de ventas se conserva.')
                      : tr('Buyers can find and buy it.', 'Los compradores pueden encontrarlo y comprarlo.'),
                  value: !_hidden,
                  onChanged: (v) => setState(() => _hidden = !v),
                ),
              ],
            ]),
          ),
          const SizedBox(height: 26),
          ShopButton(label: _isNew ? tr('Add product', 'Agregar producto') : tr('Save changes', 'Guardar cambios'), busy: _saving, onTap: _save),
        ],
      ),
    );
  }
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({required this.photo, required this.onRemove});
  final _Photo photo;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 10),
    child: SizedBox(
      width: 96,
      child: Stack(fit: StackFit.expand, children: [
        photo.bytes != null
            ? ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.memory(photo.bytes!, fit: BoxFit.cover))
            : ShopPhoto(photo.url, radius: 16),
        if (photo.uploading || photo.failed)
          Container(
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: .55), borderRadius: BorderRadius.circular(16)),
            alignment: Alignment.center,
            child: photo.failed
                ? const Icon(Icons.error_outline_rounded, color: AppColors.error)
                : const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: ShopColors.navy)),
          ),
        Positioned(
          top: 5, right: 5,
          child: InkResponse(
            onTap: onRemove,
            child: Container(
              width: 24, height: 24,
              decoration: const BoxDecoration(color: ShopColors.navy, shape: BoxShape.circle),
              child: const Icon(Icons.close_rounded, size: 14, color: Colors.white),
            ),
          ),
        ),
      ]),
    ),
  );
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.title, required this.body, required this.value, required this.onChanged});
  final String title;
  final String body;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: shopText(13.5, weight: FontWeight.w700)),
        const SizedBox(height: 3),
        Text(body, style: shopText(12, color: ShopColors.muted, height: 1.4)),
      ])),
      // RF-015: on = green, off = grey.
      Switch(
        value: value,
        onChanged: onChanged,
        activeThumbColor: Colors.white,
        activeTrackColor: AppColors.success,
        inactiveThumbColor: Colors.white,
        inactiveTrackColor: const Color(0xFFC9D0DE),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
    ]),
  );
}

class _StockCard extends StatelessWidget {
  const _StockCard({required this.product, required this.onAdd, required this.onAdjust, required this.onHistory});
  final ShopProduct product;
  final VoidCallback onAdd;
  final VoidCallback onAdjust;
  final VoidCallback onHistory;

  @override
  Widget build(BuildContext context) {
    Widget stat(String label, String value) => Expanded(
      child: Column(children: [
        Text(value, style: shopText(19, weight: FontWeight.w800, color: ShopColors.navy)),
        const SizedBox(height: 3),
        Text(label, style: shopText(11, color: ShopColors.muted)),
      ]),
    );
    Widget action(IconData icon, String label, VoidCallback onTap) => Expanded(
      child: TextButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 17, color: ShopColors.blue),
        label: Text(label, style: shopText(12.5, weight: FontWeight.w700, color: ShopColors.blue)),
      ),
    );
    final p = product;
    return ShopCard(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 4),
      child: Column(children: [
        Row(children: [
          stat(tr('In stock', 'En inventario'), '${p.stock}'),
          stat(tr('Being paid', 'En pago'), '${p.reserved}'),
          stat(tr('Sold', 'Vendidos'), '${p.soldUnits}'),
        ]),
        if (p.unitCostMinor != null) ...[
          const SizedBox(height: 10),
          Text(tr('Unit cost ${shopMoney(p.unitCostMinor!, p.currency)} · stock value ${shopMoney(p.unitCostMinor! * p.stock, p.currency)}',
                  'Costo unitario ${shopMoney(p.unitCostMinor!, p.currency)} · valor del inventario ${shopMoney(p.unitCostMinor! * p.stock, p.currency)}'),
              style: shopText(11.5, color: ShopColors.faint)),
        ],
        const Divider(height: 22, color: ShopColors.line),
        Row(children: [
          action(Icons.add_box_outlined, tr('Restock', 'Reabastecer'), onAdd),
          action(Icons.tune_rounded, tr('Adjust', 'Ajustar'), onAdjust),
          action(Icons.history_rounded, tr('History', 'Historial'), onHistory),
        ]),
      ]),
    );
  }
}
