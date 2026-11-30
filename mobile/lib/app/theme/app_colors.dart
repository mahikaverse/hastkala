import 'package:flutter/material.dart';

/// RackAI Design System - Color Palette
/// New premium pastel palette
abstract final class AppColors {
  // ── New Palette ───────────────────────────────────────────────
  static const Color frenchPorcelain = Color(0xFFF5F4F7);
  static const Color hudson         = Color(0xFFEBDBD3);
  static const Color penna          = Color(0xFFBAC8E0);
  static const Color countryRubble  = Color(0xFFD0BEA3);
  static const Color farmersMarket  = Color(0xFF8F917C);
  static const Color umbra          = Color(0xFF1F1F1F);
  static const Color verifiedBlue   = Color(0xFF3897F0);

  // ── Card Color Palette (for multi-color card rotation) ────────
  static const List<Color> cardColors = [penna, hudson, countryRubble, farmersMarket];

  // ── Semantic mappings ─────────────────────────────────────────
  static const Color background       = frenchPorcelain;
  static const Color surface          = Color(0xFFFFFFFF);
  static const Color surfaceVariant   = hudson;

  static const Color textPrimary      = umbra;
  static const Color textSecondary    = Color(0xFF5A5A5A);
  static const Color textOnDark       = frenchPorcelain;
  static const Color textOnPrimary    = frenchPorcelain;

  static const Color divider          = Color(0xFFDDD9E3);
  static const Color border           = Color(0xFFCDCAD5);
  static const Color borderLight      = Color(0xFFE5E3EA);

  static const Color error            = Color(0xFFB3261E);
  static const Color success          = Color(0xFF4A6741);
  static const Color warning          = Color(0xFF8F917C);
  static const Color info             = penna;

  // ── Legacy aliases (keep old names so existing code compiles) ─
  static const Color brown            = umbra;
  static const Color terracotta       = umbra;
  static const Color mustardGold      = farmersMarket;
  static const Color oliveGreen       = farmersMarket;
  static const Color cream            = frenchPorcelain;
  static const Color warmBeige        = hudson;
  static const Color charcoal         = umbra;

  static const Color brownLight       = Color(0xFF3D3D3D);
  static const Color brownDark        = umbra;
  static const Color terracottaLight  = farmersMarket;
  static const Color terracottaDark   = umbra;
  static const Color mustardGoldLight = countryRubble;
  static const Color mustardGoldDark  = farmersMarket;
  static const Color oliveGreenLight  = countryRubble;
  static const Color oliveGreenDark   = farmersMarket;
}
