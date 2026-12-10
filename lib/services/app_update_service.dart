import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../models/app_update_info.dart';
import '../widgets/app_update_bottom_sheet.dart';
import 'analytics_service.dart';

/// Simple cancellation handle for streaming APK downloads over package:http.
class UpdateDownloadCancelToken {
  bool isCancelled = false;
  http.Client? _client;

  void attachClient(http.Client client) {
    _client = client;
    if (isCancelled) {
      client.close();
    }
  }

  void cancel() {
    isCancelled = true;
    _client?.close();
    _client = null;
  }
}

class _DownloadCancelledException implements Exception {
  const _DownloadCancelledException();
}

/// Checks hosted WhatsPlay release metadata, downloads APK updates in-app with
/// live byte progress and cancel support, and invokes the native Android
/// FileProvider package installer without leaving the app.
class AppUpdateService extends GetxService {
  AppUpdateService({
    http.Client Function()? clientFactory,
    Future<InstalledAppInfo> Function()? readInstalledAppInfo,
    Future<String?> Function()? resolveUpdatesDirectory,
    Future<ApkInstallResult> Function(String filePath)? installApk,
  })  : _clientFactory = clientFactory ?? http.Client.new,
        _readInstalledAppInfo = readInstalledAppInfo,
        _resolveUpdatesDirectory = resolveUpdatesDirectory,
        _installApk = installApk;

  static AppUpdateService get to => Get.find<AppUpdateService>();

  static const MethodChannel _deviceChannel = MethodChannel(
    'com.whatsplay.music.app/device_actions',
  );

  static const String primaryVersionUrl =
      'https://nikhilxrstudio-ctrl.github.io/Whats_play/version.json';
  static const String fallbackVersionUrl =
      'https://raw.githubusercontent.com/nikhilxrstudio-ctrl/Whats_play/main/docs/version.json';
  static const String fallbackApkUrl =
      'https://raw.githubusercontent.com/nikhilxrstudio-ctrl/Whats_play/main/downloads/WhatsPlay.apk';

  static const InstalledAppInfo _fallbackInstalledApp = InstalledAppInfo(
    versionName: '1.0.16',
    buildNumber: 17,
  );

  final http.Client Function() _clientFactory;
  final Future<InstalledAppInfo> Function()? _readInstalledAppInfo;
  final Future<String?> Function()? _resolveUpdatesDirectory;
  final Future<ApkInstallResult> Function(String filePath)? _installApk;

  final RxString installedVersionLabel = 'v1.0.16 (17)'.obs;
  final Rxn<AppUpdateInfo> latestUpdate = Rxn<AppUpdateInfo>();
  final RxBool isUpdateAvailable = false.obs;
  final RxBool hasCheckedUpdate = false.obs;
  final RxBool isCheckingUpdate = false.obs;
  final RxnString updateErrorMessage = RxnString();

  final Rx<AppUpdateInstallStage> updateStage = AppUpdateInstallStage.ready.obs;
  final RxDouble updateDownloadProgress = 0.0.obs;
  final RxInt updateDownloadedBytes = 0.obs;
  final RxInt updateTotalBytes = 0.obs;
  final RxnString updateSheetStatusMessage = RxnString();

  String? _downloadedApkPath;
  UpdateDownloadCancelToken? _downloadCancelToken;
  bool _hasAutoCheckedThisSession = false;

  @override
  void onInit() {
    super.onInit();
    loadInstalledAppInfo();
  }

  Future<InstalledAppInfo> getInstalledAppInfo() async {
    if (_readInstalledAppInfo != null) {
      return _readInstalledAppInfo();
    }
    if (kIsWeb || !Platform.isAndroid) {
      return _fallbackInstalledApp;
    }
    try {
      final result = await _deviceChannel.invokeMapMethod<String, dynamic>(
        'getAppInfo',
      );
      final versionName = (result?['versionName'] as String? ?? '').trim();
      final buildNumber = (result?['buildNumber'] as num?)?.toInt() ?? 0;
      if (versionName.isNotEmpty) {
        return InstalledAppInfo(
          versionName: versionName,
          buildNumber: buildNumber,
        );
      }
    } catch (e) {
      debugPrint('[AppUpdate] Failed reading installed app info: $e');
    }
    return _fallbackInstalledApp;
  }

  Future<void> loadInstalledAppInfo() async {
    final info = await getInstalledAppInfo();
    installedVersionLabel.value = info.displayLabel;
  }

  /// Automatically checks for updates once when landing on the dashboard.
  Future<void> checkOnDashboardEntry({
    bool Function()? canPresentSheet,
  }) async {
    if (_hasAutoCheckedThisSession) return;
    _hasAutoCheckedThisSession = true;
    await checkForUpdates(
      openSheetIfAvailable: true,
      canPresentSheet: canPresentSheet,
    );
  }

  /// Queries remote version.json and optionally opens the in-app update sheet.
  Future<AppUpdateCheckResult?> checkForUpdates({
    bool openSheetIfAvailable = true,
    bool showLatestFeedback = false,
    bool Function()? canPresentSheet,
  }) async {
    if (isCheckingUpdate.value) return null;

    isCheckingUpdate.value = true;
    updateErrorMessage.value = null;

    try {
      final result = await fetchUpdateCheckResult();
      installedVersionLabel.value = result.installed.displayLabel;

      final previousTag = latestUpdate.value?.versionTag;
      latestUpdate.value = result.latest;
      isUpdateAvailable.value = result.isUpdateAvailable;
      hasCheckedUpdate.value = true;

      if (previousTag != result.latest.versionTag) {
        _downloadedApkPath = null;
        updateStage.value = AppUpdateInstallStage.ready;
        updateDownloadProgress.value = 0.0;
        updateDownloadedBytes.value = 0;
        updateTotalBytes.value = result.latest.apkSizeBytes;
        updateSheetStatusMessage.value = null;
      }

      if (result.isUpdateAvailable && openSheetIfAvailable) {
        if (canPresentSheet == null || canPresentSheet()) {
          openUpdateSheet();
        }
      } else if (!result.isUpdateAvailable && showLatestFeedback) {
        openUpdateSheet();
      }
      return result;
    } catch (e) {
      debugPrint('[AppUpdate] Update check failed: $e');
      updateErrorMessage.value =
          'Could not check for updates right now. Please verify your internet connection and try again.';
      return null;
    } finally {
      isCheckingUpdate.value = false;
    }
  }

  Future<AppUpdateCheckResult> fetchUpdateCheckResult() async {
    final results = await Future.wait<Object>([
      getInstalledAppInfo(),
      fetchLatestManifest(),
    ]);

    final installed = results[0] as InstalledAppInfo;
    final latest = results[1] as AppUpdateInfo;
    final updateAvailable = latest.latestVersion.isNotEmpty &&
        latest.isNewerThan(installed.versionName, installed.buildNumber);

    return AppUpdateCheckResult(
      installed: installed,
      latest: latest,
      isUpdateAvailable: updateAvailable,
    );
  }

  Future<AppUpdateInfo> fetchLatestManifest() async {
    Object? lastError;
    final cacheBuster = DateTime.now().millisecondsSinceEpoch;
    final candidateUrls = <String>[
      '$primaryVersionUrl?t=$cacheBuster',
      '$fallbackVersionUrl?t=$cacheBuster',
    ];

    for (final url in candidateUrls) {
      final client = _clientFactory();
      try {
        final response = await client
            .get(
              Uri.parse(url),
              headers: const <String, String>{
                'Cache-Control': 'no-cache',
                'Pragma': 'no-cache',
              },
            )
            .timeout(const Duration(seconds: 12));

        if (response.statusCode == 200) {
          final decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>) {
            return AppUpdateInfo.fromJson(decoded);
          }
          if (decoded is Map) {
            return AppUpdateInfo.fromJson(Map<String, dynamic>.from(decoded));
          }
        }
        lastError = Exception('HTTP ${response.statusCode}');
      } catch (error) {
        lastError = error;
      } finally {
        client.close();
      }
    }

    throw Exception('Unable to fetch version metadata ($lastError)');
  }

  void openUpdateSheet() {
    final update = latestUpdate.value;
    if (update == null) return;
    AnalyticsService.instance.logAppUpdateEvent(
      action: 'sheet_shown',
      version: update.displayVersion,
    );

    AppUpdateBottomSheet.show(
      builder: () => Obx(
        () => AppUpdateBottomSheet(
          installedVersionLabel: installedVersionLabel.value,
          update: latestUpdate.value ?? update,
          isUpdateAvailable: isUpdateAvailable.value,
          stage: updateStage.value,
          downloadProgress: updateDownloadProgress.value,
          downloadedBytes: updateDownloadedBytes.value,
          totalBytes: updateTotalBytes.value,
          statusMessage: updateSheetStatusMessage.value,
          onPrimaryAction: startInAppUpdate,
          onCancelDownload: cancelInAppUpdateDownload,
        ),
      ),
    );
  }

  Future<void> startInAppUpdate() async {
    final update = latestUpdate.value;
    if (update == null) return;
    if (updateStage.value == AppUpdateInstallStage.downloading) return;
    AnalyticsService.instance.logAppUpdateEvent(
      action: 'started',
      version: update.displayVersion,
    );

    updateSheetStatusMessage.value = null;

    final existingPath = _downloadedApkPath;
    if (existingPath != null && File(existingPath).existsSync()) {
      await _launchApkInstaller(existingPath);
      return;
    }

    final cancelToken = UpdateDownloadCancelToken();
    _downloadCancelToken = cancelToken;
    updateStage.value = AppUpdateInstallStage.downloading;
    updateDownloadProgress.value = 0.0;
    updateDownloadedBytes.value = 0;
    updateTotalBytes.value = update.apkSizeBytes;

    try {
      final downloadedPath = await downloadUpdate(
        update,
        cancelToken: cancelToken,
        onProgress: (int received, int total) {
          updateDownloadedBytes.value = received;
          updateTotalBytes.value = total;
          if (total > 0) {
            updateDownloadProgress.value = (received / total).clamp(0.0, 1.0);
          }
        },
      );
      _downloadedApkPath = downloadedPath;
      updateStage.value = AppUpdateInstallStage.downloaded;
      updateDownloadProgress.value = 1.0;
      await _launchApkInstaller(downloadedPath);
    } on _DownloadCancelledException {
      updateStage.value = AppUpdateInstallStage.ready;
      updateDownloadProgress.value = 0.0;
      updateDownloadedBytes.value = 0;
      updateSheetStatusMessage.value = 'Download cancelled.';
    } catch (error) {
      debugPrint('[AppUpdate] In-app download failed: $error');
      updateStage.value = AppUpdateInstallStage.error;
      updateSheetStatusMessage.value =
          'Download failed. Please check your internet connection and tap Retry In-App Update.';
    } finally {
      if (identical(_downloadCancelToken, cancelToken)) {
        _downloadCancelToken = null;
      }
    }
  }

  void cancelInAppUpdateDownload() {
    _downloadCancelToken?.cancel();
  }

  Future<String> downloadUpdate(
    AppUpdateInfo update, {
    required void Function(int received, int total) onProgress,
    UpdateDownloadCancelToken? cancelToken,
  }) async {
    if (kIsWeb || !Platform.isAndroid) {
      throw UnsupportedError('Direct APK updates are only supported on Android.');
    }

    final updatesDir = await _getUpdatesDirectoryPath();
    if (updatesDir == null || updatesDir.isEmpty) {
      throw StateError('Unable to locate app updates directory.');
    }

    final safeTag = update.versionTag.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '');
    final fileName =
        safeTag.isEmpty ? 'WhatsPlay-update.apk' : 'WhatsPlay-$safeTag.apk';
    final apkFile = File('$updatesDir${Platform.pathSeparator}$fileName');
    final tempFile = File('${apkFile.path}.part');
    final expectedSize = update.apkSizeBytes;

    // Reuse previously downloaded complete APK if size matches.
    if (await apkFile.exists()) {
      final existingSize = await apkFile.length();
      if (existingSize > 0 &&
          (expectedSize <= 0 || existingSize == expectedSize)) {
        onProgress(existingSize, expectedSize > 0 ? expectedSize : existingSize);
        return apkFile.path;
      }
      await apkFile.delete();
    }

    final candidateUrls = <String>[
      if (update.apkUrl.isNotEmpty) update.apkUrl,
      if (update.apkUrl != fallbackApkUrl) fallbackApkUrl,
    ];

    Object? lastError;
    for (final url in candidateUrls) {
      if (cancelToken?.isCancelled ?? false) {
        throw const _DownloadCancelledException();
      }

      if (await tempFile.exists()) {
        await tempFile.delete();
      }

      final client = _clientFactory();
      cancelToken?.attachClient(client);
      IOSink? sink;

      try {
        final request = http.Request('GET', Uri.parse(url));
        final response = await client.send(request);
        if (response.statusCode < 200 || response.statusCode >= 300) {
          lastError = HttpException('HTTP ${response.statusCode}', uri: Uri.parse(url));
          continue;
        }

        final contentLength = response.contentLength ?? 0;
        final totalBytes = expectedSize > 0 ? expectedSize : contentLength;
        var received = 0;

        sink = tempFile.openWrite();
        await for (final chunk in response.stream) {
          if (cancelToken?.isCancelled ?? false) {
            throw const _DownloadCancelledException();
          }
          sink.add(chunk);
          received += chunk.length;
          onProgress(received, totalBytes);
        }
        await sink.flush();
        await sink.close();
        sink = null;

        if (cancelToken?.isCancelled ?? false) {
          throw const _DownloadCancelledException();
        }

        final actualSize = await tempFile.length();
        if (actualSize <= 0) {
          throw StateError('Downloaded APK file is empty.');
        }

        if (await apkFile.exists()) {
          await apkFile.delete();
        }
        await tempFile.rename(apkFile.path);
        return apkFile.path;
      } on _DownloadCancelledException {
        if (sink != null) {
          await sink.close();
          sink = null;
        }
        if (await tempFile.exists()) {
          await tempFile.delete();
        }
        rethrow;
      } catch (error) {
        if (sink != null) {
          await sink.close();
          sink = null;
        }
        if (await tempFile.exists()) {
          await tempFile.delete();
        }
        if (cancelToken?.isCancelled ?? false) {
          throw const _DownloadCancelledException();
        }
        lastError = error;
      } finally {
        client.close();
      }
    }

    throw Exception('Failed to download APK update ($lastError)');
  }

  Future<void> _launchApkInstaller(String apkPath) async {
    final result = await installDownloadedApk(apkPath);
    switch (result) {
      case ApkInstallResult.launched:
        updateStage.value = AppUpdateInstallStage.downloaded;
        updateSheetStatusMessage.value =
            'Android installer opened. Follow the prompt to finish updating WhatsPlay Music.';
      case ApkInstallResult.permissionRequired:
        updateStage.value = AppUpdateInstallStage.permissionRequired;
        updateSheetStatusMessage.value =
            'Enable "Allow from this source" for WhatsPlay Music in Settings, then tap Grant & Install Update below.';
      case ApkInstallResult.unsupported:
        updateStage.value = AppUpdateInstallStage.error;
        updateSheetStatusMessage.value =
            'Direct APK install is supported on Android devices only.';
      case ApkInstallResult.failed:
        updateStage.value = AppUpdateInstallStage.error;
        updateSheetStatusMessage.value =
            'Could not launch the Android installer. Please tap Retry In-App Update.';
    }
  }

  Future<ApkInstallResult> installDownloadedApk(String apkPath) async {
    if (_installApk != null) {
      return _installApk(apkPath);
    }
    if (kIsWeb || !Platform.isAndroid) {
      return ApkInstallResult.unsupported;
    }
    try {
      final result = await _deviceChannel.invokeMethod<String>(
        'installApk',
        <String, dynamic>{'filePath': apkPath},
      );
      return switch (result) {
        'LAUNCHED' => ApkInstallResult.launched,
        'PERMISSION_REQUIRED' => ApkInstallResult.permissionRequired,
        _ => ApkInstallResult.failed,
      };
    } catch (e) {
      debugPrint('[AppUpdate] installApk platform error: $e');
      return ApkInstallResult.failed;
    }
  }

  Future<String?> _getUpdatesDirectoryPath() async {
    if (_resolveUpdatesDirectory != null) {
      return _resolveUpdatesDirectory();
    }
    if (kIsWeb || !Platform.isAndroid) {
      return null;
    }
    try {
      final path = await _deviceChannel.invokeMethod<String>(
        'getUpdatesDirectory',
      );
      if (path != null && path.trim().isNotEmpty) {
        return path.trim();
      }
    } catch (e) {
      debugPrint('[AppUpdate] getUpdatesDirectory fallback: $e');
    }
    final tempDir = await getTemporaryDirectory();
    final dir = Directory('${tempDir.path}${Platform.pathSeparator}updates');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir.path;
  }
}
