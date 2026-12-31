import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../models/shop_models.dart';

/// BRIO Shop design kit: navy, BRIO blue and gold on white. Calm surfaces,
/// thin borders, one strong action per screen, no spinners on open.
class ShopColors {
  ShopColors._();
  static const navy = AppColors.navy;
  static const blue = AppColors.primary;
  static const gold = AppColors.brandGold;
  static const goldSoft = AppColors.brandGoldSoft;
  static const goldDeep = AppColors.brandGoldDeep;
  static const page = AppColors.background;
  static const line = AppColors.divider;
  static const ink = AppColors.textPrimary;
  static const muted = AppColors.textSecondary;
  static const faint = AppColors.textMuted;
  static const soft = AppColors.surfaceMuted;
  static const blueSoft = AppColors.blueSoft;
}

TextStyle shopText(double size, {FontWeight weight = FontWeight.w500, Color color = ShopColors.ink, double? height, double? spacing}) =>
    GoogleFonts.montserrat(fontSize: size, fontWeight: weight, color: color, height: height, letterSpacing: spacing);

/// Product photo with a calm placeholder (no spinner) and a soft fade-in.
class ShopPhoto extends StatelessWidget {
  const ShopPhoto(this.url, {super.key, this.radius = 14, this.iconSize = 26, this.fit = BoxFit.cover});

  final String? url;
  final double radius;
  final double iconSize;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      color: ShopColors.soft,
      alignment: Alignment.center,
      child: Icon(Icons.shopping_bag_outlined, size: iconSize, color: ShopColors.faint),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: (url ?? '').isEmpty
          ? placeholder
          : Image.network(
              url!,
              fit: fit,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => placeholder,
              frameBuilder: (context, child, frame, sync) => sync
                  ? child
                  : Stack(fit: StackFit.expand, children: [
                      placeholder,
                      AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: const Duration(milliseconds: 220), child: child),
                    ]),
            ),
    );
  }
}

/// White card with a hairline border.
class ShopCard extends StatelessWidget {
  const ShopCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.radius = 18});

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final double radius;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(radius),
    child: InkWell(
      borderRadius: BorderRadius.circular(radius),
      onTap: onTap,
      child: Container(
        padding: padding,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(radius), border: Border.all(color: ShopColors.line)),
        child: child,
      ),
    ),
  );
}

/// The one strong action on a screen.
class ShopButton extends StatelessWidget {
  const ShopButton({super.key, required this.label, this.onTap, this.busy = false, this.icon, this.gold = false, this.outline = false});

  final String label;
  final VoidCallback? onTap;
  final bool busy;
  final IconData? icon;
  final bool gold;
  final bool outline;

  @override
  Widget build(BuildContext context) {
    final bg = outline ? Colors.white : gold ? ShopColors.gold : ShopColors.navy;
    final fg = outline ? ShopColors.navy : gold ? ShopColors.navy : Colors.white;
    final enabled = onTap != null && !busy;
    return SizedBox(
      height: 54,
      width: double.infinity,
      child: Material(
        color: enabled ? bg : (outline ? Colors.white : const Color(0xFFC9D0DE)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: outline ? const BorderSide(color: ShopColors.line, width: 1.2) : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: enabled ? onTap : null,
          child: Center(
            child: busy
                ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2, color: fg))
                : Row(mainAxisSize: MainAxisSize.min, children: [
                    if (icon != null) ...[Icon(icon, size: 19, color: fg), const SizedBox(width: 8)],
                    Text(label, style: shopText(14.5, weight: FontWeight.w700, color: fg)),
                  ]),
          ),
        ),
      ),
    );
  }
}

class ShopStatusPill extends StatelessWidget {
  const ShopStatusPill(this.order, {super.key});
  final ShopOrder order;

  @override
  Widget build(BuildContext context) {
    final (Color fg, Color bg) = switch (order.status) {
      'PAID' => (ShopColors.goldDeep, ShopColors.goldSoft),
      'DELIVERED' => (AppColors.success, AppColors.successSoft),
      'PENDING_PAYMENT' || 'REFUND_PENDING' => (ShopColors.blue, ShopColors.blueSoft),
      'REFUNDED' => (AppColors.error, AppColors.errorSoft),
      _ => (ShopColors.muted, ShopColors.soft),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(color: bg, shape: const StadiumBorder()),
      child: Text(order.statusLabel, style: shopText(11, weight: FontWeight.w700, color: fg)),
    );
  }
}

/// Small grey block used only on the very first load.
class ShopSkeleton extends StatelessWidget {
  const ShopSkeleton({super.key, this.height = 14, this.width, this.radius = 8});
  final double height;
  final double? width;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    width: width,
    decoration: BoxDecoration(color: const Color(0xFFEDF0F6), borderRadius: BorderRadius.circular(radius)),
  );
}

class ShopSectionLabel extends StatelessWidget {
  const ShopSectionLabel(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
    child: Row(children: [
      Expanded(child: Text(text.toUpperCase(), style: shopText(11, weight: FontWeight.w700, color: ShopColors.faint, spacing: 1.1))),
      ?trailing,
    ]),
  );
}

/// Label / value line for receipts and money breakdowns.
class ShopRow extends StatelessWidget {
  const ShopRow(this.label, this.value, {super.key, this.strong = false, this.valueColor, this.minus = false});
  final String label;
  final String value;
  final bool strong;
  final bool minus;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: shopText(13, weight: strong ? FontWeight.w700 : FontWeight.w500, color: strong ? ShopColors.ink : ShopColors.muted))),
      const SizedBox(width: 12),
      Flexible(
        child: Text(minus ? '− $value' : value, textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: shopText(strong ? 15 : 13, weight: strong ? FontWeight.w800 : FontWeight.w600, color: valueColor ?? ShopColors.ink)),
      ),
    ]),
  );
}

/// Small one-line label on product photos: promotions (−20%, offer title) and Best seller.
class ShopBadge extends StatelessWidget {
  const ShopBadge(this.text, {super.key, this.gold = false});
  final String text;
  final bool gold;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(maxWidth: 130),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: gold ? ShopColors.gold : ShopColors.navy,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(text, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis,
        style: shopText(10.5, weight: FontWeight.w800, color: gold ? ShopColors.navy : Colors.white)),
  );
}

/// Seller-only money breakdown with the RF-029 note.
class ShopBreakdownCard extends StatelessWidget {
  const ShopBreakdownCard({super.key, required this.b, required this.currency, this.title, this.note, this.actualProcessingMinor});
  final ShopBreakdown b;
  final String currency;
  final String? title;
  final String? note;
  final int? actualProcessingMinor;

  @override
  Widget build(BuildContext context) {
    String m(int v) => shopMoney(v, currency);
    return ShopCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.lock_outline_rounded, size: 15, color: ShopColors.goldDeep),
          const SizedBox(width: 6),
          Expanded(child: Text(title ?? tr('Only you see this', 'Solo tú ves esto'), style: shopText(12, weight: FontWeight.w700, color: ShopColors.goldDeep))),
        ]),
        const SizedBox(height: 8),
        ShopRow(tr('Gross sale', 'Venta bruta'), m(b.grossMinor)),
        if (b.legacySplit) ...[
          // Orders from before the single fee keep their original lines.
          ShopRow(tr('BRIMX commission ${b.commissionBps ~/ 100}%', 'Comisión BRIMX ${b.commissionBps ~/ 100}%'), m(b.commissionMinor), minus: true),
          ShopRow(tr('Card processing', 'Procesamiento de tarjeta'), m(b.processingMinor), minus: true),
          ShopRow(tr('VAT on these charges', 'IVA sobre estos cargos'), m(b.vatMinor), minus: true),
        ] else ...[
          ShopRow(tr('BRIMX commission + card fee + VAT', 'Comisión BRIMX + cargo por tarjeta + IVA'), m(b.feeMinor), minus: true),
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              b.fixedPerUnitMinor > 0
                  ? tr('${b.commissionBps ~/ 100}% + ${shopMoney(b.fixedPerUnitMinor, 'MXN')} per item sold',
                      '${b.commissionBps ~/ 100}% + ${shopMoney(b.fixedPerUnitMinor, 'MXN')} por artículo vendido')
                  : tr('${b.commissionBps ~/ 100}% of the sale', '${b.commissionBps ~/ 100}% de la venta'),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: shopText(11, color: ShopColors.faint),
            ),
          ),
        ],
        const Divider(height: 18, color: ShopColors.line),
        ShopRow(tr('Net proceeds', 'Pago final'), m(b.proceedsMinor), strong: true, valueColor: AppColors.success),
        if ((note ?? '').isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(note!, style: shopText(11, color: ShopColors.faint, height: 1.45)),
        ],
      ]),
    );
  }
}

/// Fine line art for navy headers: thin gold ring ropes and a corner arc.
class ShopLineArt extends CustomPainter {
  const ShopLineArt();

  @override
  void paint(Canvas canvas, Size size) {
    final gold = Paint()
      ..color = ShopColors.gold.withValues(alpha: .55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final blue = Paint()
      ..color = const Color(0xFF3A5BE0).withValues(alpha: .45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final w = size.width, h = size.height;
    for (var i = 0; i < 3; i++) {
      final y = h * (.38 + i * .14);
      final path = Path()
        ..moveTo(w * .52, y)
        ..quadraticBezierTo(w * .78, y + 10, w + 10, y - 6);
      canvas.drawPath(path, i == 1 ? gold : blue);
    }
    canvas.drawCircle(Offset(w * .96, h * .05), h * .55, blue);
    canvas.drawCircle(Offset(w * .96, h * .05), h * .38, gold);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Calm empty state with a single next step.
class ShopEmpty extends StatelessWidget {
  const ShopEmpty({super.key, required this.icon, required this.title, required this.body, this.action, this.onAction});
  final IconData icon;
  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 48),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 64, height: 64,
        decoration: BoxDecoration(color: ShopColors.blueSoft, borderRadius: BorderRadius.circular(20)),
        child: Icon(icon, color: ShopColors.blue, size: 28),
      ),
      const SizedBox(height: 16),
      Text(title, textAlign: TextAlign.center, style: shopText(16, weight: FontWeight.w700)),
      const SizedBox(height: 6),
      Text(body, textAlign: TextAlign.center, style: shopText(13, color: ShopColors.muted, height: 1.45)),
      if (action != null) ...[
        const SizedBox(height: 18),
        SizedBox(width: 220, child: ShopButton(label: action!, onTap: onAction)),
      ],
    ]),
  );
}

String shopDate(DateTime? d) {
  if (d == null) return '';
  const en = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  const es = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
  final h = d.hour.toString().padLeft(2, '0'), m = d.minute.toString().padLeft(2, '0');
  return '${d.day} ${tr(en[d.month - 1], es[d.month - 1])} · $h:$m';
}
