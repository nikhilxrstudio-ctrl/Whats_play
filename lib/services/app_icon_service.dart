import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Metadata for a selectable Android launcher icon style.
class AppIconOption {
  final String id;
  final String aliasName;
  final String displayName;
  final String tagline;
  final String badge;
  final String assetPath;

  const AppIconOption({
    required this.id,
    required this.aliasName,
    required this.displayName,
    required this.tagline,
    required this.badge,
    required this.assetPath,
  });
}

/// Manages switching between 5 unique Android launcher icons via activity aliases.
class AppIconService extends GetxService {
  static AppIconService get to => Get.find<AppIconService>();

  static const String _kIconPrefKey = 'app_launcher_icon_id';
  static const MethodChannel _channel = MethodChannel(
    'com.whatsplay.music.app/device_actions',
  );

  static const List<AppIconOption> availableIcons = [
    AppIconOption(
      id: 'default',
      aliasName: 'com.whatsplay.music.app.MainActivityDefault',
      displayName: 'Classic Emerald',
      tagline: 'Signature glowing green waveform badge',
      badge: 'Default',
      assetPath: 'assets/icons/app_logo.png',
    ),
    AppIconOption(
      id: 'vinyl',
      aliasName: 'com.whatsplay.music.app.MainActivityVinyl',
      displayName: 'Retro Vinyl',
      tagline: 'Deep charcoal disc with emerald groove glow',
      badge: 'Vinyl',
      assetPath: 'assets/icons/icon_vinyl.png',
    ),
    AppIconOption(
      id: 'minimal',
      aliasName: 'com.whatsplay.music.app.MainActivityMinimal',
      displayName: 'Minimal Light',
      tagline: 'Clean pearl-white squircle with emerald ring',
      badge: 'Minimal',
      assetPath: 'assets/icons/icon_minimal.png',
    ),
    AppIconOption(
      id: 'gold',
      aliasName: 'com.whatsplay.music.app.MainActivityGold',
      displayName: 'Midnight Gold',
      tagline: 'Obsidian black with brushed champagne gold',
      badge: 'Luxury',
      assetPath: 'assets/icons/icon_gold.png',
    ),
    AppIconOption(
      id: 'cyber',
      aliasName: 'com.whatsplay.music.app.MainActivityCyber',
      displayName: 'Cyber Neon',
      tagline: 'Vibrant cyan, magenta & emerald prism ring',
      badge: 'Neon',
      assetPath: 'assets/icons/icon_cyber.png',
    ),
    AppIconOption(
      id: 'crimson',
      aliasName: 'com.whatsplay.music.app.MainActivityCrimson',
      displayName: 'Crimson Pulse',
      tagline: 'Deep burgundy with glowing ruby waveform ring',
      badge: 'Bold',
      assetPath: 'assets/icons/icon_crimson.png',
    ),
    AppIconOption(
      id: 'ocean',
      aliasName: 'com.whatsplay.music.app.MainActivityOcean',
      displayName: 'Ocean Wave',
      tagline: 'Midnight teal with 3D aqua liquid soundwave',
      badge: 'Glass',
      assetPath: 'assets/icons/icon_ocean.png',
    ),
    AppIconOption(
      id: 'sunset',
      aliasName: 'com.whatsplay.music.app.MainActivitySunset',
      displayName: 'Sunset Coral',
      tagline: 'Warm plum with amber-to-coral gradient ring',
      badge: 'Warm',
      assetPath: 'assets/icons/icon_sunset.png',
    ),
  ];

  final RxString selectedIconId = 'default'.obs;

  Future<AppIconService> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_kIconPrefKey);
      if (saved != null && availableIcons.any((i) => i.id == saved)) {
        selectedIconId.value = saved;
      }
    } catch (e) {
      debugPrint('[AppIconService] Load preference error: $e');
    }
    return this;
  }

  AppIconOption get currentOption {
    return availableIcons.firstWhere(
      (i) => i.id == selectedIconId.value,
      orElse: () => availableIcons.first,
    );
  }

  /// Switches the Android launcher icon to [iconId] and persists the choice.
  Future<bool> setAppIcon(String iconId) async {
    if (selectedIconId.value == iconId) return true;
    final option = availableIcons.firstWhereOrNull((i) => i.id == iconId);
    if (option == null) return false;

    try {
      final ok = await _channel.invokeMethod<bool>('setAppIcon', {
        'alias': option.aliasName,
      });
      if (ok == true) {
        selectedIconId.value = option.id;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kIconPrefKey, option.id);
        return true;
      }
    } catch (e) {
      debugPrint('[AppIconService] Failed to switch icon: $e');
    }
    return false;
  }
}
