import 'package:flutter/material.dart';

import '../localization/app_locale.dart';
import '../theme/app_colors.dart';
import 'brio_art.dart';

/// Shared building blocks so every screen has the same calm, mature look:
/// white cards on a soft blue-grey page, Brio blue for actions, gold only for
/// small highlights.

class BrioCard extends StatelessWidget {
  const BrioCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.margin,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Container(
    margin: margin,
    decoration: BoxDecoration(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.divider),
    ),
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

class BrioSectionTitle extends StatelessWidget {
  const BrioSectionTitle(this.title, {super.key, this.action, this.onAction});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
              letterSpacing: -.2,
            ),
          ),
        ),
        if (action != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.primary,
              visualDensity: VisualDensity.compact,
            ),
            child: Text(action!),
          ),
      ],
    ),
  );
}

/// Number + label tile (dashboards, profile counts).
class BrioStat extends StatelessWidget {
  const BrioStat({
    super.key,
    required this.value,
    required this.label,
    this.onTap,
    this.light = false,
  });

  final String value;
  final String label;
  final VoidCallback? onTap;
  final bool light;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: light ? Colors.white : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          BrioFitText(
            label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: light ? Colors.white70 : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Round avatar with initials fallback.
class BrioAvatar extends StatelessWidget {
  const BrioAvatar({
    super.key,
    required this.name,
    this.url,
    this.radius = 22,
    this.ring = false,
  });

  final String name;
  final String? url;
  final double radius;
  final bool ring;

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    final letters = parts.take(2).map((p) => p[0].toUpperCase()).join();
    return letters.isEmpty ? 'B' : letters;
  }

  @override
  Widget build(BuildContext context) {
    final hasUrl = url != null && url!.trim().isNotEmpty;
    final avatar = CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.primarySoft,
      foregroundImage: hasUrl ? NetworkImage(url!) : null,
      child: Text(
        _initials,
        style: TextStyle(
          color: AppColors.primary,
          fontWeight: FontWeight.w800,
          fontSize: radius * .62,
        ),
      ),
    );
    if (!ring) return avatar;
    // UAT V2-001: the profile photo sits in a BRIO gold ring.
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.brandGoldLight,
            AppColors.brandGold,
            AppColors.brandGoldDeep,
          ],
        ),
        boxShadow: [
          BoxShadow(color: Color(0x40F2A900), blurRadius: 14, spreadRadius: 1),
        ],
      ),
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
        ),
        child: avatar,
      ),
    );
  }
}

/// Calm empty / error state with line art.
class BrioEmptyState extends StatelessWidget {
  const BrioEmptyState({
    super.key,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
    this.icon,
  });

  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 96,
          height: 96,
          child: icon != null
              ? DecoratedBox(
                  decoration: const BoxDecoration(
                    color: AppColors.primarySoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 38, color: AppColors.primary),
                )
              : const BrioLineArt(
                  color: AppColors.primary,
                  opacity: .55,
                  motif: BrioArtMotif.empty,
                ),
        ),
        const SizedBox(height: 14),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        if (message != null) ...[
          const SizedBox(height: 6),
          Text(
            message!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              height: 1.45,
              color: AppColors.textSecondary,
            ),
          ),
        ],
        if (actionLabel != null && onAction != null) ...[
          const SizedBox(height: 14),
          FilledButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ],
    ),
  );
}

/// Small rounded label (status, role, unit).
class BrioPill extends StatelessWidget {
  const BrioPill(
    this.text, {
    super.key,
    this.color = AppColors.primary,
    this.background = AppColors.primarySoft,
    this.icon,
  });

  final String text;
  final Color color;
  final Color background;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(99),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
        ],
        Text(
          text,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    ),
  );
}

/// Role label in the selected language.
String roleLabel(String role) {
  switch (role.trim().toUpperCase()) {
    case 'BOXER':
      return tr('Boxer', 'Boxeador');
    case 'TRAINER':
    case 'GYM':
      return tr('Trainer', 'Entrenador');
    case 'ORGANIZER':
    case 'PROMOTER':
    case 'ORGANIZATION':
      return tr('Promoter', 'Promotor');
    default:
      return tr('Member', 'Miembro');
  }
}

/// "2 h", "3 d" style relative time, localised.
String brioTimeAgo(DateTime? time) {
  if (time == null) return '';
  final d = DateTime.now().difference(time.toLocal());
  if (d.inMinutes < 1) return tr('now', 'ahora');
  if (d.inMinutes < 60) return '${d.inMinutes} min';
  if (d.inHours < 24) return '${d.inHours} h';
  if (d.inDays < 7) return '${d.inDays} d';
  final t = time.toLocal();
  return '${t.day}/${t.month}/${t.year}';
}

/// One label → value line, used by every role's detail cards (UAT V2-004).
///
/// The label always takes the left 40% and the value starts at the same
/// point on every row, left-aligned and vertically centred, so values never
/// drift to the far right or split mid-word. Long values wrap at spaces.
class BrioInfoRow extends StatelessWidget {
  const BrioInfoRow({
    super.key,
    required this.label,
    this.value,
    this.child,
    this.icon,
    this.iconColor,
    this.dense = false,
    this.divider = false,
    this.emptyText,
    this.padding,
  });

  final String label;
  final String? value;

  /// Custom value widget (switch, chip…) instead of [value].
  final Widget? child;
  final IconData? icon;
  final Color? iconColor;
  final bool dense;
  final bool divider;

  /// Shown muted when [value] is empty.
  final String? emptyText;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final v = (value ?? '').trim();
    final empty = child == null && v.isEmpty;
    final labelSize = dense ? 11.5 : 12.5;
    final valueSize = dense ? 12.0 : 13.5;
    return Container(
      padding: padding ?? EdgeInsets.symmetric(vertical: dense ? 7 : 13),
      decoration: divider
          ? const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.divider)),
            )
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: dense ? 16 : 18,
              color: iconColor ?? AppColors.primary,
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            flex: 2,
            child: BrioText(
              label,
              style: TextStyle(
                fontSize: labelSize,
                height: 1.3,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: child != null
                ? Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: child,
                  )
                : BrioText(
                    empty ? (emptyText ?? '—') : v,
                    softWrap: true,
                    style: TextStyle(
                      fontSize: valueSize,
                      height: 1.3,
                      fontWeight: empty ? FontWeight.w500 : FontWeight.w700,
                      color: empty
                          ? AppColors.textMuted
                          : AppColors.textPrimary,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Label that never splits a word in half (UAT V2-004).
///
/// Wraps at spaces up to [maxLines]; if a single word (e.g. "Configuración",
/// "Notificaciones") is wider than the space, the text shrinks just enough
/// for that word to fit, down to [minScale] of the original size.
class BrioFitText extends StatelessWidget {
  const BrioFitText(
    this.text, {
    super.key,
    required this.style,
    this.maxLines = 2,
    this.textAlign = TextAlign.center,
    this.minScale = .72,
  });

  final String text;
  final TextStyle style;
  final int maxLines;
  final TextAlign textAlign;
  final double minScale;

  @override
  Widget build(BuildContext context) {
    final shown = translateUi(text);
    return LayoutBuilder(
      builder: (context, c) {
        var effective = DefaultTextStyle.of(context).style.merge(style);
        if (c.maxWidth.isFinite && c.maxWidth > 0) {
          final scaler = MediaQuery.textScalerOf(context);
          double widest = 0;
          for (final word in shown.split(RegExp(r'\s+'))) {
            if (word.isEmpty) continue;
            final tp = TextPainter(
              text: TextSpan(text: word, style: effective),
              textDirection: Directionality.of(context),
              textScaler: scaler,
              maxLines: 1,
            )..layout();
            if (tp.width > widest) widest = tp.width;
          }
          if (widest > c.maxWidth) {
            final scale = (c.maxWidth / widest).clamp(minScale, 1.0);
            effective = effective.copyWith(
              fontSize: (effective.fontSize ?? 14) * scale * .98,
            );
          }
        }
        return Text(
          shown,
          style: effective,
          maxLines: maxLines,
          softWrap: true,
          overflow: TextOverflow.ellipsis,
          textAlign: textAlign,
        );
      },
    );
  }
}

/// Button label on one line that shrinks instead of breaking a word
/// (UAT V2-004). Same arguments as Text so it can replace it in buttons.
class BrioOneLine extends StatelessWidget {
  const BrioOneLine(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.overflow,
    this.maxLines,
    this.softWrap,
  });

  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final TextOverflow? overflow;
  final int? maxLines;
  final bool? softWrap;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(translateUi(data), style: style, maxLines: 1, softWrap: false),
  );
}
