import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'audio_player_handler.dart';

class EqualizerPreset {
  final String name;
  final String subtitle;
  final List<double> gains;
  final double loudnessGain;
  final double speed;
  final double pitch;

  const EqualizerPreset({
    required this.name,
    required this.subtitle,
    required this.gains,
    required this.loudnessGain,
    required this.speed,
    required this.pitch,
  });
}

/// Manages the 5-band AndroidEqualizer, Bass/Volume LoudnessEnhancer,
/// and Speed/Pitch controls (including a 1-tap Lo-Fi / Slowed vibe).
class EqualizerService extends GetxService {
  static const String _prefEnabled = 'eq_enabled';
  static const String _prefPreset = 'eq_preset';
  static const String _prefBands = 'eq_bands';
  static const String _prefLoudness = 'eq_loudness';
  static const String _prefSpeed = 'eq_speed';
  static const String _prefPitch = 'eq_pitch';
  static const String _prefCrossfade = 'eq_crossfade_sec';
  static const String _prefSmoothFade = 'eq_smooth_fade';

  static const List<EqualizerPreset> presets = [
    EqualizerPreset(
      name: 'Normal',
      subtitle: 'Balanced studio sound',
      gains: [0.0, 0.0, 0.0, 0.0, 0.0],
      loudnessGain: 0.0,
      speed: 1.0,
      pitch: 1.0,
    ),
    EqualizerPreset(
      name: 'Lo-Fi',
      subtitle: 'Slowed & warm chill',
      gains: [3.5, 2.0, 0.0, -2.5, -4.5],
      loudnessGain: 1.5,
      speed: 0.85,
      pitch: 0.92,
    ),
    EqualizerPreset(
      name: 'Bass Boost',
      subtitle: 'Deep punchy low-end',
      gains: [6.0, 4.0, 1.0, 0.0, 1.0],
      loudnessGain: 4.5,
      speed: 1.0,
      pitch: 1.0,
    ),
    EqualizerPreset(
      name: 'Bollywood',
      subtitle: 'Rich beats & clear vocals',
      gains: [4.0, 2.0, 1.0, 2.5, 3.5],
      loudnessGain: 2.0,
      speed: 1.0,
      pitch: 1.0,
    ),
    EqualizerPreset(
      name: 'Vocal',
      subtitle: 'Crisp voice clarity',
      gains: [-2.0, 0.0, 4.0, 4.5, 2.0],
      loudnessGain: 1.5,
      speed: 1.0,
      pitch: 1.0,
    ),
    EqualizerPreset(
      name: 'Rock',
      subtitle: 'Dynamic V-shape',
      gains: [5.0, 3.0, -1.0, 3.0, 5.0],
      loudnessGain: 2.5,
      speed: 1.0,
      pitch: 1.0,
    ),
  ];

  final AudioPlayerHandler _handler;

  EqualizerService(this._handler);

  final RxBool isEnabled = false.obs;
  final RxString activePreset = 'Normal'.obs;
  final RxList<double> bandGains = <double>[0.0, 0.0, 0.0, 0.0, 0.0].obs;
  final RxList<double> bandCenterFreqsHz =
      <double>[60.0, 230.0, 910.0, 3600.0, 14000.0].obs;
  final RxDouble minDecibels = (-15.0).obs;
  final RxDouble maxDecibels = 15.0.obs;
  final RxDouble loudnessGain = 0.0.obs;
  final RxDouble speed = 1.0.obs;
  final RxDouble pitch = 1.0.obs;
  final RxInt crossfadeSeconds = 4.obs;
  final RxBool smoothFadeEnabled = true.obs;

  AndroidEqualizerParameters? _eqParams;
  bool _isInitializingEq = false;

  bool get isModified =>
      isEnabled.value ||
      (speed.value - 1.0).abs() > 0.01 ||
      (pitch.value - 1.0).abs() > 0.01 ||
      loudnessGain.value > 0.1;

  Future<EqualizerService> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      isEnabled.value = prefs.getBool(_prefEnabled) ?? false;
      activePreset.value = prefs.getString(_prefPreset) ?? 'Normal';
      loudnessGain.value = (prefs.getDouble(_prefLoudness) ?? 0.0).clamp(0.0, 10.0);
      speed.value = (prefs.getDouble(_prefSpeed) ?? 1.0).clamp(0.5, 1.5);
      pitch.value = (prefs.getDouble(_prefPitch) ?? 1.0).clamp(0.7, 1.3);
      crossfadeSeconds.value = (prefs.getInt(_prefCrossfade) ?? 4).clamp(0, 10);
      smoothFadeEnabled.value = prefs.getBool(_prefSmoothFade) ?? true;

      final savedBands = prefs.getStringList(_prefBands);
      if (savedBands != null && savedBands.isNotEmpty) {
        final parsed = savedBands.map((e) => double.tryParse(e) ?? 0.0).toList();
        if (parsed.length == 5) {
          bandGains.assignAll(parsed);
        }
      }
    } catch (e) {
      debugPrint('[EqualizerService] Prefs load failed: $e');
    }

    unawaited(_syncHardwareParameters());
    unawaited(_applySpeedAndPitch());
    return this;
  }

  Future<void> _syncHardwareParameters() async {
    final eq = _handler.equalizer;
    if (eq == null || _isInitializingEq) return;
    _isInitializingEq = true;
    try {
      final params = await eq.parameters;
      _eqParams = params;
      minDecibels.value = params.minDecibels;
      maxDecibels.value = params.maxDecibels;

      if (params.bands.isNotEmpty) {
        final freqs = params.bands.map((b) => b.centerFrequency).toList();
        bandCenterFreqsHz.assignAll(freqs);

        // Ensure bandGains length matches device band count
        if (bandGains.length != params.bands.length) {
          final resized = List<double>.generate(
            params.bands.length,
            (i) => i < bandGains.length ? bandGains[i] : 0.0,
          );
          bandGains.assignAll(resized);
        }
      }
      await _applyEqualizerAndLoudness();
    } catch (e) {
      debugPrint('[EqualizerService] Hardware EQ init error: $e');
    } finally {
      _isInitializingEq = false;
    }
  }

  Future<void> setEnabled(bool enabled) async {
    isEnabled.value = enabled;
    await _applyEqualizerAndLoudness();
    await _savePrefs();
  }

  Future<void> applyPreset(EqualizerPreset preset) async {
    activePreset.value = preset.name;
    isEnabled.value = preset.name != 'Normal';

    final count = bandGains.length;
    final newGains = List<double>.generate(
      count,
      (i) => (i < preset.gains.length ? preset.gains[i] : 0.0)
          .clamp(minDecibels.value, maxDecibels.value),
    );
    bandGains.assignAll(newGains);
    loudnessGain.value = preset.loudnessGain.clamp(0.0, 10.0);
    speed.value = preset.speed.clamp(0.5, 1.5);
    pitch.value = preset.pitch.clamp(0.7, 1.3);

    await _applyEqualizerAndLoudness();
    await _applySpeedAndPitch();
    await _savePrefs();
  }

  Future<void> setBandGain(int index, double gainDb) async {
    if (index < 0 || index >= bandGains.length) return;
    final clamped = gainDb.clamp(minDecibels.value, maxDecibels.value);
    bandGains[index] = clamped;
    activePreset.value = 'Custom';
    if (!isEnabled.value) {
      isEnabled.value = true;
    }
    await _applyEqualizerAndLoudness();
    await _savePrefs();
  }

  Future<void> setLoudnessGain(double gainDb) async {
    loudnessGain.value = gainDb.clamp(0.0, 10.0);
    if (loudnessGain.value > 0.1 && !isEnabled.value) {
      isEnabled.value = true;
    }
    if (activePreset.value != 'Custom' && activePreset.value != 'Normal') {
      activePreset.value = 'Custom';
    }
    await _applyEqualizerAndLoudness();
    await _savePrefs();
  }

  Future<void> setSpeed(double newSpeed) async {
    speed.value = newSpeed.clamp(0.5, 1.5);
    await _applySpeedAndPitch();
    await _savePrefs();
  }

  Future<void> setPitch(double newPitch) async {
    pitch.value = newPitch.clamp(0.7, 1.3);
    await _applySpeedAndPitch();
    await _savePrefs();
  }

  Future<void> setCrossfadeSeconds(int seconds) async {
    crossfadeSeconds.value = seconds.clamp(0, 10);
    await _savePrefs();
  }

  Future<void> setSmoothFadeEnabled(bool enabled) async {
    smoothFadeEnabled.value = enabled;
    await _savePrefs();
  }

  Future<void> resetAll() async {
    await applyPreset(presets.first);
  }

  Future<void> _applyEqualizerAndLoudness() async {
    final eq = _handler.equalizer;
    if (eq != null) {
      try {
        await eq.setEnabled(isEnabled.value);
        final params = _eqParams ?? await eq.parameters;
        _eqParams = params;
        for (int i = 0; i < params.bands.length && i < bandGains.length; i++) {
          final target = isEnabled.value
              ? bandGains[i].clamp(params.minDecibels, params.maxDecibels)
              : 0.0;
          await params.bands[i].setGain(target);
        }
      } catch (e) {
        debugPrint('[EqualizerService] Failed applying EQ: $e');
      }
    }

    final le = _handler.loudnessEnhancer;
    if (le != null) {
      try {
        final shouldBoost = isEnabled.value && loudnessGain.value > 0.05;
        await le.setEnabled(shouldBoost);
        await le.setTargetGain(shouldBoost ? loudnessGain.value : 0.0);
      } catch (e) {
        debugPrint('[EqualizerService] Failed applying LoudnessEnhancer: $e');
      }
    }
  }

  Future<void> _applySpeedAndPitch() async {
    try {
      await _handler.player.setSpeed(speed.value);
      await _handler.player.setPitch(pitch.value);
    } catch (e) {
      debugPrint('[EqualizerService] Failed applying speed/pitch: $e');
    }
  }

  Future<void> _savePrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefEnabled, isEnabled.value);
      await prefs.setString(_prefPreset, activePreset.value);
      await prefs.setStringList(
        _prefBands,
        bandGains.map((g) => g.toStringAsFixed(2)).toList(),
      );
      await prefs.setDouble(_prefLoudness, loudnessGain.value);
      await prefs.setDouble(_prefSpeed, speed.value);
      await prefs.setDouble(_prefPitch, pitch.value);
      await prefs.setInt(_prefCrossfade, crossfadeSeconds.value);
      await prefs.setBool(_prefSmoothFade, smoothFadeEnabled.value);
    } catch (e) {
      debugPrint('[EqualizerService] Failed saving prefs: $e');
    }
  }

  String formatFreq(double hz) {
    if (hz >= 1000) {
      final khz = hz / 1000.0;
      return khz == khz.roundToDouble()
          ? '${khz.toInt()}k'
          : '${khz.toStringAsFixed(1)}k';
    }
    return '${hz.round()}Hz';
  }
}
