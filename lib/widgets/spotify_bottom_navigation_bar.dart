import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../constants/app_colors.dart';
import '../services/auth_service.dart';
import 'glass_surface.dart';

class SpotifyBottomNavigationBar extends StatelessWidget {
  final int currentIndex;
  final TabController? tabController;
  final ValueChanged<int> onTabSelected;

  const SpotifyBottomNavigationBar({
    super.key,
    required this.currentIndex,
    this.tabController,
    required this.onTabSelected,
  });

  static const List<_BottomNavItemData> _tabs = [
    _BottomNavItemData(
      label: 'Home',
      selectedIcon: CupertinoIcons.house_fill,
      unselectedIcon: CupertinoIcons.house,
    ),
    _BottomNavItemData(
      label: 'Search',
      selectedIcon: CupertinoIcons.search,
      unselectedIcon: CupertinoIcons.search,
    ),
    _BottomNavItemData(
      label: 'Your Library',
      selectedIcon: CupertinoIcons.music_albums_fill,
      unselectedIcon: CupertinoIcons.music_albums,
    ),
    _BottomNavItemData(
      label: 'Profile',
      selectedIcon: CupertinoIcons.person_crop_circle_fill,
      unselectedIcon: CupertinoIcons.person_crop_circle,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      child: SafeArea(
        top: false,
        bottom: true,
        child: SizedBox(
          height: 52.h,
          child: Row(
            children: List.generate(_tabs.length, (index) {
              final tab = _tabs[index];
              return _buildTabItem(
                index: index,
                label: tab.label,
                selectedIcon: tab.selectedIcon,
                unselectedIcon: tab.unselectedIcon,
              );
            }),
          ),
        ),
      ),
    );
  }

  Widget _buildTabItem({
    required int index,
    required String label,
    required IconData selectedIcon,
    required IconData unselectedIcon,
  }) {
    final isSelected = currentIndex == index;
    final color = isSelected ? AppColors.primary : AppColors.textMuted;

    if (index == 3 && Get.isRegistered<AuthService>()) {
      final auth = Get.find<AuthService>();
      return Expanded(
        child: Obx(() {
          final isLoggedIn = auth.isLoggedIn.value;
          final photoUrl = auth.userPhotoUrl.value;
          final displayLabel = isLoggedIn ? 'Profile' : 'Guest';

          return InkWell(
            onTap: () => onTabSelected(index),
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedScale(
                  scale: isSelected ? 1.08 : 1.0,
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  child: isLoggedIn
                      ? Container(
                          width: 22.w,
                          height: 22.w,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: isSelected
                                ? [
                                    BoxShadow(
                                      color: AppColors.primary.withValues(alpha: 0.38),
                                      blurRadius: 12,
                                      spreadRadius: 1,
                                    ),
                                  ]
                                : null,
                          ),
                          child: ClipOval(
                            child: photoUrl.isNotEmpty
                                ? Image.network(
                                    photoUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stack) =>
                                        Icon(
                                      selectedIcon,
                                      color: color,
                                      size: 20.sp,
                                    ),
                                  )
                                : Icon(
                                    selectedIcon,
                                    color: color,
                                    size: 20.sp,
                                  ),
                          ),
                        )
                      : Icon(
                          isSelected ? selectedIcon : unselectedIcon,
                          color: color,
                          size: 22.sp,
                          shadows: isSelected
                              ? [
                                  Shadow(
                                    color: AppColors.primary.withValues(alpha: 0.4),
                                    blurRadius: 12,
                                  ),
                                ]
                              : null,
                        ),
                ),
                SizedBox(height: 3.h),
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  style: TextStyle(
                    color: color,
                    fontSize: 10.5.sp,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                  child: Text(
                    displayLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          );
        }),
      );
    }

    return Expanded(
      child: InkWell(
        onTap: () => onTabSelected(index),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              scale: isSelected ? 1.08 : 1.0,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              child: Icon(
                isSelected ? selectedIcon : unselectedIcon,
                color: color,
                size: 22.sp,
                shadows: isSelected
                    ? [
                        Shadow(
                          color: AppColors.primary.withValues(alpha: 0.4),
                          blurRadius: 12,
                        ),
                      ]
                    : null,
              ),
            ),
            SizedBox(height: 3.h),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              style: TextStyle(
                color: color,
                fontSize: 10.5.sp,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
              child: Text(
                index == 3 ? 'Guest' : label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomNavItemData {
  final String label;
  final IconData selectedIcon;
  final IconData unselectedIcon;

  const _BottomNavItemData({
    required this.label,
    required this.selectedIcon,
    required this.unselectedIcon,
  });
}
