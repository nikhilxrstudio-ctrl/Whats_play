import 'package:flutter/material.dart';

class AppColors {
  /// Updated by [ThemeService] whenever the user switches Dark / Light / System.
  static bool isDark = true;

  // Dynamic Neutral Surfaces (switches cleanly between Dark and Light mode)
  static Color get background =>
      isDark ? const Color(0xFF0A0A0A) : const Color(0xFFF5F6F8);
  static Color get surface =>
      isDark ? const Color(0xFF121212) : const Color(0xFFFFFFFF);
  static Color get surfaceLight =>
      isDark ? const Color(0xFF242424) : const Color(0xFFECEEF2);
  static Color get surfaceHighlight =>
      isDark ? const Color(0xFF2A2A2A) : const Color(0xFFE0E4EA);
  static Color get cardBorder =>
      isDark ? const Color(0xFF1E1E1E) : const Color(0xFFDDE1E7);
  static Color get bottomBar =>
      isDark ? const Color(0xFF101010) : const Color(0xFFFFFFFF);

  // Primary Accent (identical across Dark & Light themes)
  static const Color primary = Color(0xFF1ED760);
  static const Color primaryLight = Color(0xFF22E56B);
  static const Color primaryDark = Color(0xFF1AA34A);
  static const Color accent = Color(0xFF1ED760);

  // Status Colors
  static const Color statusSuccess = Color(0xFF1ED760);
  static Color get statusSuccessBg =>
      isDark ? const Color(0xFF0F381D) : const Color(0xFFE4F8EB);
  static const Color statusWarning = Color(0xFFFFA500);
  static const Color statusError = Color(0xFFE91429);
  static Color get statusErrorBg =>
      isDark ? const Color(0xFF4A1218) : const Color(0xFFFCE8EA);

  // Typography
  static Color get textPrimary =>
      isDark ? const Color(0xFFFFFFFF) : const Color(0xFF111315);
  static Color get textSecondary =>
      isDark ? const Color(0xFFB3B3B3) : const Color(0xFF555D66);
  static Color get textMuted =>
      isDark ? const Color(0xFF727272) : const Color(0xFF8A929C);

  // Audio Status
  static const Color audioFull = Color(0xFF1ED760);
  static const Color audioPreview = Color(0xFFFFA500);
  static Color get audioNone =>
      isDark ? const Color(0xFF727272) : const Color(0xFF8A929C);
}
