import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:whats_play/constants/app_constants.dart';
import 'package:whats_play/models/app_update_info.dart';
import 'package:whats_play/services/app_update_service.dart';
import 'package:whats_play/widgets/app_update_bottom_sheet.dart';
import 'package:whats_play/widgets/glass_surface.dart';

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

  group('AppUpdateBottomSheet', () {
    testWidgets('shows Update Now button when ready and progress button while downloading', (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);

      const sampleUpdate = AppUpdateInfo(
        latestVersion: '1.0.17',
        buildNumber: 18,
        versionTag: 'v1.0.17+18',
        versionName: 'WhatsPlay Music 1.0.17(18)',
        apkUrl: 'https://nikhilxrstudio-ctrl.github.io/Whats_play/downloads/WhatsPlay.apk',
        apkSizeBytes: 30860594,
        releaseNotes: ['Improved in-app updates'],
        releasedAt: 'Dec 10, 2026',
      );

      final stage = AppUpdateInstallStage.ready.obs;
      final progress = 0.0.obs;
      final downloadedBytes = 0.obs;
      var cancelled = false;

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(
            AppConstants.designWidth,
            AppConstants.designHeight,
          ),
          fontSizeResolver: (num fontSize, ScreenUtil instance) =>
              fontSize.toDouble(),
          builder: (_, _) => GetMaterialApp(
            home: Scaffold(
              body: Obx(
                () => AppUpdateBottomSheet(
                  installedVersionLabel: 'v1.0.16 (17)',
                  update: sampleUpdate,
                  isUpdateAvailable: true,
                  stage: stage.value,
                  downloadProgress: progress.value,
                  downloadedBytes: downloadedBytes.value,
                  totalBytes: sampleUpdate.apkSizeBytes,
                  onPrimaryAction: () {
                    stage.value = AppUpdateInstallStage.downloading;
                    progress.value = 0.45;
                    downloadedBytes.value = 13887267;
                  },
                  onCancelDownload: () {
                    cancelled = true;
                    stage.value = AppUpdateInstallStage.ready;
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Update Now (29.4 MB)'), findsOneWidget);

      await tester.tap(find.text('Update Now (29.4 MB)'));
      await tester.pump();

      expect(find.text('Downloading Update... 45%'), findsOneWidget);
      expect(find.text('Cancel Download'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.tap(find.text('Cancel Download'));
      await tester.pump();

      expect(cancelled, isTrue);
      expect(find.text('Update Now (29.4 MB)'), findsOneWidget);
    });

    testWidgets('show wraps sheet with GlassSurface matching bottom bar', (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);

      const sampleUpdate = AppUpdateInfo(
        latestVersion: '1.0.18',
        buildNumber: 19,
        versionTag: 'v1.0.18+19',
        versionName: 'WhatsPlay Music 1.0.18(19)',
        apkUrl: 'https://nikhilxrstudio-ctrl.github.io/Whats_play/downloads/WhatsPlay.apk',
        apkSizeBytes: 31246181,
        releaseNotes: ['Glass sheet style'],
        releasedAt: 'Dec 10, 2026',
      );

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(
            AppConstants.designWidth,
            AppConstants.designHeight,
          ),
          fontSizeResolver: (num fontSize, ScreenUtil instance) =>
              fontSize.toDouble(),
          builder: (_, _) => GetMaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    AppUpdateBottomSheet.show(
                      builder: () => AppUpdateBottomSheet(
                        installedVersionLabel: 'v1.0.17 (18)',
                        update: sampleUpdate,
                        isUpdateAvailable: true,
                        stage: AppUpdateInstallStage.ready,
                        downloadProgress: 0.0,
                        downloadedBytes: 0,
                        totalBytes: sampleUpdate.apkSizeBytes,
                        onPrimaryAction: () {},
                        onCancelDownload: () {},
                      ),
                    );
                  },
                  child: const Text('Open Sheet'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();

      expect(find.byType(GlassSurface), findsOneWidget);
      expect(find.text('Update Available'), findsOneWidget);
    });
  });
}
