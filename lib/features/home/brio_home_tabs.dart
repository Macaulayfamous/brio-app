import 'package:flutter/material.dart';

import '../../core/localization/app_locale.dart';
import '../../core/theme/app_colors.dart';
import '../shop/screens/shop_feed_screen.dart';
import '../shop/widgets/shop_ui.dart';
import 'events_tab.dart';

/// RF-005: Home has three tabs, Community, Events and BRIO Shop, switched
/// without leaving the main screen. Each tab keeps its scroll and data.
class BrioHomeTabs extends StatefulWidget {
  const BrioHomeTabs({super.key, required this.community});

  /// Builds the Community feed with the shared tab bar in its header.
  final Widget Function(Widget tabs) community;

  @override
  State<BrioHomeTabs> createState() => _BrioHomeTabsState();
}

class _BrioHomeTabsState extends State<BrioHomeTabs> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final tabs = BrioHomeTabBar(index: _index, onChanged: (i) => setState(() => _index = i));
    return IndexedStack(
      index: _index,
      children: [
        widget.community(tabs),
        EventsTab(tabs: tabs),
        ShopFeedScreen(tabs: tabs),
      ],
    );
  }
}

class BrioHomeTabBar extends StatelessWidget {
  const BrioHomeTabBar({super.key, required this.index, required this.onChanged});

  static const double height = 46;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final labels = [tr('Community', 'Comunidad'), tr('Events', 'Eventos'), 'BRIMX Shop'];
    return Container(
      height: height,
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: Row(children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: InkWell(
              onTap: () => onChanged(i),
              child: Stack(alignment: Alignment.center, children: [
                Text(
                  labels[i],
                  maxLines: 1,
                  style: shopText(13.5, weight: i == index ? FontWeight.w700 : FontWeight.w500,
                      color: i == index ? ShopColors.navy : ShopColors.muted),
                ),
                Positioned(
                  bottom: 0, left: 22, right: 22,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    height: 2.5,
                    decoration: BoxDecoration(
                      color: i == index ? ShopColors.gold : Colors.transparent,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// Same top bar as Community: BRIO mark and wordmark, actions, then the tabs.
class BrioHomeHeader extends StatelessWidget {
  const BrioHomeHeader({super.key, required this.tabs, this.actions = const []});

  final Widget tabs;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => SliverAppBar(
    pinned: true,
    toolbarHeight: 62,
    titleSpacing: 18,
    automaticallyImplyLeading: false,
    backgroundColor: AppColors.white,
    surfaceTintColor: AppColors.white,
    title: Row(children: [
      Image.asset('assets/branding/brio_mark.png', width: 30, height: 30, fit: BoxFit.contain),
      const SizedBox(width: 10),
      Text('BRIMX', style: shopText(21, weight: FontWeight.w900, color: AppColors.primary, spacing: 1.6)),
    ]),
    actions: [...actions, const SizedBox(width: 10)],
    bottom: PreferredSize(preferredSize: const Size.fromHeight(BrioHomeTabBar.height), child: tabs),
  );
}

/// Round icon button used in the home header.
class BrioHeaderButton extends StatelessWidget {
  const BrioHeaderButton({super.key, required this.icon, required this.tooltip, required this.onTap, this.badge = 0});
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: InkResponse(
      onTap: onTap,
      radius: 24,
      child: SizedBox(
        width: 42, height: 42,
        child: Stack(alignment: Alignment.center, children: [
          Icon(icon, size: 23, color: ShopColors.navy),
          if (badge > 0)
            Positioned(
              top: 7, right: 6,
              child: Container(
                constraints: const BoxConstraints(minWidth: 16),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(color: ShopColors.gold, borderRadius: BorderRadius.circular(10)),
                child: Text(badge > 9 ? '9+' : '$badge', textAlign: TextAlign.center,
                    style: shopText(9.5, weight: FontWeight.w800, color: ShopColors.navy)),
              ),
            ),
        ]),
      ),
    ),
  );
}
