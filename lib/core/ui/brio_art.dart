import '../localization/app_locale.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// BRIO brand art: sweeping gold light streaks over the blue panel.
///
/// UAT V2: the art must not be boxing-only (no ring, no gloves), and every
/// blue panel carries some gold. Drawn in code so it stays sharp at every
/// size and never stretches.
class BrioLineArt extends StatelessWidget {
  const BrioLineArt({
    super.key,
    this.color = Colors.white,
    this.opacity = .22,
    this.motif = BrioArtMotif.ring,
    this.alignment = Alignment.center,
  });

  /// Kept for old call sites; the streaks always use the brand gold.
  final Color color;

  /// 0–1 strength. Hero panels use the default; quiet backgrounds go lower.
  final double opacity;
  final BrioArtMotif motif;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    if (motif == BrioArtMotif.empty) {
      // Empty states: the BRIO B, quietly, instead of a sport picture.
      return IgnorePointer(
        child: Center(
          child: Opacity(
            opacity: opacity.clamp(.15, 1),
            child: const FractionallySizedBox(
              widthFactor: .78,
              heightFactor: .78,
              child: BrioMark(),
            ),
          ),
        ),
      );
    }
    final strength = (opacity / .22).clamp(.3, 1.6);
    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: _GoldStreakPainter(
          strength: motif == BrioArtMotif.belt ? strength * .7 : strength,
          alignment: alignment,
        ),
      ),
    );
  }
}

/// ring / gloves: full hero streaks (names kept so existing screens compile)
/// belt: quieter streaks for cards and forms
/// empty: the BRIO B for empty states
enum BrioArtMotif { ring, gloves, belt, empty }

/// The official BRIO B (blue + gold), centred and never stretched.
class BrioMark extends StatelessWidget {
  const BrioMark({super.key, this.size});
  final double? size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/branding/brio_mark.png',
    width: size,
    height: size,
    fit: BoxFit.contain,
    filterQuality: FilterQuality.high,
  );
}

class _GoldStreakPainter extends CustomPainter {
  _GoldStreakPainter({required this.strength, required this.alignment});

  final double strength;
  final Alignment alignment;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width;
    final h = size.height;
    canvas.save();
    canvas.clipRect(Offset.zero & size);

    // Soft blue light from the top right, so the panel isn't a flat box.
    final glowCentre = Offset(w * (.82 + alignment.x * .1), h * .05);
    canvas.drawCircle(
      glowCentre,
      math.max(w, h) * .75,
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                AppColors.blue.withValues(alpha: .55 * strength.clamp(0, 1)),
                AppColors.blue.withValues(alpha: 0),
              ],
            ).createShader(
              Rect.fromCircle(center: glowCentre, radius: math.max(w, h) * .75),
            ),
    );

    // Gold streaks sweep from lower left to upper right.
    final streaks = <(double, double, double, double)>[
      // startY, endY, bend, width
      (.98, .18, -.30, 3.2),
      (1.10, .34, -.22, 1.6),
      (.86, .02, -.36, 1.0),
    ];
    for (final (sy, ey, bend, width) in streaks) {
      final path = Path()
        ..moveTo(-w * .05, h * sy)
        ..cubicTo(
          w * .30,
          h * (sy + bend),
          w * .62,
          h * (ey - bend * .4),
          w * 1.05,
          h * ey,
        );
      final rect = Rect.fromLTWH(0, 0, w, h);
      final shader = LinearGradient(
        colors: [
          AppColors.brandGold.withValues(alpha: 0),
          AppColors.brandGold.withValues(alpha: .85 * strength.clamp(0, 1)),
          AppColors.brandGoldLight.withValues(alpha: strength.clamp(0, 1)),
          AppColors.brandGold.withValues(alpha: 0),
        ],
        stops: const [0, .45, .7, 1],
      ).createShader(rect);
      // Glow underneath, then the crisp line on top.
      canvas.drawPath(
        path,
        Paint()
          ..shader = shader
          ..style = PaintingStyle.stroke
          ..strokeWidth = width * 4
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
      canvas.drawPath(
        path,
        Paint()
          ..shader = shader
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round,
      );
    }

    // A few small gold sparks along the main streak.
    final spark = Paint()
      ..color = AppColors.brandGoldLight.withValues(
        alpha: .8 * strength.clamp(0, 1),
      );
    for (final (x, y, r) in const [
      (.58, .44, 1.6),
      (.72, .30, 1.1),
      (.86, .22, 1.4),
      (.44, .58, 1.0),
    ]) {
      canvas.drawCircle(Offset(w * x, h * y), r, spark);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GoldStreakPainter old) =>
      old.strength != strength || old.alignment != alignment;
}

/// Blue hero panel with the gold streaks behind its child.
class BrioArtPanel extends StatelessWidget {
  const BrioArtPanel({
    super.key,
    required this.child,
    this.motif = BrioArtMotif.ring,
    this.padding = const EdgeInsets.fromLTRB(20, 20, 20, 22),
    this.radius = 0,
    this.artAlignment = Alignment.center,
  });

  final Widget child;
  final BrioArtMotif motif;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Alignment artAlignment;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: DecoratedBox(
      decoration: const BoxDecoration(gradient: brioHeroGradient),
      child: Stack(
        children: [
          Positioned.fill(
            child: BrioLineArt(motif: motif, alignment: artAlignment),
          ),
          Padding(padding: padding, child: child),
        ],
      ),
    ),
  );
}

/// Deep navy → BRIO blue, the base of every hero panel.
const LinearGradient brioHeroGradient = LinearGradient(
  begin: Alignment(-.6, -1),
  end: Alignment(.6, 1),
  colors: [AppColors.navy, AppColors.primary],
);

/// Small "B BRIO" lockup for panels (white text, official mark).
class BrioPanelLogo extends StatelessWidget {
  const BrioPanelLogo({super.key, this.height = 26});
  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'BRIMX',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        BrioMark(size: height),
        SizedBox(width: height * .3),
        BrioText(
          'BRIMX',
          style: TextStyle(
            color: Colors.white,
            fontSize: height * .72,
            fontWeight: FontWeight.w900,
            letterSpacing: height * .06,
            height: 1,
          ),
        ),
      ],
    ),
  );
}

/// The B mark inside a glowing gold ring, for the welcome hero (UAT V2-002:
/// the brand mark replaces the boxing ring art). Centred, never stretched.
class BrioMarkHalo extends StatelessWidget {
  const BrioMarkHalo({super.key, this.size = 170});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(child: CustomPaint(painter: _HaloPainter())),
        BrioMark(size: size * .5),
      ],
    ),
  );
}

class _HaloPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 6;
    // Deep disc so the B sits on a calm background.
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          // Slightly lighter centre so the blue half of the B stays clear.
          colors: [
            const Color(0xFF1A3AA6).withValues(alpha: .9),
            AppColors.navy.withValues(alpha: .55),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    final rect = Rect.fromCircle(center: c, radius: r);
    final sweep = SweepGradient(
      colors: [
        AppColors.brandGold.withValues(alpha: 0),
        AppColors.brandGold,
        AppColors.brandGoldLight,
        AppColors.brandGold.withValues(alpha: 0),
      ],
      stops: const [0, .35, .55, .9],
      transform: const GradientRotation(-math.pi / 1.4),
    ).createShader(rect);
    // Soft glow, then the crisp gold ring on top.
    canvas.drawArc(
      rect,
      -math.pi * .95,
      math.pi * 1.55,
      false,
      Paint()
        ..shader = sweep
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawArc(
      rect,
      -math.pi * .95,
      math.pi * 1.55,
      false,
      Paint()
        ..shader = sweep
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _HaloPainter old) => false;
}
