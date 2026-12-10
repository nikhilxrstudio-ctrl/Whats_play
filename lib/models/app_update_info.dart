/// Current installed build metadata resolved from the host platform.
class InstalledAppInfo {
  const InstalledAppInfo({
    required this.versionName,
    required this.buildNumber,
  });

  final String versionName;
  final int buildNumber;

  String get displayLabel {
    final normalized = versionName.trim();
    if (buildNumber > 0) {
      return 'v$normalized ($buildNumber)';
    }
    return 'v$normalized';
  }
}

/// Result of handing a downloaded APK file off to the Android package installer.
enum ApkInstallResult {
  launched,
  permissionRequired,
  failed,
  unsupported,
}

/// Current stage of downloading and launching an in-app APK update.
enum AppUpdateInstallStage {
  ready,
  downloading,
  downloaded,
  permissionRequired,
  error,
}

/// Metadata describing the latest hosted WhatsPlay release from version.json.
class AppUpdateInfo {
  const AppUpdateInfo({
    required this.latestVersion,
    required this.buildNumber,
    required this.versionTag,
    required this.versionName,
    required this.apkUrl,
    required this.apkSizeBytes,
    this.sha256 = '',
    this.releaseNotes = const <String>[],
    this.releasedAt = '',
  });

  final String latestVersion;
  final int buildNumber;
  final String versionTag;
  final String versionName;
  final String apkUrl;
  final int apkSizeBytes;
  final String sha256;
  final List<String> releaseNotes;
  final String releasedAt;

  String get versionTitle =>
      versionName.trim().isNotEmpty ? versionName.trim() : 'WhatsPlay v$latestVersion';

  String get displayVersion {
    if (buildNumber > 0) {
      return 'v$latestVersion ($buildNumber)';
    }
    return 'v$latestVersion';
  }

  String get formattedSize {
    if (apkSizeBytes <= 0) return 'Latest APK';
    final mb = apkSizeBytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }

  bool isNewerThan(String currentVersion, int currentBuild) {
    final latestParts = _parseVersionParts(latestVersion);
    final currentParts = _parseVersionParts(currentVersion);
    final maxLen = latestParts.length > currentParts.length
        ? latestParts.length
        : currentParts.length;

    for (var i = 0; i < maxLen; i++) {
      final latestPart = i < latestParts.length ? latestParts[i] : 0;
      final currentPart = i < currentParts.length ? currentParts[i] : 0;
      if (latestPart != currentPart) {
        return latestPart > currentPart;
      }
    }

    if (buildNumber > 0 && currentBuild > 0 && buildNumber != currentBuild) {
      return buildNumber > currentBuild;
    }
    return false;
  }

  factory AppUpdateInfo.fromJson(Map<String, dynamic> json) {
    final rawNotes = json['release_notes'];
    final notes = rawNotes is List
        ? rawNotes
            .map((item) => item.toString().trim())
            .where((item) => item.isNotEmpty)
            .toList(growable: false)
        : const <String>[];

    final latestVersion = (json['latest_version'] as String? ?? '').trim();
    final buildNumber = (json['build_number'] as num?)?.toInt() ?? 0;

    return AppUpdateInfo(
      latestVersion: latestVersion,
      buildNumber: buildNumber,
      versionTag: (json['version_tag'] as String? ?? 'v$latestVersion').trim(),
      versionName: (json['version_name'] as String? ?? '').trim(),
      apkUrl: (json['apk_url'] as String? ?? '').trim(),
      apkSizeBytes: (json['apk_size_bytes'] as num?)?.toInt() ?? 0,
      sha256: (json['sha256'] as String? ?? '').trim(),
      releaseNotes: notes,
      releasedAt: (json['released_at'] as String? ?? '').trim(),
    );
  }

  static List<int> _parseVersionParts(String raw) {
    final cleaned = raw.trim().replaceFirst(RegExp(r'^[vV]'), '');
    final withoutBuild = cleaned.split('+').first.split('-').first;
    return withoutBuild
        .split('.')
        .map((segment) => int.tryParse(segment.trim()) ?? 0)
        .toList(growable: false);
  }
}

/// Result returned after checking remote manifest against the installed build.
class AppUpdateCheckResult {
  const AppUpdateCheckResult({
    required this.installed,
    required this.latest,
    required this.isUpdateAvailable,
  });

  final InstalledAppInfo installed;
  final AppUpdateInfo latest;
  final bool isUpdateAvailable;
}
