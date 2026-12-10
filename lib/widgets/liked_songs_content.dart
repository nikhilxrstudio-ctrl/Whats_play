import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../constants/app_colors.dart';
import '../controllers/player_controller.dart';
import '../routes/app_routes.dart';
import 'music_track_card.dart';

/// Reusable Liked Songs playlist header, play CTA, and track list body.
class LikedSongsContent extends StatelessWidget {
  const LikedSongsContent({super.key});

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<PlayerController>()) {
      return const SizedBox.shrink();
    }
    final playerCtrl = Get.find<PlayerController>();

    return Builder(
      builder: (innerContext) {
        final topPadding = MediaQuery.paddingOf(innerContext).top;
        final bottomPadding = MediaQuery.paddingOf(innerContext).bottom;

        return Obx(() {
          // Read RxList synchronously inside Obx so GetX registers subscription properly
          final likedTracks = playerCtrl.likedTracks.toList();

          return Column(
            children: [
              // Large Spotify Liked Songs Playlist Header
              Padding(
                padding: EdgeInsets.only(
                  top: topPadding + 10.h,
                  left: 16.w,
                  right: 16.w,
                  bottom: 10.h,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 80.w,
                      height: 80.w,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF450AF5), Color(0xFFC4EFD9)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(6.r),
                        boxShadow: [
                          BoxShadow(
                            color:
                                const Color(0xFF450AF5).withValues(alpha: 0.35),
                            blurRadius: 12.r,
                            offset: Offset(0, 4.h),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Icon(
                          CupertinoIcons.heart_fill,
                          color: Colors.white,
                          size: 38.sp,
                        ),
                      ),
                    ),
                    SizedBox(width: 14.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Liked Songs',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 20.sp,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                          SizedBox(height: 4.h),
                          Text(
                            '${likedTracks.length} ${likedTracks.length == 1 ? 'song' : 'songs'}',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (likedTracks.isNotEmpty)
                      GestureDetector(
                        onTap: () {
                          playerCtrl.playTrack(
                            likedTracks.first,
                            queue: likedTracks,
                          );
                          Get.toNamed(
                            AppRoutes.player,
                            arguments: likedTracks.first,
                          );
                        },
                        child: Container(
                          width: 48.w,
                          height: 48.w,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.primary,
                          ),
                          child: Icon(
                            Icons.play_arrow_rounded,
                            color: Colors.black,
                            size: 32.sp,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const Divider(color: Color(0xFF1E1E1E), height: 1),
              // Liked Tracks List or Empty State
              Expanded(
                child: likedTracks.isEmpty
                    ? Center(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            24.w,
                            24.w,
                            24.w,
                            24.w + bottomPadding,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                CupertinoIcons.heart,
                                size: 48.sp,
                                color: AppColors.textMuted,
                              ),
                              SizedBox(height: 12.h),
                              Text(
                                'Songs you like will appear here',
                                style: TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 15.sp,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(height: 6.h),
                              Text(
                                'Save songs by tapping the heart icon while playing or browsing.',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12.5.sp,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: EdgeInsets.only(
                          top: 4.h,
                          bottom: 4.h + bottomPadding,
                        ),
                        itemCount: likedTracks.length,
                        itemBuilder: (context, index) {
                          final track = likedTracks[index];
                          return MusicTrackCard(
                            track: track,
                            onTap: () {
                              playerCtrl.playTrack(
                                track,
                                queue: likedTracks,
                              );
                              Get.toNamed(AppRoutes.player, arguments: track);
                            },
                          );
                        },
                      ),
              ),
            ],
          );
        });
      },
    );
  }
}
