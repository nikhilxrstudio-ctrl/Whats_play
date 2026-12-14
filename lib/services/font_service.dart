import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppFontOption {
  final String fontFamily;
  final String displayName;
  final String tagline;
  final String badge;

  const AppFontOption({
    required this.fontFamily,
    required this.displayName,
    required this.tagline,
    required this.badge,
  });
}

class FontService extends GetxService {
  static FontService get to => Get.find<FontService>();

  static const String _kFontPrefKey = 'app_font_family';

  static const List<AppFontOption> availableFonts = [
    AppFontOption(
      fontFamily: 'Roboto',
      displayName: 'Roboto',
      tagline: 'Clean, balanced & classic Android standard',
      badge: 'Default',
    ),
    AppFontOption(
      fontFamily: 'Poppins',
      displayName: 'Poppins',
      tagline: 'Modern geometric sans for crisp music titles',
      badge: 'Trending',
    ),
    AppFontOption(
      fontFamily: 'Plus Jakarta Sans',
      displayName: 'Plus Jakarta Sans',
      tagline: 'Sleek editorial look with smooth readability',
      badge: 'Modern',
    ),
    AppFontOption(
      fontFamily: 'Outfit',
      displayName: 'Outfit',
      tagline: 'Contemporary rounded style, soft & clean',
      badge: 'Stylish',
    ),
    AppFontOption(
      fontFamily: 'Kalam',
      displayName: 'Kalam',
      tagline: 'Expressive handwritten pen-writing feel',
      badge: 'Writing',
    ),
    AppFontOption(
      fontFamily: 'Caveat',
      displayName: 'Caveat',
      tagline: 'Natural flowing brush-pen handwriting',
      badge: 'Writing',
    ),
    AppFontOption(
      fontFamily: 'Patrick Hand',
      displayName: 'Patrick Hand',
      tagline: 'Neat & super-readable hand-printed style',
      badge: 'Writing',
    ),
    AppFontOption(
      fontFamily: 'Dancing Script',
      displayName: 'Dancing Script',
      tagline: 'Stylish cursive script for a lyrical vibe',
      badge: 'Cursive',
    ),
    AppFontOption(
      fontFamily: 'Montserrat',
      displayName: 'Montserrat',
      tagline: 'Bold & iconic urban music-poster sans',
      badge: 'Popular',
    ),
    AppFontOption(
      fontFamily: 'Nunito',
      displayName: 'Nunito',
      tagline: 'Friendly rounded geometric sans, soft & warm',
      badge: 'Rounded',
    ),
    AppFontOption(
      fontFamily: 'Space Grotesk',
      displayName: 'Space Grotesk',
      tagline: 'Futuristic tech-inspired display sans',
      badge: 'Tech',
    ),
    AppFontOption(
      fontFamily: 'Playfair Display',
      displayName: 'Playfair Display',
      tagline: 'Classic high-contrast editorial serif',
      badge: 'Serif',
    ),
    AppFontOption(
      fontFamily: 'Pacifico',
      displayName: 'Pacifico',
      tagline: 'Smooth retro brush script with personality',
      badge: 'Script',
    ),
    AppFontOption(
      fontFamily: 'JetBrains Mono',
      displayName: 'JetBrains Mono',
      tagline: 'Crisp studio monospace for a minimal vibe',
      badge: 'Mono',
    ),
  ];

  final RxString selectedFontFamily = 'Roboto'.obs;

  Future<FontService> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_kFontPrefKey);
      if (saved != null &&
          availableFonts.any((f) => f.fontFamily == saved)) {
        selectedFontFamily.value = saved;
      }
    } catch (e) {
      debugPrint('[FontService] Load font preference error: $e');
    }
    return this;
  }

  AppFontOption get currentOption {
    return availableFonts.firstWhere(
      (f) => f.fontFamily == selectedFontFamily.value,
      orElse: () => availableFonts.first,
    );
  }

  Future<void> setFontFamily(String fontFamily) async {
    if (selectedFontFamily.value == fontFamily) return;
    if (!availableFonts.any((f) => f.fontFamily == fontFamily)) return;

    selectedFontFamily.value = fontFamily;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kFontPrefKey, fontFamily);
    } catch (e) {
      debugPrint('[FontService] Save font preference error: $e');
    }
    Get.forceAppUpdate();
  }
}
