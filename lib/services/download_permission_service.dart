import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum DownloadPermissionStatus {
  granted,
  denied,
  permanentlyDenied,
}

class DownloadPermissionService {
  DownloadPermissionService._();

  static const MethodChannel _channel = MethodChannel('com.whatsplay.music.app/device_actions');

  static Future<DownloadPermissionStatus> checkStatus() async {
    if (kIsWeb || !Platform.isAndroid) {
      return DownloadPermissionStatus.granted;
    }
    try {
      final result = await _channel.invokeMethod<String>('checkDownloadPermission');
      return _parseStatus(result);
    } on MissingPluginException {
      return DownloadPermissionStatus.granted;
    } catch (e) {
      debugPrint('[DownloadPermissionService] checkStatus error: $e');
      return DownloadPermissionStatus.denied;
    }
  }

  static Future<DownloadPermissionStatus> requestPermission() async {
    if (kIsWeb || !Platform.isAndroid) {
      return DownloadPermissionStatus.granted;
    }
    try {
      final result = await _channel.invokeMethod<String>('requestDownloadPermission');
      return _parseStatus(result);
    } on MissingPluginException {
      return DownloadPermissionStatus.granted;
    } catch (e) {
      debugPrint('[DownloadPermissionService] requestPermission error: $e');
      return DownloadPermissionStatus.denied;
    }
  }

  static Future<bool> openAppSettings() async {
    if (kIsWeb || !Platform.isAndroid) {
      return false;
    }
    try {
      final opened = await _channel.invokeMethod<bool>('openAppSettings');
      return opened ?? false;
    } catch (e) {
      debugPrint('[DownloadPermissionService] openAppSettings error: $e');
      return false;
    }
  }

  static DownloadPermissionStatus _parseStatus(String? raw) {
    switch (raw) {
      case 'granted':
        return DownloadPermissionStatus.granted;
      case 'permanentlyDenied':
        return DownloadPermissionStatus.permanentlyDenied;
      default:
        return DownloadPermissionStatus.denied;
    }
  }
}
