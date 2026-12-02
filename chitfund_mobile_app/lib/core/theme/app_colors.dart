import 'package:flutter/material.dart';

/// Exact Light & Obsidian Dark design tokens extracted from frontend/src/index.css & Tailwind classes.
class AppColors {
  AppColors._();

  // Light Mode Surfaces
  static const Color lightBg = Color(0xFFF8FAFC); // slate-50
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightCardGlass = Color(0xF2FFFFFF); // rgba(255,255,255,0.95)
  static const Color lightWell = Color(0xFFF1F5F9); // slate-100
  static const Color lightBorder = Color(0xFFE2E8F0); // slate-200
  static const Color lightBorderSubtle = Color(0xFFF1F5F9); // slate-100

  // Obsidian Dark Mode Surfaces (index.css)
  static const Color darkBg = Color(0xFF080B12); // html.dark
  static const Color darkLayoutBg = Color(0xFF070B14); // AdminLayout / FinLend dark bg
  static const Color darkCard = Color(0xFF0D131F); // glass-panel / card surface
  static const Color darkSlateCard = Color(0xFF0F172A); // slate-900 / native StatusBar dark
  static const Color darkSidebar = Color(0xFF0C1220); // Sidebar / BottomNav
  static const Color darkWell = Color(0xFF121826); // inner wells
  static const Color darkSlateHover = Color(0xFF161F31); // dark bg-slate-100/200 override
  static const Color darkInputFill = Color(0xFF0B101B);
  static const Color darkInputBorder = Color(0xFF1E283D);
  static const Color darkBorder = Color(0x0FFFFFFF); // rgba(255,255,255,0.06)
  static const Color darkNavBorder = Color(0x17FFFFFF); // rgba(255,255,255,0.09)
  static const Color darkModalBorder = Color(0x1FFFFFFF); // rgba(255,255,255,0.12)

  // Typography
  static const Color lightTextPrimary = Color(0xFF0F172A); // slate-900
  static const Color lightTextBody = Color(0xFF1E293B); // slate-800
  static const Color lightTextSecondary = Color(0xFF475569); // slate-600
  static const Color lightTextMuted = Color(0xFF64748B); // slate-500
  static const Color lightTextSubtle = Color(0xFF94A3B8); // slate-400

  static const Color darkTextPrimary = Color(0xFFFFFFFF);
  static const Color darkTextBody = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFFE2E8F0);
  static const Color darkTextMuted = Color(0xFF94A3B8);

  // Brand & Semantic Accents (Light & Dark bright variants)
  static const Color blue600 = Color(0xFF2563EB);
  static const Color blue700 = Color(0xFF1D4ED8);
  static const Color blue500 = Color(0xFF3B82F6);
  static const Color blue400 = Color(0xFF60A5FA);
  static const Color blue300 = Color(0xFF93C5FD);
  static const Color blue50 = Color(0xFFEFF6FF);

  static const Color emerald600 = Color(0xFF059669);
  static const Color emerald500 = Color(0xFF10B981);
  static const Color emerald400 = Color(0xFF34D399);
  static const Color emerald300 = Color(0xFF6EE7B7);
  static const Color emerald50 = Color(0xFFECFDF5);

  static const Color teal600 = Color(0xFF0D9488);
  static const Color teal400 = Color(0xFF2DD4BF);
  static const Color teal300 = Color(0xFF5EEAD4);

  static const Color indigo600 = Color(0xFF4F46E5);
  static const Color indigo500 = Color(0xFF6366F1);
  static const Color indigo400 = Color(0xFF818CF8);
  static const Color indigo300 = Color(0xFFA5B4FC);
  static const Color indigo50 = Color(0xFFEEF2FF);

  static const Color purple600 = Color(0xFF9333EA);
  static const Color purple500 = Color(0xFFA855F7);
  static const Color purple400 = Color(0xFFA78BFA);
  static const Color purple300 = Color(0xFFC4B5FD);

  static const Color amber600 = Color(0xFFD97706);
  static const Color amber500 = Color(0xFFF59E0B);
  static const Color amber400 = Color(0xFFFACC15);
  static const Color amber300 = Color(0xFFFDE047);

  static const Color rose600 = Color(0xFFE11D48);
  static const Color rose500 = Color(0xFFF43F5E);
  static const Color red600 = Color(0xFFDC2626);
  static const Color rose400 = Color(0xFFFB7185);
  static const Color rose300 = Color(0xFFFDA4AF);

  static const Color sky600 = Color(0xFF0284C7);
  static const Color sky500 = Color(0xFF0EA5E9);
  static const Color sky300 = Color(0xFF7DD3FC);

  static const Color cyan600 = Color(0xFF0891B2);
  static const Color cyan400 = Color(0xFF22D3EE);

  static const Color violet600 = Color(0xFF7C3AED);
  static const Color violet400 = Color(0xFFA78BFA);

  static const Color orange500 = Color(0xFFF97316);
  static const Color orange600 = Color(0xFFEA580C);
}
