import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:whats_play/models/app_update_info.dart';
import 'package:whats_play/services/app_update_service.dart';

void main() {
  group('AppUpdateInfo', () {
    test('compares semantic versions and build numbers accurately', () {
      const manifest = AppUpdateInfo(
        latestVersion: '1.0.17',
        buildNumber: 18,
        versionTag: 'v1.0.17+18',
        versionName: 'WhatsPlay Music 1.0.17(18)',
        apkUrl: 'https://example.com/WhatsPlay.apk',
        apkSizeBytes: 31457280,
      );

      expect(manifest.isNewerThan('1.0.16', 17), isTrue);
      expect(manifest.isNewerThan('1.0.17', 17), isTrue);
      expect(manifest.isNewerThan('1.0.17', 18), isFalse);
      expect(manifest.isNewerThan('1.0.18', 19), isFalse);
      expect(manifest.isNewerThan('1.1.0', 10), isFalse);
    });

    test('formats APK size and parses release notes cleanly', () {
      final info = AppUpdateInfo.fromJson(<String, dynamic>{
        'latest_version': '1.0.17',
        'build_number': 18,
        'version_tag': 'v1.0.17+18',
        'version_name': 'WhatsPlay Music 1.0.17(18)',
        'apk_url': 'https://nikhilxrstudio-ctrl.github.io/Whats_play/downloads/WhatsPlay.apk',
        'apk_size_bytes': 30860594,
        'released_at': 'Dec 10, 2026',
        'release_notes': ['In-app APK updater', '   ', 'Performance polish'],
      });

      expect(info.formattedSize, '29.4 MB');
      expect(info.displayVersion, 'v1.0.17 (18)');
      expect(info.releaseNotes, ['In-app APK updater', 'Performance polish']);
    });
  });

  group('AppUpdateService', () {
    test('detects newer version from remote manifest', () async {
      final service = AppUpdateService(
        clientFactory: () => MockClient((http.Request request) async {
          expect(request.url.path, contains('version.json'));
          return http.Response(
            jsonEncode(<String, dynamic>{
              'latest_version': '1.0.17',
              'build_number': 18,
              'version_tag': 'v1.0.17+18',
              'version_name': 'WhatsPlay Music 1.0.17(18)',
              'apk_url': 'https://nikhilxrstudio-ctrl.github.io/Whats_play/downloads/WhatsPlay.apk',
              'apk_size_bytes': 31000000,
              'released_at': 'Dec 10, 2026',
              'release_notes': ['Added seamless in-app APK updater'],
            }),
            200,
          );
        }),
        readInstalledAppInfo: () async => const InstalledAppInfo(
          versionName: '1.0.16',
          buildNumber: 17,
        ),
      );

      final result = await service.fetchUpdateCheckResult();

      expect(result.isUpdateAvailable, isTrue);
      expect(result.latest.versionTag, 'v1.0.17+18');
      expect(result.installed.displayLabel, 'v1.0.16 (17)');
    });

    test('falls back to raw GitHub manifest if primary URL fails', () async {
      var attempt = 0;
      final service = AppUpdateService(
        clientFactory: () => MockClient((http.Request request) async {
          attempt++;
          if (attempt == 1) {
            return http.Response('Not found', 404);
          }
          expect(request.url.host, 'raw.githubusercontent.com');
          return http.Response(
            jsonEncode(<String, dynamic>{
              'latest_version': '1.0.16',
              'build_number': 17,
              'version_tag': 'v1.0.16+17',
              'version_name': 'WhatsPlay Music 1.0.16(17)',
              'apk_url': 'https://nikhilxrstudio-ctrl.github.io/Whats_play/downloads/WhatsPlay.apk',
              'apk_size_bytes': 30860594,
            }),
            200,
          );
        }),
        readInstalledAppInfo: () async => const InstalledAppInfo(
          versionName: '1.0.16',
          buildNumber: 17,
        ),
      );

      final result = await service.fetchUpdateCheckResult();

      expect(attempt, 2);
      expect(result.isUpdateAvailable, isFalse);
    });
  });
}
