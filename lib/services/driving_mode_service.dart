import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../controllers/player_controller.dart';
import '../screens/driving_mode_screen.dart';

/// Manages manual and automatic Car / Driving Mode detection (Android Car UI
/// Mode + Bluetooth A2DP audio output) and keeps the screen awake while open.
class DrivingModeService extends GetxService {
  static const MethodChannel _channel =
      MethodChannel('com.whatsplay.music.app/driving_mode');
  static const String _prefAutoDetect = 'driving_mode_auto_detect';

  final RxBool autoDetectEnabled = true.obs;
  final RxBool isDrivingModeOpen = false.obs;
  final RxBool isSystemDrivingDetected = false.obs;
  Worker? _trackWorker;
  bool _hasAutoPromptedForSession = false;

  Future<DrivingModeService> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      autoDetectEnabled.value = prefs.getBool(_prefAutoDetect) ?? true;
    } catch (e) {
      debugPrint('[DrivingModeService] Prefs load error: $e');
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'onDrivingStateChanged') {
          final active = (call.arguments as bool?) ?? false;
          _onSystemDrivingChanged(active);
        }
      });
      unawaited(_checkInitialState());
    }

    Future.microtask(() {
      if (Get.isRegistered<PlayerController>()) {
        final player = Get.find<PlayerController>();
        _trackWorker = ever(player.currentTrack, (track) {
          if (track != null &&
              isSystemDrivingDetected.value &&
              autoDetectEnabled.value &&
              !isDrivingModeOpen.value &&
              !_hasAutoPromptedForSession) {
            _hasAutoPromptedForSession = true;
            openDrivingMode();
          }
        });
      }
    });

    return this;
  }

  Future<void> _checkInitialState() async {
    try {
      final active =
          await _channel.invokeMethod<bool>('isCarOrDrivingActive') ?? false;
      isSystemDrivingDetected.value = active;
      if (active) {
        _onSystemDrivingChanged(true);
      }
    } catch (_) {}
  }

  void _onSystemDrivingChanged(bool active) {
    isSystemDrivingDetected.value = active;
    if (!active) {
      _hasAutoPromptedForSession = false;
      return;
    }
    if (autoDetectEnabled.value &&
        !isDrivingModeOpen.value &&
        !_hasAutoPromptedForSession) {
      _hasAutoPromptedForSession = true;
      openDrivingMode();
    }
  }

  Future<void> setAutoDetectEnabled(bool enabled) async {
    autoDetectEnabled.value = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefAutoDetect, enabled);
    } catch (_) {}
  }

  Future<void> setKeepScreenOn(bool enabled) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod('setKeepScreenOn', {'enabled': enabled});
    } catch (_) {}
  }

  void openDrivingMode() {
    if (isDrivingModeOpen.value) return;
    isDrivingModeOpen.value = true;
    unawaited(setKeepScreenOn(true));
    Get.to<void>(() => const DrivingModeScreen());
  }

  void markClosed() {
    isDrivingModeOpen.value = false;
    unawaited(setKeepScreenOn(false));
  }

  @override
  void onClose() {
    _trackWorker?.dispose();
    super.onClose();
  }
}
