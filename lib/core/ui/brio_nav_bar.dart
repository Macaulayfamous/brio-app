import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../localization/app_locale.dart';
import '../theme/app_colors.dart';

/// One tab in [BrioNavBar].
class BrioNavItem {
  const BrioNavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    this.badge = 0,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;

  /// Small red count on the icon (0 hides it).
  final int badge;
}

/// GT-UAT-001: bottom navigation whose labels always stay on ONE line.
///
/// Material's NavigationBar wraps a long label ("Aprobaciones") and leaves a
/// letter on its own line. Here every label shrinks just enough to fit its
/// tab instead, icons and labels stay centred and aligned, and the device
/// text size is still respected up to the space available.
class BrioNavBar extends StatelessWidget {
  const BrioNavBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<BrioNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    // Larger device text sizes get a taller label row (up to a limit).
    final labelHeight = MediaQuery.textScalerOf(context).scale(14).clamp(14.0, 20.0);
    return Material(
      color: AppColors.white,
      child: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.divider)),
        ),
        padding: EdgeInsets.only(bottom: bottom, top: 6),
        child: SizedBox(
          height: 44 + labelHeight,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: _Tab(
                    labelHeight: labelHeight,
                    item: items[i],
                    selected: i == selectedIndex,
                    onTap: () => onSelected(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.item,
    required this.selected,
    required this.onTap,
    required this.labelHeight,
  });

  final BrioNavItem item;
  final double labelHeight;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.brandGoldDeep : AppColors.textSecondary;
    final label = translateUi(item.label);
    final count = item.badge;
    Widget icon = Icon(
      selected ? item.selectedIcon : item.icon,
      color: color,
      size: 23,
    );
    if (count > 0) {
      icon = Badge(
        label: Text(
          count > 99 ? '99+' : '$count',
          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
        ),
        backgroundColor: const Color(0xFFD93025),
        textColor: Colors.white,
        offset: const Offset(6, -4),
        child: icon,
      );
    }
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        highlightShape: BoxShape.rectangle,
        containedInkWell: true,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 56,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? AppColors.brandGoldSoft : Colors.transparent,
                borderRadius: BorderRadius.circular(15),
              ),
              child: icon,
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: SizedBox(
                height: labelHeight,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    style: GoogleFonts.montserrat(
                      color: color,
                      fontSize: 10.5,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
