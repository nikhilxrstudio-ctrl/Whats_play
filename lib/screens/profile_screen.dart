import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../constants/app_colors.dart';
import '../widgets/glass_surface.dart';
import '../widgets/profile_view.dart';
import '../widgets/spotify_back_button.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      extendBodyBehindAppBar: true,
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
          'Profile & Account',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 20.sp,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
      ),
      body: Stack(
        children: [
          // Ambient emerald/primary radial glow at top of screen
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 320.h,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xFF1DB954).withValues(alpha: 0.35),
                    const Color(0xFF0F3E22).withValues(alpha: 0.16),
                    AppColors.background,
                  ],
                ),
              ),
            ),
          ),

          // Scrollable Profile View extending behind the glass AppBar
          Builder(
            builder: (innerContext) => ProfileView(
              topPadding: MediaQuery.paddingOf(innerContext).top,
            ),
          ),
        ],
      ),
    );
  }
}
