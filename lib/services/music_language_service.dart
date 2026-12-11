import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MusicLanguageOption {
  final String name;
  final String nativeLabel;

  const MusicLanguageOption({
    required this.name,
    required this.nativeLabel,
  });
}

class MusicLanguageService extends GetxService {
  static MusicLanguageService get to => Get.find<MusicLanguageService>();

  static const String _kLanguagesPrefKey = 'preferred_music_languages_v1';

  static const List<MusicLanguageOption> availableLanguages = [
    MusicLanguageOption(name: 'Hindi', nativeLabel: 'हिन्दी'),
    MusicLanguageOption(name: 'Punjabi', nativeLabel: 'ਪੰਜਾਬੀ'),
    MusicLanguageOption(name: 'Gujarati', nativeLabel: 'ગુજરાતી'),
    MusicLanguageOption(name: 'English', nativeLabel: 'English'),
    MusicLanguageOption(name: 'Tamil', nativeLabel: 'தமிழ்'),
    MusicLanguageOption(name: 'Telugu', nativeLabel: 'తెలుగు'),
    MusicLanguageOption(name: 'Haryanvi', nativeLabel: 'हरियाणवी'),
    MusicLanguageOption(name: 'Marathi', nativeLabel: 'मराठी'),
    MusicLanguageOption(name: 'Bengali', nativeLabel: 'বাংলা'),
  ];

  final RxList<String> selectedLanguages = <String>['Hindi', 'Punjabi', 'Gujarati'].obs;

  Future<MusicLanguageService> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_kLanguagesPrefKey);
      if (saved != null && saved.isNotEmpty) {
        final valid = saved
            .where((l) => availableLanguages.any((opt) => opt.name == l))
            .toList();
        if (valid.isNotEmpty) {
          selectedLanguages.assignAll(valid);
        }
      }
    } catch (e) {
      debugPrint('[MusicLanguageService] Load error: $e');
    }
    return this;
  }

  String get displaySummary {
    if (selectedLanguages.isEmpty) return 'All languages';
    if (selectedLanguages.length <= 2) return selectedLanguages.join(', ');
    return '${selectedLanguages.take(2).join(', ')} +${selectedLanguages.length - 2}';
  }

  bool isSelected(String language) => selectedLanguages.contains(language);

  Future<void> saveLanguages(List<String> languages) async {
    final cleaned = languages
        .where((l) => availableLanguages.any((opt) => opt.name == l))
        .toList();
    selectedLanguages.assignAll(cleaned);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_kLanguagesPrefKey, cleaned);
    } catch (e) {
      debugPrint('[MusicLanguageService] Save error: $e');
    }
  }
}
