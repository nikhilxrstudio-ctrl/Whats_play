import 'dart:async';
import 'dart:io';
import 'dart:ui';
import 'package:audio_service/audio_service.dart';
import 'package:clarity_flutter/clarity_flutter.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'constants/app_colors.dart';
import 'constants/app_constants.dart';
import 'controllers/player_controller.dart';
import 'routes/app_pages.dart';
import 'routes/app_routes.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'services/app_icon_service.dart';
import 'services/app_update_service.dart';
import 'services/audio_player_handler.dart';
import 'services/auth_service.dart';
import 'services/blend_service.dart';
import 'services/deep_link_service.dart';
import 'services/driving_mode_service.dart';
import 'services/equalizer_service.dart';
import 'services/font_service.dart';
import 'services/home_widget_service.dart';
import 'services/music_language_service.dart';
import 'services/theme_service.dart';
import 'services/local_database_service.dart';
import 'services/notification_service.dart';
import 'services/onboarding_service.dart';

late AudioPlayerHandler audioHandler;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
      systemNavigationBarContrastEnforced: false,
    ),
  );

  // Initialize Firebase (safely wrapped so offline / test environments don't throw)
  try {
    await Firebase.initializeApp();

    // Register background message handler for FCM
    try {
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    } catch (fcmErr) {
      debugPrint('[Firebase] FCM background handler registration notice: $fcmErr');
    }

    // Enable offline persistence so Firestore caches all data and doesn't crash or disconnect when offline/idle
    try {
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );
    } catch (_) {}

    // Disable Crashlytics collection completely in debug mode; only collect in release mode
    if (kDebugMode) {
      await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(false);
    } else {
      await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(true);
    }

    // Catch framework-level errors (widgets, layout, gestures)
    FlutterError.onError = (FlutterErrorDetails details) {
      // In debug mode, print to local console only; do NOT send to Firebase
      if (kDebugMode) {
        FlutterError.dumpErrorToConsole(details);
        return;
      }

      // Check for image codec / network image timeouts or benign silent errors
      final isSilent = details.silent;
      final isImageResource = details.library == 'image resource service' ||
          details.context?.toString().contains('image codec') == true ||
          details.context?.toString().contains('image resource') == true;
      final errStr = details.exception.toString();
      final isNetworkTimeout = details.exception is SocketException ||
          details.exception is HttpException ||
          errStr.contains('SocketException') ||
          errStr.contains('Connection timed out') ||
          errStr.contains('UNAVAILABLE') ||
          errStr.contains('Unable to resolve host') ||
          errStr.contains('UnknownHostException') ||
          errStr.contains('cloud_firestore/unavailable') ||
          errStr.contains('EAI_NODATA') ||
          errStr.contains('android_getaddrinfo') ||
          errStr.contains('GaiException') ||
          errStr.contains('End of stream') ||
          errStr.contains('Failed to resolve name') ||
          errStr.contains('network-request-failed');

      // COMPLETELY SUPPRESS / IGNORE image timeouts, offline disconnects, and silent handled errors
      // so this issue stays completely closed in Firebase Crashlytics
      if (isSilent || isImageResource || isNetworkTimeout) {
        debugPrint('[Crashlytics] Suppressed handled image/network/offline error: ${details.exception}');
        return;
      }

      // Send all genuine crashes to Firebase in release mode
      FirebaseCrashlytics.instance.recordFlutterFatalError(details);
    };

    // Catch asynchronous / platform-level unhandled errors
    PlatformDispatcher.instance.onError = (error, stack) {
      // In debug mode, print locally only; do NOT send to Firebase
      if (kDebugMode) {
        debugPrint('[UncaughtAsyncError]: $error\n$stack');
        return true;
      }

      final errStr = error.toString();
      // Completely suppress socket timeouts, background disconnects, and image codec errors from Firebase
      if (error is SocketException ||
          error is HttpException ||
          errStr.contains('SocketException') ||
          errStr.contains('Connection timed out') ||
          errStr.contains('image codec') ||
          errStr.contains('UNAVAILABLE') ||
          errStr.contains('Unable to resolve host') ||
          errStr.contains('UnknownHostException') ||
          errStr.contains('cloud_firestore/unavailable') ||
          errStr.contains('network-request-failed') ||
          errStr.contains('EAI_NODATA') ||
          errStr.contains('android_getaddrinfo') ||
          errStr.contains('GaiException') ||
          errStr.contains('End of stream') ||
          errStr.contains('Failed to resolve name')) {
        debugPrint('[Crashlytics] Suppressed handled async network/offline error: $error');
        return true; // Handled
      }

      // All real unhandled asynchronous crashes are sent to Firebase as fatal
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
  } catch (e) {
    debugPrint('[Firebase] Initialization skipped or error: $e');
  }

  // Initialize background AudioService with Media Notification settings
  audioHandler = await AudioService.init(
    builder: () => AudioPlayerHandler(),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.whatsplay.music.app.channel.audio',
      androidNotificationChannelName: 'WhatsPlay Music Playback',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
      androidNotificationIcon: 'drawable/ic_notification',
      notificationColor: AppColors.primary,
    ),
  );

  // Register AudioPlayerHandler, LocalDatabaseService, AuthService, and PlayerController globally
  final databaseService = LocalDatabaseService();
  Get.put<ILocalDatabaseService>(databaseService, permanent: true);
  Get.put<AudioPlayerHandler>(audioHandler, permanent: true);
  final equalizerService = await EqualizerService(audioHandler).init();
  Get.put<EqualizerService>(equalizerService, permanent: true);
  Get.put<AuthService>(AuthService(), permanent: true);
  Get.put<NotificationService>(NotificationService(), permanent: true);
  Get.put<AppUpdateService>(AppUpdateService(), permanent: true);
  Get.put<BlendService>(BlendService(), permanent: true);
  Get.put<DeepLinkService>(DeepLinkService(), permanent: true);
  final fontService = await FontService().init();
  Get.put<FontService>(fontService, permanent: true);
  final themeService = await ThemeService().init();
  Get.put<ThemeService>(themeService, permanent: true);
  final appIconService = await AppIconService().init();
  Get.put<AppIconService>(appIconService, permanent: true);
  final languageService = await MusicLanguageService().init();
  Get.put<MusicLanguageService>(languageService, permanent: true);
  Get.put<PlayerController>(
    PlayerController(audioHandler, databaseService: databaseService),
    permanent: true,
  );
  final homeWidgetService = await HomeWidgetService().init();
  Get.put<HomeWidgetService>(homeWidgetService, permanent: true);
  final drivingModeService = await DrivingModeService().init();
  Get.put<DrivingModeService>(drivingModeService, permanent: true);

  final onboardingDone = await OnboardingService().isOnboardingDone();

  final app = WhatsPlayApp(
    initialRoute: onboardingDone ? AppRoutes.catalogue : AppRoutes.onboarding,
  );

  if (kReleaseMode) {
    final clarityConfig = ClarityConfig(
      projectId: 'zqv9rn44lx',
      logLevel: LogLevel.None,
    );

    runApp(
      ClarityWidget(
        app: app,
        clarityConfig: clarityConfig,
      ),
    );
  } else {
    runApp(app);
  }
}

class WhatsPlayApp extends StatelessWidget {
  final String initialRoute;

  const WhatsPlayApp({
    super.key,
    this.initialRoute = AppRoutes.catalogue,
  });

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(
        AppConstants.designWidth,
        AppConstants.designHeight,
      ),
      minTextAdapt: true,
      splitScreenMode: true,
      fontSizeResolver: (num fontSize, ScreenUtil instance) => fontSize.toDouble(),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.noScaling,
          ),
          child: Obx(() {
            final fontFamily = Get.isRegistered<FontService>()
                ? FontService.to.selectedFontFamily.value
                : 'Roboto';
            final themeMode = Get.isRegistered<ThemeService>()
                ? ThemeService.to.selectedThemeMode.value
                : ThemeMode.dark;
            return GetMaterialApp(
              title: AppConstants.appTitle,
              debugShowCheckedModeBanner: false,
              themeMode: themeMode,
              theme: ThemeData(
                brightness: Brightness.light,
                scaffoldBackgroundColor: const Color(0xFFF5F6F8),
                primaryColor: AppColors.primary,
                colorScheme: const ColorScheme.light(
                  primary: AppColors.primary,
                  surface: Color(0xFFFFFFFF),
                ),
                appBarTheme: const AppBarTheme(
                  systemOverlayStyle: SystemUiOverlayStyle(
                    statusBarColor: Colors.transparent,
                    statusBarIconBrightness: Brightness.dark,
                    statusBarBrightness: Brightness.light,
                    systemNavigationBarColor: Colors.transparent,
                    systemNavigationBarIconBrightness: Brightness.dark,
                  ),
                ),
                splashColor: Colors.transparent,
                highlightColor: Colors.transparent,
                hoverColor: Colors.transparent,
                focusColor: Colors.transparent,
                splashFactory: NoSplash.splashFactory,
                listTileTheme: const ListTileThemeData(
                  tileColor: Colors.transparent,
                  selectedTileColor: Colors.transparent,
                ),
                useMaterial3: true,
                fontFamily: fontFamily,
              ),
              darkTheme: ThemeData(
                brightness: Brightness.dark,
                scaffoldBackgroundColor: const Color(0xFF0A0A0A),
                primaryColor: AppColors.primary,
                colorScheme: const ColorScheme.dark(
                  primary: AppColors.primary,
                  surface: Color(0xFF121212),
                ),
                appBarTheme: const AppBarTheme(
                  systemOverlayStyle: SystemUiOverlayStyle(
                    statusBarColor: Colors.transparent,
                    statusBarIconBrightness: Brightness.light,
                    statusBarBrightness: Brightness.dark,
                    systemNavigationBarColor: Colors.transparent,
                    systemNavigationBarIconBrightness: Brightness.light,
                  ),
                ),
                splashColor: Colors.transparent,
                highlightColor: Colors.transparent,
                hoverColor: Colors.transparent,
                focusColor: Colors.transparent,
                splashFactory: NoSplash.splashFactory,
                listTileTheme: const ListTileThemeData(
                  tileColor: Colors.transparent,
                  selectedTileColor: Colors.transparent,
                ),
                useMaterial3: true,
                fontFamily: fontFamily,
              ),
              initialRoute: initialRoute,
              getPages: AppPages.routes,
              defaultTransition: Transition.cupertino,
              transitionDuration: const Duration(milliseconds: 280),
            );
          }),
        );
      },
    );
  }
}
