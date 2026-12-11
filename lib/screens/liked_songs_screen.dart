import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../constants/app_colors.dart';
import '../controllers/player_controller.dart';
import '../widgets/glass_surface.dart';
import '../widgets/liked_songs_content.dart';
import '../widgets/mini_player_bar.dart';
import '../widgets/spotify_back_button.dart';

/// Standalone Liked Songs playlist screen (opened directly from Home without
/// the main bottom navigation bar).
class LikedSongsScreen extends StatelessWidget {
  const LikedSongsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness:
            AppColors.isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness:
            AppColors.isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness:
            AppColors.isDark ? Brightness.light : Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Scaffold(
        backgroundColor: AppColors.background,
        extendBodyBehindAppBar: true,
        extendBody: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          toolbarHeight: 56.h,
          leadingWidth: 52.w,
          titleSpacing: 8.w,
          leading: const SpotifyBackButton(),
          flexibleSpace: const GlassSurface(
            isTopBar: true,
            child: SizedBox.expand(),
          ),
          title: Text(
            'Liked Songs',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 20.sp,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
        ),
        body: const LikedSongsContent(),
        bottomNavigationBar: SafeArea(
          top: false,
          bottom: true,
          child: Get.isRegistered<PlayerController>()
              ? const MiniPlayerBar()
              : const SizedBox.shrink(),
        ),
      ),
    );
  }
}
