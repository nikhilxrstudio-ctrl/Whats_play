import 'dart:async';
import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../constants/app_colors.dart';
import '../constants/app_constants.dart';
import '../controllers/music_controller.dart';
import '../controllers/player_controller.dart';
import '../controllers/section_tracks_controller.dart';
import '../controllers/category_detail_controller.dart';
import '../models/app_update_info.dart';
import '../models/blend_model.dart';
import '../models/playlist_model.dart';
import '../routes/app_routes.dart';
import '../services/app_update_service.dart';
import '../services/auth_service.dart';
import '../services/blend_service.dart';
import '../services/music_language_service.dart';
import '../services/notification_service.dart';
import '../services/song_recognition_service.dart';
import '../widgets/category_selector_bar.dart';
import '../widgets/empty_view.dart';
import '../widgets/error_view.dart';
import '../widgets/glass_surface.dart';
import '../widgets/liked_songs_content.dart';
import '../widgets/loading_view.dart';
import 'liked_songs_screen.dart';
import '../widgets/mini_player_bar.dart';
import '../widgets/music_track_card.dart';
import '../widgets/mood_playlist_sheet.dart';
import '../widgets/song_recognition_sheet.dart';
import '../widgets/playlist_icon_helper.dart';
import '../widgets/profile_view.dart';
import '../widgets/spotify_artist_selector.dart';
import '../widgets/spotify_back_button.dart';
import '../widgets/spotify_bottom_navigation_bar.dart';
import '../widgets/track_options_sheet.dart';

part 'catalogue/home_tab_view.dart';
part 'catalogue/search_tab_view.dart';
part 'catalogue/library_tab_view.dart';
part 'catalogue/catalogue_sheets.dart';

class MusicCatalogueScreen extends StatefulWidget {
  const MusicCatalogueScreen({super.key});

  @override
  State<MusicCatalogueScreen> createState() => _MusicCatalogueScreenState();
}

class _MusicCatalogueScreenState extends State<MusicCatalogueScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final MusicController controller;
  Worker? _tabWorker;
  Timer? _notifPromptTimer;
  int _lastActiveTabIndex = 0;

  late final ScrollController _homeScrollController;
  late final ScrollController _searchBrowseScrollController;
  late final ScrollController _libraryScrollController;
  late final ScrollController _profileScrollController;

  void _resetScrollController(ScrollController scrollCtrl) {
    if (scrollCtrl.hasClients && scrollCtrl.offset != 0.0) {
      scrollCtrl.jumpTo(0.0);
    }
  }

  void _resetTabScrollToTop(int tabIndex) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      switch (tabIndex) {
        case 0:
          _resetScrollController(_homeScrollController);
          break;
        case 1:
          _resetScrollController(_searchBrowseScrollController);
          break;
        case 2:
          _resetScrollController(_libraryScrollController);
          break;
        case 3:
          _resetScrollController(_profileScrollController);
          break;
      }
    });
  }

  @override
  void initState() {
    super.initState();
    controller = Get.find<MusicController>();
    _lastActiveTabIndex = controller.currentTabIndex.value.clamp(0, 3);
    _homeScrollController = ScrollController();
    _searchBrowseScrollController = ScrollController();
    _libraryScrollController = ScrollController();
    _profileScrollController = ScrollController();
    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: _lastActiveTabIndex,
    );
    controller.tabController = _tabController;

    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        final previousIndex = _lastActiveTabIndex;
        final newIndex = _tabController.index;
        if (previousIndex != newIndex) {
          _lastActiveTabIndex = newIndex;
          if (previousIndex == 1) {
            controller.resetSearchToBrowseAll();
          }
          _resetTabScrollToTop(previousIndex);
          controller.currentTabIndex.value = newIndex;
        }
      }
    });

    _tabWorker = ever<int>(controller.currentTabIndex, (newIndex) {
      if (mounted && _tabController.index != newIndex) {
        final previousIndex = _lastActiveTabIndex;
        _lastActiveTabIndex = newIndex;
        if (previousIndex != newIndex) {
          _resetTabScrollToTop(previousIndex);
        }
        _tabController.animateTo(newIndex);
      }
    });

    // Check notification permission, Quick Settings tile intent, and in-app updates when landing in Dashboard
    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      const deviceChannel = MethodChannel('com.whatsplay.music.app/device_actions');
      deviceChannel.setMethodCallHandler((call) async {
        if (call.method == 'onIdentifySongIntent' && mounted) {
          SongRecognitionSheet.show(context);
        } else if (call.method == 'onSpeechPartial') {
          final text = (call.arguments as String?)?.trim() ?? '';
          if (text.isNotEmpty) {
            SongRecognitionService.onPartialText?.call(text);
          }
        } else if (call.method == 'onSpeechRms') {
          final level = (call.arguments as num?)?.toDouble() ?? 0.0;
          SongRecognitionService.onRmsLevel?.call(level);
        }
      });

      WidgetsBinding.instance.addPostFrameCallback((_) {
        _notifPromptTimer = Timer(const Duration(milliseconds: 1000), () async {
          if (!mounted) return;
          try {
            final pendingIdentify =
                await deviceChannel.invokeMethod<bool>('consumePendingIdentifyIntent');
            if ((pendingIdentify ?? false) && mounted) {
              await SongRecognitionSheet.show(context);
              return;
            }
          } catch (_) {}
          if (!mounted) return;
          if (Get.isRegistered<NotificationService>()) {
            await NotificationService.to.checkAndPromptInDashboard(context);
          }
          if (!mounted) return;
          if (Get.isRegistered<AppUpdateService>()) {
            await AppUpdateService.to.checkOnDashboardEntry(
              canPresentSheet: () => mounted,
            );
          }
        });
      });
    }
  }

  @override
  void dispose() {
    _notifPromptTimer?.cancel();
    _tabWorker?.dispose();
    if (controller.tabController == _tabController) {
      controller.tabController = null;
    }
    _tabController.dispose();
    _homeScrollController.dispose();
    _searchBrowseScrollController.dispose();
    _libraryScrollController.dispose();
    _profileScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        final wasOnHome = controller.currentTabIndex.value == 0 &&
            !controller.isViewingLikedSongs.value &&
            controller.activeCustomPlaylist.value == null;

        final handled = controller.handleBackPress();
        if (handled) {
          // Only show "Press back again to exit" when user was ALREADY on the root Home tab
          if (wasOnHome) {
            ScaffoldMessenger.of(context).removeCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text(
                  'Press back again to exit',
                  style: TextStyle(color: Colors.white, fontSize: 14),
                ),
                backgroundColor: const Color(0xFF282828),
                duration: const Duration(seconds: 2),
                behavior: SnackBarBehavior.floating,
                margin: EdgeInsets.only(bottom: 80.h, left: 32.w, right: 32.w),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8.r),
                ),
              ),
            );
          } else {
            // Dismiss any existing snackbar when navigating back to Home
            ScaffoldMessenger.of(context).removeCurrentSnackBar();
          }
          return;
        }
        SystemNavigator.pop();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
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
          extendBody: true,
          extendBodyBehindAppBar: true,
          appBar: PreferredSize(
            preferredSize: Size.fromHeight(56.h),
            child: Obx(() {
              final isViewingCustom = controller.activeCustomPlaylist.value != null;
              final isViewingLiked = controller.isViewingLikedSongs.value;
              final isDetail = controller.currentTabIndex.value == 2 &&
                  (isViewingLiked || isViewingCustom);

              if (controller.currentTabIndex.value == 0) {
                return AppBar(
                  backgroundColor: Colors.transparent,
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  flexibleSpace: const GlassSurface(
                    isTopBar: true,
                    child: SizedBox.expand(),
                  ),
                  centerTitle: false,
                  titleSpacing: 16.w,
                  toolbarHeight: 56.h,
                  title: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6.r),
                        child: Image.asset(
                          'assets/icons/app_logo.png',
                          width: 24.w,
                          height: 24.w,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Icon(
                            Icons.play_circle_fill_rounded,
                            color: AppColors.primary,
                            size: 24.sp,
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Flexible(
                        child: Text(
                          AppConstants.appTitle,
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 18.sp,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                );
              } else if (controller.currentTabIndex.value == 1) {
                return AppBar(
                  backgroundColor: Colors.transparent,
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  flexibleSpace: const GlassSurface(
                    isTopBar: true,
                    child: SizedBox.expand(),
                  ),
                  centerTitle: false,
                  titleSpacing: 16.w,
                  toolbarHeight: 56.h,
                  title: Text(
                    'Search',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 20.sp,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                );
              } else if (controller.currentTabIndex.value == 3) {
                final auth = Get.isRegistered<AuthService>()
                    ? Get.find<AuthService>()
                    : null;
                final isLoggedIn = auth?.isLoggedIn.value ?? false;
                return AppBar(
                  backgroundColor: Colors.transparent,
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  flexibleSpace: const GlassSurface(
                    isTopBar: true,
                    child: SizedBox.expand(),
                  ),
                  centerTitle: false,
                  titleSpacing: 16.w,
                  toolbarHeight: 56.h,
                  title: Text(
                    isLoggedIn ? 'Profile & Account' : 'Guest Profile',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 20.sp,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                );
              } else {
                return AppBar(
                  backgroundColor: Colors.transparent,
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  flexibleSpace: const GlassSurface(
                    isTopBar: true,
                    child: SizedBox.expand(),
                  ),
                  centerTitle: false,
                  titleSpacing: 16.w,
                  toolbarHeight: 56.h,
                  leading: isDetail
                      ? SpotifyBackButton(
                          onPressed: () {
                            if (controller.isViewingLikedSongs.value) {
                              controller.closeLikedSongs();
                            } else {
                              controller.closeCustomPlaylist();
                            }
                          },
                        )
                      : null,
                  title: Text(
                    controller.isViewingLikedSongs.value
                        ? 'Liked Songs'
                        : controller.activeCustomPlaylist.value != null
                            ? controller.activeCustomPlaylist.value!.name
                            : 'Your Library',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 20.sp,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  actions: [
                    if (!isDetail) ...[
                      IconButton(
                        icon: Icon(
                          CupertinoIcons.search,
                          color: AppColors.textPrimary,
                          size: 20.sp,
                        ),
                        onPressed: () => controller.changeTab(1),
                      ),
                      IconButton(
                        icon: Icon(
                          CupertinoIcons.plus,
                          color: AppColors.textPrimary,
                          size: 22.sp,
                        ),
                        onPressed: () => _showCreateOptionsBottomSheet(context),
                      ),
                    ],
                  ],
                );
              }
            }),
          ),
          body: TabBarView(
            controller: _tabController,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              _KeepAliveTab(child: _buildHomeView(context)),
              _KeepAliveTab(child: _buildSearchView(context)),
              _KeepAliveTab(child: _buildLibraryView(context)),
              _KeepAliveTab(
                child: Builder(
                  builder: (innerContext) => ProfileView(
                    topPadding: MediaQuery.paddingOf(innerContext).top,
                    scrollController: _profileScrollController,
                  ),
                ),
              ),
            ],
          ),
          floatingActionButton: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                onTap: () {
                  HapticFeedback.mediumImpact();
                  MoodPlaylistSheet.show(context);
                },
                child: Container(
                  width: 46.w,
                  height: 46.w,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.78),
                      width: 1.4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.22),
                        blurRadius: 12,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: GlassSurface(
                    isTopBar: true,
                    blurSigma: 14.0,
                    topOpacity: 0.32,
                    bottomOpacity: 0.48,
                    borderRadius: BorderRadius.circular(100),
                    child: Center(
                      child: Icon(
                        Icons.auto_awesome_rounded,
                        color: AppColors.primary,
                        size: 22.sp,
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(height: 12.h),
              GestureDetector(
                onTap: () {
                  HapticFeedback.mediumImpact();
                  SongRecognitionSheet.show(context);
                },
                child: Container(
                  width: 54.w,
                  height: 54.w,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.85),
                      width: 1.6,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.28),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: GlassSurface(
                    isTopBar: true,
                    blurSigma: 14.0,
                    topOpacity: 0.32,
                    bottomOpacity: 0.48,
                    borderRadius: BorderRadius.circular(100),
                    child: Padding(
                      padding: EdgeInsets.all(2.5.w),
                      child: ClipOval(
                        child: Image.asset(
                          'assets/icons/app_logo.png',
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Icon(
                            CupertinoIcons.waveform,
                            color: AppColors.primary,
                            size: 26.sp,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Docked Mini Player Bar directly above bottom navigation bar
              if (Get.isRegistered<PlayerController>())
                const MiniPlayerBar(),
              // Spotify-Style Cupertino Bottom Navigation Bar with isolated Obx
              Obx(() {
                final isViewingCustom = controller.activeCustomPlaylist.value != null;
                final isViewingLiked = controller.isViewingLikedSongs.value;
                final isDetail = controller.currentTabIndex.value == 2 &&
                    (isViewingLiked || isViewingCustom);
                return SpotifyBottomNavigationBar(
                  currentIndex: controller.currentTabIndex.value,
                  tabController: _tabController,
                  onTabSelected: (index) {
                    if (index == 0 &&
                        controller.currentTabIndex.value == 0 &&
                        _homeScrollController.hasClients &&
                        _homeScrollController.offset > 0) {
                      _homeScrollController.animateTo(
                        0.0,
                        duration: const Duration(milliseconds: 380),
                        curve: Curves.easeOutCubic,
                      );
                      return;
                    }
                    if (isDetail) {
                      controller.closeLikedSongs();
                      controller.closeCustomPlaylist();
                    }
                    controller.changeTab(index);
                  },
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

}

class _KeepAliveTab extends StatefulWidget {
  final Widget child;
  const _KeepAliveTab({required this.child});

  @override
  State<_KeepAliveTab> createState() => _KeepAliveTabState();
}

class _KeepAliveTabState extends State<_KeepAliveTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

