import 'package:flutter/material.dart';

class AppColors {
  // ──   design tokens ──────────────────────────────────────────────────

  // Brand Greens ( : color/green, color/green-dark, color/green-tint)
  static const Color green = Color(0xFF3E6C2D);        // primary action green
  static const Color greenDark = Color(0xFF315923);    // heading accent
  static const Color greenTint = Color(0xFFEDF4E9);    // soft green bg

  // Legacy aliases (keep existing code working)
  static const Color primaryDark = Color(0xFF2E6330);
  static const Color primaryForest = Color(0xFF1E3F20);
  static const Color primaryDeepSpruce = Color(0xFF19381B);
  static const Color accentMint = Color(0xFFE8F2E6);
  static const Color accentLightGreen = Color(0xFFD9EED5);
  static const Color badgeGreenBg = Color(0xFFEBF6EA);
  static const Color badgeGreenText = Color(0xFF235C26);

  // Surfaces & Backgrounds ( : color/bg, color/white, color/line)
  static const Color background = Color(0xFFF4F6F4);   //   color/bg
  static const Color surface = Colors.white;            //   color/white
  static const Color line = Color(0xFFDDE4DF);          //   color/line (borders)
  static const Color cardBorder = Color(0xFFE5E7EB);
  static const Color inputBorder = Color(0xFFD1D5DB);
  static const Color inputBg = Color(0xFFFAFAFA);

  // Text ( : color/ink, color/muted)
  static const Color ink = Color(0xFF17231D);           //   color/ink (dark text)
  static const Color muted = Color(0xFF6C7771);         //   color/muted
  static const Color textPrimary = Color(0xFF111827);
  static const Color textSecondary = Color(0xFF4B5563);
  static const Color textMuted = Color(0xFF9CA3AF);

  // Status
  static const Color amberBg = Color(0xFFFFF8DF);
  static const Color amberText = Color(0xFF95600C);
  static const Color amberBorder = Color(0xFFF0D9AC);
  static const Color accessCardBg = Color(0xFFFFF9E6);
  static const Color accessCardBorder = Color(0xFFF0DDA0);
  static const Color accessIconBg = Color(0xFFF9E9AF);
  static const Color chipGreenBg = Color(0xFFE9F5ED);
  static const Color chipGreenText = Color(0xFF28704F);
  static const Color switchBg = Color(0xFFE8ECE9);
  static const Color dangerOutline = Color(0xFFEFCFCC);
  static const Color warningBg = Color(0xFFFEF3C7);
  static const Color warningText = Color(0xFF92400E);
  static const Color warningBorder = Color(0xFFFDE68A);
  static const Color dangerBg = Color(0xFFFEE2E2);
  static const Color dangerText = Color(0xFFB91C1C);
  static const Color redBg = Color(0xFFFFF0EF);         //   color/red-bg
  static const Color red = Color(0xFFB23B3B);           //   color/red
  static const Color successBg = Color(0xFFDCFCE7);
  static const Color successText = Color(0xFF15803D);

  // Reconciliation Dark Card
  static const Color darkCardBg = Color(0xFF1E3F20);
  static const Color darkCardInput = Color(0xFF2D5730);
  static const Color darkCardButton = Color(0xFF86A389);
  static const Color darkCardButtonText = Color(0xFF112613);
}
