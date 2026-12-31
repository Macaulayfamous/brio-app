import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

import '../localization/app_locale.dart';

class BrioLogo extends StatelessWidget {
  const BrioLogo({this.width = 132, this.onDarkBackground = false, super.key});

  final double width;
  final bool onDarkBackground;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'BRIMX',
      child: SizedBox(
        width: width,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/branding/brio_mark.png',
              width: width * 0.68,
              height: width * 0.68,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
              errorBuilder: (context, error, stackTrace) {
                return Container(
                  width: width * 0.62,
                  height: width * 0.62,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.gold,
                    borderRadius: BorderRadius.circular(width * 0.16),
                  ),
                  child: BrioText(
                    'B',
                    style: TextStyle(
                      color: AppColors.blueDark,
                      fontSize: width * 0.38,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                );
              },
            ),
            SizedBox(height: width * 0.035),
            BrioText(
              'BRIMX',
              style: TextStyle(
                color: onDarkBackground ? AppColors.white : AppColors.blueDark,
                fontSize: width * 0.205,
                fontWeight: FontWeight.w900,
                letterSpacing: width * 0.018,
                height: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
