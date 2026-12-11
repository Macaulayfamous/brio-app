import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  /*
   * Main Brio identity
   */

  // BRIO blue is the primary application color. Black remains a supporting
  // accent for premium cards, media overlays and high-contrast typography.
  static const Color primary = Color(0xFF1238C8);

  static const Color primarySoft = Color(0xFFEEF2FF);

  static const Color blue = Color(0xFF1748F5);

  static const Color blueDark = Color(0xFF0A1E66);

  static const Color blueSoft = Color(0xFFEEF2FF);

  static const Color gold = Color(0xFFE0AD1D);

  /*
   * BRIO gold (UAT V2): taken from the gold half of the official B mark.
   * Used for accents only: art streaks, avatar rings, active tab/nav marks.
   * Body text never uses gold; brandGoldDeep is the only gold safe for
   * small text on white (about 5:1 contrast).
   */
  static const Color brandGold = Color(0xFFF2A900);

  static const Color brandGoldLight = Color(0xFFFFD15C);

  static const Color brandGoldDeep = Color(0xFF8F5B00);

  static const Color brandGoldSoft = Color(0xFFFFF3D6);

  // Legacy names kept so existing screens compile; values are navy-family.
  static const Color goldDark = Color(0xFF1238C8);

  static const Color goldSoft = Color(0xFFEEF2FF);

  static const Color goldBorder = Color(0xFFE4E9F2);

  /*
   * Backgrounds
   */

  static const Color background = Color(0xFFF6F8FC);

  static const Color surface = Color(0xFFFFFFFF);

  static const Color surfaceMuted = Color(0xFFF1F4FA);

  static const Color surfaceWarm = Color(0xFFFFFFFF);

  /*
   * Typography
   */

  static const Color textPrimary = Color(0xFF0B1730);

  static const Color textSecondary = Color(0xFF5B6880);

  static const Color textMuted = Color(0xFF9AA3B5);

  /*
   * Structure
   */

  static const Color border = Color(0xFFD6DDEA);

  static const Color divider = Color(0xFFE4E9F2);

  /*
   * Supporting accents
   */

  static const Color accentBlue = Color(0xFFEEF2FF);

  static const Color accentCream = Color(0xFFEEF2FF);

  static const Color accentGrey = Color(0xFFF1F4FA);

  /*
   * Status
   */

  static const Color success = Color(0xFF278457);

  static const Color successSoft = Color(0xFFE5F5EC);

  static const Color warning = Color(0xFF9A6B00);

  static const Color warningSoft = Color(0xFFFFF2CE);

  static const Color error = Color(0xFFC63E52);

  static const Color errorSoft = Color(0xFFFFEDEF);

  /// Deep navy used for hero panels and art backgrounds.
  static const Color navy = Color(0xFF0A1E66);

  static const Color white = Colors.white;

  static const Color black = Colors.black;
}
