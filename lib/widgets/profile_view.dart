import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../constants/app_colors.dart';
import '../constants/app_constants.dart';
import '../controllers/music_controller.dart';
import '../controllers/player_controller.dart';
import '../routes/app_routes.dart';
import '../screens/liked_songs_screen.dart';
import '../services/app_icon_service.dart';
import '../services/app_update_service.dart';
import '../services/auth_service.dart';
import '../services/download_permission_service.dart';
import '../services/driving_mode_service.dart';
import '../services/font_service.dart';
import '../services/music_language_service.dart';
import '../services/notification_service.dart';
import '../services/onboarding_service.dart';
import '../services/theme_service.dart';
import '../widgets/download_permission_sheet.dart';
import 'glass_surface.dart';
import 'home_widget_sheet.dart';
import 'notification_permission_sheet.dart';

class ProfileView extends StatelessWidget {
  final double topPadding;
  final ScrollController? scrollController;

  const ProfileView({
    super.key,
    this.topPadding = 0.0,
    this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    final auth = Get.isRegistered<AuthService>()
        ? Get.find<AuthService>()
        : Get.put(AuthService());
    final playerCtrl = Get.isRegistered<PlayerController>()
        ? Get.find<PlayerController>()
        : null;
    final musicCtrl = Get.isRegistered<MusicController>()
        ? Get.find<MusicController>()
        : null;

    return Obx(() {
      final isLoggedIn = auth.isLoggedIn.value;

      return ListView(
        controller: scrollController,
        physics: const AlwaysScrollableScrollPhysics(
          parent: ClampingScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(
          18.w,
          12.h + topPadding,
          18.w,
          12.h + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          // Hero User Profile Card
          if (isLoggedIn)
            _buildLoggedInHeader(context, auth)
          else
            _buildLoggedOutHeader(context, auth),

          SizedBox(height: 24.h),

          // Vibrant 4-Grid Activity Section
          _buildActivitySection(context, playerCtrl, musicCtrl),

          SizedBox(height: 24.h),

          // User's Music Preferences Section
          _buildMusicPreferencesSection(context, musicCtrl),

          SizedBox(height: 24.h),

          // Audio & Streaming Preferences Section
          _buildPreferencesSection(context),

          SizedBox(height: 24.h),

          // Feedback & Support Section
          _buildFeedbackSection(),

          SizedBox(height: 24.h),

          // Sign Out Button (if logged in)
          if (isLoggedIn) ...[
            _buildSignOutButton(context, auth),
            SizedBox(height: 24.h),
          ],

          // Footer
          _buildAppInfoFooter(),
          SizedBox(height: 60.h),
        ],
      );
    });
  }

  Widget _buildLoggedInHeader(BuildContext context, AuthService auth) {
    final name = auth.userName.value.isNotEmpty ? auth.userName.value : 'Music Lover';
    final email = auth.userEmail.value.isNotEmpty ? auth.userEmail.value : 'Google Account Connected';
    final photo = auth.userPhotoUrl.value;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(
          color: AppColors.cardBorder,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: AppColors.isDark ? 0.25 : 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          // Clean Avatar with Subtle Ring
          Container(
            padding: EdgeInsets.all(2.5.w),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.cardBorder,
                width: 1.5,
              ),
            ),
            child: CircleAvatar(
              radius: 26.r,
              backgroundColor: AppColors.surfaceLight,
              backgroundImage: photo.isNotEmpty ? NetworkImage(photo) : null,
              onBackgroundImageError: photo.isNotEmpty
                  ? (exception, stackTrace) {
                      debugPrint('[ProfileView] Avatar load error: $exception');
                    }
                  : null,
              child: photo.isEmpty
                  ? Icon(
                      CupertinoIcons.person_fill,
                      size: 26.sp,
                      color: AppColors.primary,
                    )
                  : null,
            ),
          ),
          SizedBox(width: 16.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 18.5.sp,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    SizedBox(width: 6.w),
                    Icon(
                      Icons.verified_rounded,
                      color: AppColors.primary,
                      size: 18.sp,
                    ),
                  ],
                ),
                SizedBox(height: 4.h),
                Text(
                  email,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5.sp,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoggedOutHeader(BuildContext context, AuthService auth) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color: AppColors.cardBorder,
          width: 1,
        ),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10.r),
            child: Image.asset(
              'assets/icons/app_logo.png',
              width: 42.w,
              height: 42.w,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                width: 42.w,
                height: 42.w,
                color: AppColors.surfaceLight,
                child: const Icon(Icons.music_note_rounded, color: AppColors.primary),
              ),
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Sign in to WhatsPlay',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14.5.sp,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                SizedBox(height: 2.h),
                Text(
                  'Sync liked songs & playlists',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 11.5.sp,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 10.w),
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(20.r),
              onTap: auth.isLoading.value
                  ? null
                  : () async {
                      HapticFeedback.mediumImpact();
                      final success = await auth.signInWithGoogle(source: 'your_library');
                      if (success) {
                        Get.snackbar(
                          'Welcome!',
                          'Signed in successfully as ${auth.userName.value}',
                          snackPosition: SnackPosition.BOTTOM,
                          backgroundColor: AppColors.surface,
                          colorText: Colors.white,
                          duration: const Duration(seconds: 3),
                        );
                      }
                    },
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(20.r),
                ),
                child: auth.isLoading.value
                    ? SizedBox(
                        width: 16.w,
                        height: 16.w,
                        child: const CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.black),
                        ),
                      )
                    : Text(
                        'Sign In',
                        style: TextStyle(
                          color: Colors.black,
                          fontSize: 12.5.sp,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivitySection(
    BuildContext context,
    PlayerController? playerCtrl,
    MusicController? musicCtrl,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'YOUR ACTIVITY',
          style: TextStyle(
            color: AppColors.textMuted,
            fontSize: 11.5.sp,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
        SizedBox(height: 12.h),
        Row(
          children: [
            Expanded(
              child: _buildActivityCard(
                icon: CupertinoIcons.heart_fill,
                accentColor: const Color(0xFFE040FB),
                gradientColors: [
                  const Color(0xFF8E24AA).withValues(alpha: 0.28),
                  AppColors.surface,
                ],
                title: 'Liked Songs',
                value: '${playerCtrl?.likedTracks.length ?? 0}',
                subtitle: 'Tracks saved',
                onTap: () {
                  Get.back();
                  Get.to(
                    () => const LikedSongsScreen(),
                    transition: Transition.cupertino,
                  );
                },
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: _buildActivityCard(
                icon: CupertinoIcons.arrow_down_circle_fill,
                accentColor: const Color(0xFF00E5FF),
                gradientColors: [
                  const Color(0xFF0288D1).withValues(alpha: 0.28),
                  AppColors.surface,
                ],
                title: 'Downloads',
                value: '${playerCtrl?.downloadedTracks.length ?? 0}',
                subtitle: 'Offline tracks',
                onTap: () {
                  Get.back();
                  musicCtrl?.openDownloadedLibrary();
                },
              ),
            ),
          ],
        ),
        SizedBox(height: 12.h),
        Row(
          children: [
            Expanded(
              child: _buildActivityCard(
                icon: CupertinoIcons.music_albums_fill,
                accentColor: AppColors.primary,
                gradientColors: [
                  const Color(0xFF1DB954).withValues(alpha: 0.28),
                  AppColors.surface,
                ],
                title: 'Playlists',
                value: '${musicCtrl?.customPlaylists.length ?? 0}',
                subtitle: 'Custom sets',
                onTap: () {
                  Get.back();
                  musicCtrl?.selectLibraryFilter('Playlists');
                  musicCtrl?.changeTab(2);
                },
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: _buildActivityCard(
                icon: CupertinoIcons.clock_fill,
                accentColor: const Color(0xFFFFAB00),
                gradientColors: [
                  const Color(0xFFFF6F00).withValues(alpha: 0.28),
                  AppColors.surface,
                ],
                title: 'History',
                value: '${musicCtrl?.listeningHistory.length ?? 0}',
                subtitle: 'Recently played',
                onTap: () {
                  Get.back();
                  musicCtrl?.selectLibraryFilter('History');
                  musicCtrl?.changeTab(2);
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildActivityCard({
    required IconData icon,
    required Color accentColor,
    required List<Color> gradientColors,
    required String title,
    required String value,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8.r),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 10.h),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(8.r),
            border: Border.all(
              color: AppColors.cardBorder,
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36.w,
                height: 36.w,
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(6.r),
                ),
                child: Icon(icon, color: AppColors.textPrimary, size: 18.sp),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12.5.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      '$value • $subtitle',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 10.5.sp,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                color: AppColors.textMuted,
                size: 11.sp,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreferencesSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'SETTINGS & AUDIO',
          style: TextStyle(
            color: AppColors.textMuted,
            fontSize: 11.5.sp,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
        SizedBox(height: 12.h),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(
              color: AppColors.cardBorder,
              width: 1,
            ),
          ),
          child: Column(
            children: [
              Obx(() {
                final fontService = Get.isRegistered<FontService>()
                    ? FontService.to
                    : null;
                final currentFont = fontService?.selectedFontFamily.value ?? 'Roboto';
                return _buildSettingTile(
                  icon: Icons.font_download_rounded,
                  title: 'App Font Style',
                  subtitle: 'Current: $currentFont • Tap to change',
                  trailing: Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: AppColors.textMuted,
                    size: 13.sp,
                  ),
                  onTap: () => _showFontPickerSheet(context),
                );
              }),
              Divider(height: 1, color: AppColors.cardBorder),
              Obx(() {
                final themeService = Get.isRegistered<ThemeService>()
                    ? ThemeService.to
                    : null;
                final currentTheme = themeService?.currentOption.label ?? 'Dark';
                final currentIcon =
                    themeService?.currentOption.icon ?? Icons.dark_mode_rounded;
                return _buildSettingTile(
                  icon: currentIcon,
                  title: 'App Theme',
                  subtitle: 'Current: $currentTheme • Tap to change',
                  trailing: Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: AppColors.textMuted,
                    size: 13.sp,
                  ),
                  onTap: () => _showThemePickerSheet(context),
                );
              }),
              Divider(height: 1, color: AppColors.cardBorder),
              Obx(() {
                final iconService = Get.isRegistered<AppIconService>()
                    ? AppIconService.to
                    : null;
                final currentName =
                    iconService?.currentOption.displayName ?? 'Classic Emerald';
                return _buildSettingTile(
                  icon: Icons.apps_rounded,
                  title: 'App Icon',
                  subtitle: 'Current: $currentName • Tap to change',
                  trailing: Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: AppColors.textMuted,
                    size: 13.sp,
                  ),
                  onTap: () => _showAppIconPickerSheet(context),
                );
              }),
              Divider(height: 1, color: AppColors.cardBorder),
              _buildSettingTile(
                icon: CupertinoIcons.rectangle_stack,
                title: 'Home Screen Widgets',
                subtitle: '4 styles (4×1, 2×2 Vinyl, 4×2, AI Playlists)',
                trailing: Icon(
                  CupertinoIcons.chevron_forward,
                  color: AppColors.textMuted,
                  size: 14.sp,
                ),
                onTap: () => HomeWidgetSheet.show(context),
              ),
              Divider(height: 1, color: AppColors.cardBorder),
              _buildSettingTile(
                icon: CupertinoIcons.car_detailed,
                title: 'Car / Driving Mode',
                subtitle: '3-card oversized player • Tap to open',
                trailing: Icon(
                  CupertinoIcons.chevron_forward,
                  color: AppColors.textMuted,
                  size: 14.sp,
                ),
                onTap: () {
                  if (Get.isRegistered<DrivingModeService>()) {
                    Get.find<DrivingModeService>().openDrivingMode();
                  }
                },
              ),
              Divider(height: 1, color: AppColors.cardBorder),
              Obx(() {
                final drivingService = Get.isRegistered<DrivingModeService>()
                    ? Get.find<DrivingModeService>()
                    : null;
                final autoOn = drivingService?.autoDetectEnabled.value ?? true;
                return _buildSettingTile(
                  icon: CupertinoIcons.bluetooth,
                  title: 'Auto-Detect Driving Mode',
                  subtitle: 'Auto-open on Car Mode or Bluetooth audio',
                  trailing: Switch.adaptive(
                    value: autoOn,
                    activeTrackColor: AppColors.primary,
                    onChanged: (val) =>
                        drivingService?.setAutoDetectEnabled(val),
                  ),
                  onTap: () => drivingService?.setAutoDetectEnabled(!autoOn),
                );
              }),
              Divider(height: 1, color: AppColors.cardBorder),
              Obx(() {
                final langService = Get.isRegistered<MusicLanguageService>()
                    ? MusicLanguageService.to
                    : null;
                final summary = langService?.displaySummary ?? 'Hindi, Punjabi +1';
                return _buildSettingTile(
                  icon: Icons.language_rounded,
                  title: 'Music Languages',
                  subtitle: '$summary • Shown in Home, Search & Library',
                  trailing: Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: AppColors.textMuted,
                    size: 13.sp,
                  ),
                  onTap: () => _showLanguagePickerSheet(context),
                );
              }),
              Divider(height: 1, color: AppColors.cardBorder),
              Obx(() {
                final notifService = Get.isRegistered<NotificationService>()
                    ? NotificationService.to
                    : null;
                final isEnabled = notifService?.hasPermission.value ?? false;

                return _buildSettingTile(
                  icon: isEnabled
                      ? Icons.notifications_active_rounded
                      : Icons.notifications_off_rounded,
                  title: 'Push Notifications',
                  subtitle: isEnabled
                      ? 'Active • New releases & friend Blends'
                      : 'Disabled • Tap to enable notifications',
                  trailing: Switch.adaptive(
                    value: isEnabled,
                    activeTrackColor: AppColors.primary,
                    onChanged: (val) {
                      NotificationPermissionSheet.show(context, isFromSettings: true);
                    },
                  ),
                  onTap: () {
                    NotificationPermissionSheet.show(context, isFromSettings: true);
                  },
                );
              }),
              Divider(height: 1, color: AppColors.cardBorder),
              Obx(() {
                final updateService = Get.isRegistered<AppUpdateService>()
                    ? AppUpdateService.to
                    : null;
                final isChecking = updateService?.isCheckingUpdate.value ?? false;
                final hasUpdate = updateService?.isUpdateAvailable.value ?? false;
                final latest = updateService?.latestUpdate.value;
                final installed = updateService?.installedVersionLabel.value ?? 'v1.0.20 (21)';

                return _buildSettingTile(
                  icon: Icons.system_update_rounded,
                  title: 'App Updates',
                  subtitle: isChecking
                      ? 'Checking for latest release...'
                      : hasUpdate && latest != null
                          ? 'New ${latest.displayVersion} available (${latest.formattedSize})'
                          : 'Installed: $installed • Tap to check',
                  trailing: isChecking
                      ? SizedBox(
                          width: 18.w,
                          height: 18.w,
                          child: const CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                          ),
                        )
                      : hasUpdate
                          ? Container(
                              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(100.r),
                              ),
                              child: Text(
                                'UPDATE',
                                style: TextStyle(
                                  color: Colors.black,
                                  fontSize: 10.sp,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            )
                          : Icon(
                              Icons.arrow_forward_ios_rounded,
                              color: AppColors.textMuted,
                              size: 13.sp,
                            ),
                  onTap: () async {
                    if (updateService == null) return;
                    final result = await updateService.checkForUpdates(
                      openSheetIfAvailable: true,
                      showLatestFeedback: true,
                    );
                    if (result == null &&
                        updateService.updateErrorMessage.value != null) {
                      Get.snackbar(
                        'Update Check Failed',
                        updateService.updateErrorMessage.value!,
                        snackPosition: SnackPosition.TOP,
                        backgroundColor: AppColors.surface,
                        colorText: Colors.white,
                        duration: const Duration(seconds: 3),
                      );
                    }
                  },
                );
              }),
              Divider(height: 1, color: AppColors.cardBorder),
              FutureBuilder<DownloadPermissionStatus>(
                future: DownloadPermissionService.checkStatus(),
                builder: (ctx, snapshot) {
                  final isGranted = snapshot.data == DownloadPermissionStatus.granted;
                  return _buildSettingTile(
                    icon: Icons.folder_open_rounded,
                    title: 'Download Storage Permission',
                    subtitle: isGranted
                        ? 'Allowed • Ready for offline downloads'
                        : 'Required for offline music downloads',
                    trailing: Icon(
                      isGranted ? Icons.check_circle_rounded : Icons.arrow_forward_ios_rounded,
                      color: isGranted ? AppColors.primary : AppColors.textMuted,
                      size: isGranted ? 18.sp : 13.sp,
                    ),
                    onTap: () {
                      DownloadPermissionSheet.show(context);
                    },
                  );
                },
              ),
              Divider(height: 1, color: AppColors.cardBorder),
              _buildSettingTile(
                icon: Icons.high_quality_rounded,
                title: 'Streaming Quality',
                subtitle: 'High (320 kbps AAC & MP3)',
              ),
              Divider(height: 1, color: AppColors.cardBorder),
              _buildSettingTile(
                icon: Icons.offline_pin_rounded,
                title: 'Offline Storage',
                subtitle: 'Private app sandbox cache for downloaded songs',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMusicPreferencesSection(
    BuildContext context,
    MusicController? musicCtrl,
  ) {
    final savedGenres = (musicCtrl?.userFavoriteCategories ?? <String>[])
        .where((g) => g != 'All')
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'YOUR MUSIC PREFERENCES',
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 11.5.sp,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
            ),
            GestureDetector(
              onTap: () => _showPreferencesEditor(context, musicCtrl),
              child: Text(
                'Edit',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 12.h),
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(
              color: AppColors.cardBorder,
              width: 1,
            ),
          ),
          child: savedGenres.isEmpty
              ? Row(
                  children: [
                    Icon(
                      CupertinoIcons.sparkles,
                      color: AppColors.primary,
                      size: 18.sp,
                    ),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: Text(
                        'All genres selected • Tap Edit to customize your taste',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12.5.sp,
                        ),
                      ),
                    ),
                  ],
                )
              : Wrap(
                  spacing: 8.w,
                  runSpacing: 8.h,
                  children: savedGenres.map((genre) {
                    return Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 12.w,
                        vertical: 6.h,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceLight,
                        borderRadius: BorderRadius.circular(20.r),
                        border: Border.all(
                          color: AppColors.cardBorder,
                        ),
                      ),
                      child: Text(
                        genre,
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    );
                  }).toList(),
                ),
        ),
      ],
    );
  }

  void _showPreferencesEditor(
    BuildContext context,
    MusicController? musicCtrl,
  ) {
    const availableGenres = [
      'Bollywood',
      'Punjabi',
      'Gujarati',
      'Romantic',
      'Party',
      'Pop',
      'Hip-Hop/Rap',
      'Rock',
      'Lo-Fi',
      'Chill',
      'Classical',
      'R&B / Soul',
      'Electronic',
      'Jazz',
      'Acoustic',
    ];
    final selected = (musicCtrl?.userFavoriteCategories ?? <String>[])
        .where((g) => g != 'All')
        .toSet();

    Get.bottomSheet<void>(
      StatefulBuilder(
        builder: (ctx, setModalState) => GlassSurface(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
          topOpacity: 0.72,
          bottomOpacity: 0.88,
          child: SafeArea(
              top: false,
              child: SizedBox(
                width: double.infinity,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 20.h),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40.w,
                          height: 4.h,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(100.r),
                          ),
                        ),
                      ),
                      SizedBox(height: 14.h),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Edit Music Preferences',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 18.sp,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () => Navigator.of(ctx).maybePop(),
                            borderRadius: BorderRadius.circular(20.r),
                            child: Container(
                              padding: EdgeInsets.all(6.w),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceLight,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.close_rounded,
                                color: AppColors.textSecondary,
                                size: 18.sp,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 6.h),
                      Text(
                        'Choose genres you love for Home chips & recommendations.',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12.5.sp,
                        ),
                      ),
                      SizedBox(height: 16.h),
                      Wrap(
                        spacing: 8.w,
                        runSpacing: 8.h,
                        children: availableGenres.map((genre) {
                          final isSelected = selected.contains(genre);
                          return GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setModalState(() {
                                if (isSelected) {
                                  selected.remove(genre);
                                } else {
                                  selected.add(genre);
                                }
                              });
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: EdgeInsets.symmetric(
                                horizontal: 16.w,
                                vertical: 8.h,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.primary
                                    : AppColors.surfaceLight,
                                borderRadius: BorderRadius.circular(20.r),
                              ),
                              child: Text(
                                genre,
                                style: TextStyle(
                                  color: isSelected
                                      ? Colors.black
                                      : AppColors.textPrimary,
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      SizedBox(height: 22.h),
                      SizedBox(
                        width: double.infinity,
                        height: 46.h,
                        child: ElevatedButton(
                          onPressed: () async {
                            final list = selected.toList();
                            await OnboardingService().saveGenres(list);
                            await musicCtrl?.loadCategoryPreferences();
                            if (Get.isRegistered<NotificationService>()) {
                              NotificationService.to.syncGenreTopicSubscriptions(list);
                            }
                            if (ctx.mounted) Navigator.of(ctx).pop();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(23.r),
                            ),
                            textStyle: TextStyle(
                              fontSize: 14.sp,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          child: const Text('Save Preferences'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      isScrollControlled: true,
    );
  }

  void _showLanguagePickerSheet(BuildContext context) {
    final langService = Get.isRegistered<MusicLanguageService>()
        ? MusicLanguageService.to
        : Get.put(MusicLanguageService(), permanent: true);
    final selected = langService.selectedLanguages.toSet();

    Get.bottomSheet<void>(
      StatefulBuilder(
        builder: (ctx, setModalState) => GlassSurface(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
          topOpacity: AppColors.isDark ? 0.72 : 0.86,
          bottomOpacity: AppColors.isDark ? 0.88 : 0.96,
          child: SafeArea(
            top: false,
            child: SizedBox(
              width: double.infinity,
              child: Padding(
                padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 20.h),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40.w,
                        height: 4.h,
                        decoration: BoxDecoration(
                          color: AppColors.textMuted.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(2.r),
                        ),
                      ),
                    ),
                    SizedBox(height: 16.h),
                    Text(
                      'Music Languages',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 18.sp,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      'Select languages to prioritize in Home, Search & Library.',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5.sp,
                      ),
                    ),
                    SizedBox(height: 16.h),
                    Wrap(
                      spacing: 8.w,
                      runSpacing: 10.h,
                      children: MusicLanguageService.availableLanguages.map((opt) {
                        final isOn = selected.contains(opt.name);
                        return GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setModalState(() {
                              if (isOn) {
                                selected.remove(opt.name);
                              } else {
                                selected.add(opt.name);
                              }
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: EdgeInsets.symmetric(
                              horizontal: 14.w,
                              vertical: 9.h,
                            ),
                            decoration: BoxDecoration(
                              color: isOn
                                  ? AppColors.surfaceHighlight
                                  : AppColors.surface,
                              borderRadius: BorderRadius.circular(22.r),
                              border: Border.all(
                                color: isOn
                                    ? AppColors.primary
                                    : AppColors.cardBorder,
                                width: isOn ? 1.3 : 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${opt.name} · ${opt.nativeLabel}',
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 12.5.sp,
                                    fontWeight:
                                        isOn ? FontWeight.w700 : FontWeight.w500,
                                  ),
                                ),
                                if (isOn) ...[
                                  SizedBox(width: 6.w),
                                  Icon(
                                    Icons.check_circle_rounded,
                                    color: AppColors.primary,
                                    size: 15.sp,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    SizedBox(height: 20.h),
                    SizedBox(
                      width: double.infinity,
                      height: 46.h,
                      child: ElevatedButton(
                        onPressed: () async {
                          HapticFeedback.mediumImpact();
                          await langService.saveLanguages(selected.toList());
                          if (Get.isRegistered<MusicController>()) {
                            Get.find<MusicController>().loadSuggestions();
                          }
                          Get.back();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.black,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24.r),
                          ),
                          elevation: 0,
                        ),
                        child: Text(
                          'Save Languages',
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      isScrollControlled: true,
    );
  }

  void _showAppIconPickerSheet(BuildContext context) {
    final iconService = Get.isRegistered<AppIconService>()
        ? AppIconService.to
        : Get.put(AppIconService(), permanent: true);

    Get.bottomSheet<void>(
      GlassSurface(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
        topOpacity: AppColors.isDark ? 0.72 : 0.86,
        bottomOpacity: AppColors.isDark ? 0.88 : 0.96,
        child: SafeArea(
          top: false,
          child: SizedBox(
            width: double.infinity,
            child: Padding(
              padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 20.h),
              child: Obx(() {
                final activeId = iconService.selectedIconId.value;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40.w,
                        height: 4.h,
                        decoration: BoxDecoration(
                          color: AppColors.textMuted.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(2.r),
                        ),
                      ),
                    ),
                    SizedBox(height: 16.h),
                    Text(
                      'Choose App Icon',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 18.sp,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      'Pick your favorite WhatsPlay launcher icon style. Your home screen updates in a few seconds.',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5.sp,
                      ),
                    ),
                    SizedBox(height: 16.h),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.of(context).size.height * 0.5,
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: AppIconService.availableIcons.length,
                        separatorBuilder: (_, _) => SizedBox(height: 10.h),
                        itemBuilder: (context, index) {
                          final option = AppIconService.availableIcons[index];
                          final isSelected = option.id == activeId;
                          return InkWell(
                            borderRadius: BorderRadius.circular(16.r),
                            onTap: () async {
                              HapticFeedback.selectionClick();
                              final switched =
                                  await iconService.setAppIcon(option.id);
                              if (Get.isBottomSheetOpen == true) {
                                Get.back<void>();
                              }
                              if (switched) {
                                Get.snackbar(
                                  'App Icon Saved',
                                  '${option.displayName} will update after you close or restart the app.',
                                  snackPosition: SnackPosition.BOTTOM,
                                  backgroundColor: AppColors.surfaceLight,
                                  colorText: AppColors.textPrimary,
                                  duration: const Duration(seconds: 3),
                                );
                              }
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: EdgeInsets.all(12.w),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.surfaceHighlight
                                    : AppColors.surface,
                                borderRadius: BorderRadius.circular(14.r),
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.primary
                                      : AppColors.cardBorder,
                                  width: isSelected ? 1.2 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12.r),
                                    child: Image.asset(
                                      option.assetPath,
                                      width: 46.w,
                                      height: 46.w,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  SizedBox(width: 12.w),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                option.displayName,
                                                style: TextStyle(
                                                  color: AppColors.textPrimary,
                                                  fontSize: 14.5.sp,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            SizedBox(width: 8.w),
                                            Container(
                                              padding: EdgeInsets.symmetric(
                                                horizontal: 7.w,
                                                vertical: 2.h,
                                              ),
                                              decoration: BoxDecoration(
                                                color: AppColors.surfaceLight,
                                                borderRadius:
                                                    BorderRadius.circular(6.r),
                                              ),
                                              child: Text(
                                                option.badge,
                                                style: TextStyle(
                                                  color: AppColors.textSecondary,
                                                  fontSize: 10.sp,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        SizedBox(height: 3.h),
                                        Text(
                                          option.tagline,
                                          style: TextStyle(
                                            color: AppColors.textSecondary,
                                            fontSize: 11.5.sp,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(width: 8.w),
                                  Icon(
                                    isSelected
                                        ? Icons.check_circle_rounded
                                        : Icons.radio_button_unchecked_rounded,
                                    color: isSelected
                                        ? AppColors.primary
                                        : AppColors.textMuted,
                                    size: 20.sp,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
        ),
      ),
      barrierColor: Colors.black.withValues(alpha: 0.45),
      isScrollControlled: true,
    );
  }

  void _showThemePickerSheet(BuildContext context) {
    final themeService = Get.isRegistered<ThemeService>()
        ? ThemeService.to
        : Get.put(ThemeService(), permanent: true);

    Get.bottomSheet<void>(
      GlassSurface(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
        topOpacity: AppColors.isDark ? 0.72 : 0.86,
        bottomOpacity: AppColors.isDark ? 0.88 : 0.96,
        child: SafeArea(
          top: false,
          child: SizedBox(
            width: double.infinity,
            child: Padding(
              padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 20.h),
              child: Obx(() {
                final activeMode = themeService.selectedThemeMode.value;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40.w,
                        height: 4.h,
                        decoration: BoxDecoration(
                          color: AppColors.textMuted.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(2.r),
                        ),
                      ),
                    ),
                    SizedBox(height: 16.h),
                    Text(
                      'App Theme',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 18.sp,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      'Choose Dark, Light, or follow your device setting.',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5.sp,
                      ),
                    ),
                    SizedBox(height: 16.h),
                    for (final option in ThemeService.availableThemes) ...[
                      InkWell(
                        onTap: () async {
                          HapticFeedback.selectionClick();
                          Get.back();
                          await themeService.setThemeMode(option.mode);
                        },
                        borderRadius: BorderRadius.circular(14.r),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 14.w,
                            vertical: 12.h,
                          ),
                          decoration: BoxDecoration(
                            color: activeMode == option.mode
                                ? AppColors.surfaceHighlight
                                : AppColors.surface,
                            borderRadius: BorderRadius.circular(14.r),
                            border: Border.all(
                              color: activeMode == option.mode
                                  ? AppColors.primary
                                  : AppColors.cardBorder,
                              width: activeMode == option.mode ? 1.2 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 38.w,
                                height: 38.w,
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceLight,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  option.icon,
                                  color: AppColors.textPrimary,
                                  size: 19.sp,
                                ),
                              ),
                              SizedBox(width: 12.w),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      option.label,
                                      style: TextStyle(
                                        color: AppColors.textPrimary,
                                        fontSize: 15.sp,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    SizedBox(height: 2.h),
                                    Text(
                                      option.subtitle,
                                      style: TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 12.sp,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                activeMode == option.mode
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                color: activeMode == option.mode
                                    ? AppColors.primary
                                    : AppColors.textMuted,
                                size: 20.sp,
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(height: 10.h),
                    ],
                  ],
                );
              }),
            ),
          ),
        ),
      ),
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      isScrollControlled: true,
    );
  }

  void _showFontPickerSheet(BuildContext context) {
    final fontService = Get.isRegistered<FontService>() ? FontService.to : null;

    Get.bottomSheet<void>(
      GlassSurface(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
        topOpacity: 0.72,
        bottomOpacity: 0.88,
        child: SafeArea(
            top: false,
            child: SizedBox(
              width: double.infinity,
              child: Padding(
                padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 20.h),
                child: Obx(() {
                  final activeFamily =
                      fontService?.selectedFontFamily.value ?? 'Roboto';
                  return ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(context).height * 0.78,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                      Center(
                        child: Container(
                          width: 40.w,
                          height: 4.h,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(100.r),
                          ),
                        ),
                      ),
                      SizedBox(height: 14.h),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Choose App Font',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 18.sp,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () => Get.back(),
                            borderRadius: BorderRadius.circular(20.r),
                            child: Container(
                              padding: EdgeInsets.all(6.w),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceLight,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.close_rounded,
                                color: AppColors.textSecondary,
                                size: 18.sp,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 6.h),
                      Text(
                        'Select a font family for the entire WhatsPlay app.',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12.5.sp,
                        ),
                      ),
                      SizedBox(height: 14.h),
                      Flexible(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: FontService.availableFonts.map((font) {
                        final isSelected = activeFamily == font.fontFamily;
                        return Padding(
                          padding: EdgeInsets.only(bottom: 8.h),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12.r),
                              onTap: () async {
                                HapticFeedback.selectionClick();
                                await fontService?.setFontFamily(font.fontFamily);
                                Get.back();
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: EdgeInsets.symmetric(
                                  horizontal: 14.w,
                                  vertical: 11.h,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.surfaceHighlight
                                      : AppColors.surface,
                                  borderRadius: BorderRadius.circular(12.r),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.primary
                                        : AppColors.cardBorder,
                                    width: isSelected ? 1.2 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Text(
                                                font.displayName,
                                                style: TextStyle(
                                                  fontFamily: font.fontFamily,
                                                  color: AppColors.textPrimary,
                                                  fontSize: 15.sp,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              SizedBox(width: 8.w),
                                              Container(
                                                padding: EdgeInsets.symmetric(
                                                  horizontal: 8.w,
                                                  vertical: 2.h,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: AppColors.surfaceLight,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                    100.r,
                                                  ),
                                                ),
                                                child: Text(
                                                  font.badge,
                                                  style: TextStyle(
                                                    color: AppColors.textSecondary,
                                                    fontSize: 10.sp,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          SizedBox(height: 2.h),
                                          Text(
                                            font.tagline,
                                            style: TextStyle(
                                              fontFamily: font.fontFamily,
                                              color: AppColors.textMuted,
                                              fontSize: 11.5.sp,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      isSelected
                                          ? Icons.check_circle_rounded
                                          : Icons.radio_button_unchecked_rounded,
                                      color: isSelected
                                          ? AppColors.primary
                                          : AppColors.textMuted,
                                      size: 20.sp,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
                }),
              ),
            ),
          ),
        ),
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      isScrollControlled: true,
    );
  }

  Widget _buildFeedbackSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'FEEDBACK & SUPPORT',
          style: TextStyle(
            color: AppColors.textMuted,
            fontSize: 11.5.sp,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
        SizedBox(height: 12.h),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(
              color: AppColors.cardBorder,
              width: 1,
            ),
          ),
          child: _buildSettingTile(
            icon: CupertinoIcons.chat_bubble_text_fill,
            title: 'Send Feedback & Bug Report',
            subtitle: 'Report bugs, request features, or share suggestions',
            trailing: Icon(
              Icons.arrow_forward_ios_rounded,
              color: AppColors.textMuted,
              size: 13.sp,
            ),
            onTap: () => Get.toNamed(AppRoutes.feedback),
          ),
        ),
      ],
    );
  }

  Widget _buildSettingTile({
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    final content = Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 13.h),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(8.w),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.textPrimary, size: 19.sp),
          ),
          SizedBox(width: 14.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 2.h),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11.5.sp,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[
            SizedBox(width: 8.w),
            trailing,
          ],
        ],
      ),
    );

    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16.r),
        child: content,
      );
    }
    return content;
  }

  Widget _buildSignOutButton(BuildContext context, AuthService auth) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        Get.defaultDialog(
          title: 'Sign Out',
          titleStyle: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 18.sp,
            fontWeight: FontWeight.bold,
          ),
          backgroundColor: AppColors.surfaceLight,
          radius: 14.r,
          content: Padding(
            padding: EdgeInsets.symmetric(horizontal: 8.w),
            child: Text(
              'Are you sure you want to sign out of your Google account?',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13.sp,
              ),
            ),
          ),
          textConfirm: 'Sign Out',
          textCancel: 'Cancel',
          confirmTextColor: Colors.white,
          cancelTextColor: AppColors.textSecondary,
          buttonColor: const Color(0xFFD32F2F),
          onConfirm: () {
            Get.back();
            auth.signOut();
          },
        );
      },
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(vertical: 13.h),
        decoration: BoxDecoration(
          color: Colors.red.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(
            color: Colors.red.withValues(alpha: 0.4),
            width: 1.2.w,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.logout_rounded, color: Colors.redAccent, size: 18.sp),
            SizedBox(width: 8.w),
            Text(
              'Sign Out of Google',
              style: TextStyle(
                color: Colors.redAccent,
                fontSize: 14.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppInfoFooter() {
    final versionLabel = Get.isRegistered<AppUpdateService>()
        ? AppUpdateService.to.installedVersionLabel.value
        : 'v1.0.16';
    return Column(
      children: [
        Text(
          '${AppConstants.appTitle} • $versionLabel',
          style: TextStyle(
            color: AppColors.textMuted,
            fontSize: 11.5.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(height: 3.h),
        Text(
          'Crafted with ❤️ by Nikhil',
          style: TextStyle(
            color: AppColors.textMuted,
            fontSize: 11.sp,
          ),
        ),
      ],
    );
  }
}
