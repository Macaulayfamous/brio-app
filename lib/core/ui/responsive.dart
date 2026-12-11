import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Responsive rules used across the whole app.
///
/// * Phones use the full width.
/// * Tablets and wide windows show the app in a centred column of at most
///   [kBrioMaxAppWidth], with the soft page colour either side, so nothing is
///   stretched edge to edge on a 10-inch screen.
/// * Reading content (feed, profile posts) is capped at [kBrioMaxContentWidth]
///   inside that column.
/// * Very large system font sizes are capped so layouts never break.
const double kBrioMaxAppWidth = 820;
const double kBrioMaxContentWidth = 640;
const double kBrioMaxTextScale = 1.3;

class BrioResponsiveFrame extends StatelessWidget {
  const BrioResponsiveFrame({super.key, required this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final scaler = media.textScaler.clamp(
      minScaleFactor: 1,
      maxScaleFactor: kBrioMaxTextScale,
    );
    final content = child ?? const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final full = constraints.maxWidth;
        if (full <= kBrioMaxAppWidth) {
          return MediaQuery(
            data: media.copyWith(textScaler: scaler),
            child: content,
          );
        }
        // Wide: centre a column and tell every screen its real width, so
        // anything sized from MediaQuery lays out for the column, not the
        // whole tablet.
        final side = (full - kBrioMaxAppWidth) / 2;
        return ColoredBox(
          color: AppColors.background,
          child: Center(
            child: SizedBox(
              width: kBrioMaxAppWidth,
              child: MediaQuery(
                data: media.copyWith(
                  textScaler: scaler,
                  size: Size(kBrioMaxAppWidth, media.size.height),
                  padding: media.padding.copyWith(
                    left: (media.padding.left - side).clamp(0, 999).toDouble(),
                    right: (media.padding.right - side)
                        .clamp(0, 999)
                        .toDouble(),
                  ),
                  viewPadding: media.viewPadding.copyWith(
                    left: (media.viewPadding.left - side)
                        .clamp(0, 999)
                        .toDouble(),
                    right: (media.viewPadding.right - side)
                        .clamp(0, 999)
                        .toDouble(),
                  ),
                ),
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    border: Border.symmetric(
                      vertical: BorderSide(color: AppColors.divider),
                    ),
                  ),
                  child: content,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Horizontal padding that keeps reading content at most [maxWidth] wide.
double brioContentInset(
  BuildContext context, {
  double base = 0,
  double maxWidth = kBrioMaxContentWidth,
}) {
  final width = MediaQuery.sizeOf(context).width;
  final extra = (width - maxWidth) / 2;
  return extra > base ? extra : base;
}

/// Centres [child] and caps its width (forms, settings, lists).
class BrioMaxWidth extends StatelessWidget {
  const BrioMaxWidth({
    super.key,
    required this.child,
    this.maxWidth = kBrioMaxContentWidth,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}
