import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/app_colors.dart';

class AppThemeOption {
  final ThemeMode mode;
  final String key;
  final String label;
  final String subtitle;
  final IconData icon;

  const AppThemeOption({
    required this.mode,
    required this.key,
    required this.label,
    required this.subtitle,
    required this.icon,
  });
}

class ThemeService extends GetxService with WidgetsBindingObserver {
  static ThemeService get to => Get.find<ThemeService>();

  static const String _kThemePrefKey = 'app_theme_mode';

  static const List<AppThemeOption> availableThemes = [
    AppThemeOption(
      mode: ThemeMode.dark,
      key: 'dark',
      label: 'Dark',
      subtitle: 'Deep black signature theme',
      icon: Icons.dark_mode_rounded,
    ),
    AppThemeOption(
      mode: ThemeMode.light,
      key: 'light',
      label: 'Light',
      subtitle: 'Clean bright surface with green accents',
      icon: Icons.light_mode_rounded,
    ),
    AppThemeOption(
      mode: ThemeMode.system,
      key: 'system',
      label: 'System',
      subtitle: 'Match your device appearance',
      icon: Icons.brightness_auto_rounded,
    ),
  ];

  final Rx<ThemeMode> selectedThemeMode = ThemeMode.dark.obs;

  bool get isDark {
    final mode = selectedThemeMode.value;
    if (mode == ThemeMode.dark) return true;
    if (mode == ThemeMode.light) return false;
    return PlatformDispatcher.instance.platformBrightness == Brightness.dark;
  }

  AppThemeOption get currentOption {
    return availableThemes.firstWhere(
      (t) => t.mode == selectedThemeMode.value,
      orElse: () => availableThemes.first,
    );
  }

  Future<ThemeService> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_kThemePrefKey);
      if (saved != null) {
        final match = availableThemes.firstWhereOrNull((t) => t.key == saved);
        if (match != null) {
          selectedThemeMode.value = match.mode;
        }
      }
    } catch (e) {
      debugPrint('[ThemeService] Load theme preference error: $e');
    }
    AppColors.isDark = isDark;
    _applySystemOverlayStyle();
    WidgetsBinding.instance.addObserver(this);
    return this;
  }

  void _applySystemOverlayStyle() {
    final dark = AppColors.isDark;
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness:
            dark ? Brightness.light : Brightness.dark,
      ),
    );
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }

  @override
  void didChangePlatformBrightness() {
    if (selectedThemeMode.value == ThemeMode.system) {
      final nextDark =
          PlatformDispatcher.instance.platformBrightness == Brightness.dark;
      if (AppColors.isDark != nextDark) {
        AppColors.isDark = nextDark;
        Get.forceAppUpdate();
      }
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (selectedThemeMode.value == mode && AppColors.isDark == isDark) return;
    selectedThemeMode.value = mode;
    AppColors.isDark = isDark;
    _applySystemOverlayStyle();
    final option = currentOption;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kThemePrefKey, option.key);
    } catch (e) {
      debugPrint('[ThemeService] Save theme preference error: $e');
    }
    Get.changeThemeMode(mode);
    Get.forceAppUpdate();
  }
}
