import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../models/shop_models.dart';
import '../services/shop_service.dart';
import '../widgets/shop_ui.dart';

/// BRIO Scan, pickup mode (RF-041 – RF-044): scanning a valid pickup QR
/// marks the whole order delivered at once. Wrong, used, refunded or other
/// sellers' codes are refused with a clear reason.
class BrioScanScreen extends StatefulWidget {
  const BrioScanScreen({super.key});

  @override
  State<BrioScanScreen> createState() => _BrioScanScreenState();
}

class _BrioScanScreenState extends State<BrioScanScreen> {
  final _controller = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _busy = false;
  ShopOrder? _done;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_busy || _done != null || _error != null) return;
    final raw = capture.barcodes.map((b) => b.rawValue ?? '').firstWhere((v) => v.isNotEmpty, orElse: () => '');
    if (raw.isEmpty) return;
    setState(() => _busy = true);
    HapticFeedback.mediumImpact();
    try {
      final o = await ShopService.instance.scan(raw);
      if (mounted) setState(() => _done = o);
    } catch (e) {
      if (mounted) setState(() => _error = shopErrorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _next() => setState(() {
    _done = null;
    _error = null;
  });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final box = size.width * .68;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(fit: StackFit.expand, children: [
        MobileScanner(
          controller: _controller,
          onDetect: _onDetect,
          errorBuilder: (context, error) => Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Text(tr('Allow camera access to scan pickup codes.', 'Permite el acceso a la cámara para escanear códigos de entrega.'),
                  textAlign: TextAlign.center, style: shopText(15, weight: FontWeight.w600, color: Colors.white)),
            ),
          ),
        ),
        // Dim everything except the scan window.
        ColorFiltered(
          colorFilter: ColorFilter.mode(Colors.black.withValues(alpha: .55), BlendMode.srcOut),
          child: Stack(children: [
            Container(decoration: const BoxDecoration(color: Colors.transparent, backgroundBlendMode: BlendMode.dstOut)),
            Center(child: Container(width: box, height: box, decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(26)))),
          ]),
        ),
        Center(
          child: Container(
            width: box, height: box,
            decoration: BoxDecoration(border: Border.all(color: ShopColors.gold, width: 2), borderRadius: BorderRadius.circular(26)),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
            child: Row(children: [
              IconButton(icon: const Icon(Icons.close_rounded, color: Colors.white), onPressed: () => Navigator.pop(context)),
              const Spacer(),
              IconButton(icon: const Icon(Icons.flashlight_on_outlined, color: Colors.white), onPressed: () => _controller.toggleTorch()),
            ]),
          ),
        ),
        Positioned(
          left: 24, right: 24, top: size.height / 2 + box / 2 + 24,
          child: Column(children: [
            Text(tr('BRIMX Scan · Pickup', 'BRIMX Scan · Entrega'), style: shopText(16, weight: FontWeight.w700, color: Colors.white)),
            const SizedBox(height: 6),
            Text(tr('Point at the buyer’s pickup QR. The order is marked delivered right away.', 'Apunta al QR de entrega del comprador. El pedido se marca entregado al instante.'),
                textAlign: TextAlign.center, style: shopText(12.5, color: Colors.white.withValues(alpha: .75), height: 1.45)),
          ]),
        ),
        if (_busy) Container(color: Colors.black38, alignment: Alignment.center, child: const SizedBox(width: 30, height: 30, child: CircularProgressIndicator(color: ShopColors.gold, strokeWidth: 2.5))),
        if (_done != null || _error != null)
          Align(alignment: Alignment.bottomCenter, child: _Result(order: _done, error: _error, onNext: _next, onClose: () => Navigator.pop(context))),
      ]),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({required this.order, required this.error, required this.onNext, required this.onClose});
  final ShopOrder? order;
  final String? error;
  final VoidCallback onNext;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final ok = order != null;
    final i = order?.first;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(22, 22, 22, 18 + MediaQuery.paddingOf(context).bottom),
      decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 60, height: 60,
          decoration: BoxDecoration(color: ok ? AppColors.successSoft : AppColors.errorSoft, shape: BoxShape.circle),
          child: Icon(ok ? Icons.check_rounded : Icons.close_rounded, size: 32, color: ok ? AppColors.success : AppColors.error),
        ),
        const SizedBox(height: 14),
        Text(ok ? tr('Delivered', 'Entregado') : tr('Not delivered', 'No entregado'), style: shopText(19, weight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(
          ok ? '${order!.code} · ${order!.quantity}× ${i?.title ?? ''}\n${order!.buyerName}' : error!,
          textAlign: TextAlign.center,
          style: shopText(13, color: ShopColors.muted, height: 1.5),
        ),
        const SizedBox(height: 18),
        ShopButton(label: tr('Scan next', 'Escanear otro'), icon: Icons.qr_code_scanner_rounded, onTap: onNext),
        const SizedBox(height: 4),
        TextButton(onPressed: onClose, child: Text(tr('Done', 'Listo'), style: shopText(13.5, weight: FontWeight.w600, color: ShopColors.muted))),
      ]),
    );
  }
}
