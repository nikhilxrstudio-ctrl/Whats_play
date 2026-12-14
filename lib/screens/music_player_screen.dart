import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../constants/app_colors.dart';
import '../controllers/music_controller.dart';
import '../controllers/player_controller.dart';
import '../models/track_model.dart';
import '../services/driving_mode_service.dart';
import '../services/equalizer_service.dart';
import '../services/lyrics_service.dart';
import '../utils/artwork_color_extractor.dart';
import '../widgets/add_to_collection_sheet.dart';
import '../widgets/equalizer_sheet.dart';
import '../widgets/ringtone_cutter_sheet.dart';
import '../widgets/share_story_card_sheet.dart';
import '../widgets/glass_surface.dart';
import '../widgets/spotify_back_button.dart';

class MusicPlayerScreen extends StatefulWidget {
  const MusicPlayerScreen({super.key});

  @override
  State<MusicPlayerScreen> createState() => _MusicPlayerScreenState();
}

class _MusicPlayerScreenState extends State<MusicPlayerScreen> {
  PlayerController get controller => Get.find<PlayerController>();
  Color _artworkColor = const Color(0xFF282828);

  late PageController _artworkPageController;
  late final ScrollController _scrollController;
  final ValueNotifier<double> _scrollProgress = ValueNotifier<double>(0.0);
  final LyricsService _lyricsService = LyricsService();
  String? _currentLyrics;
  bool _isLoadingLyrics = false;
  bool _isLyricsExpanded = false;

  int _currentPage = 0;
  bool _isSwipingFromPage = false;
  bool _isProgrammaticChange = false;
  Timer? _swipeTimer;
  Worker? _trackWorker;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController()..addListener(_handleScroll);
    if (Get.isRegistered<PlayerController>()) {
      final playerCtrl = Get.find<PlayerController>();
      if (Get.arguments is TrackModel) {
        final track = Get.arguments as TrackModel;
        if (playerCtrl.currentTrack.value?.trackId != track.trackId) {
          playerCtrl.playTrack(track);
        }
      }

      if (playerCtrl.playlist.isEmpty) {
        if (Get.isRegistered<MusicController>()) {
          final musicCtrl = Get.find<MusicController>();
          if (musicCtrl.suggestedTracks.isNotEmpty) {
            playerCtrl.playlist.assignAll(musicCtrl.suggestedTracks);
            final idx = playerCtrl.playlist.indexWhere(
              (t) => t.trackId == playerCtrl.currentTrack.value?.trackId,
            );
            playerCtrl.currentIndex.value = idx >= 0 ? idx : 0;
          }
        }
        if (playerCtrl.playlist.isEmpty && playerCtrl.currentTrack.value != null) {
          playerCtrl.playlist.assignAll([playerCtrl.currentTrack.value!]);
          playerCtrl.currentIndex.value = 0;
        }
      }

      final initialIdx = playerCtrl.currentIndex.value.clamp(
        0,
        playerCtrl.playlist.isNotEmpty ? playerCtrl.playlist.length - 1 : 0,
      );
      final loopOffset = playerCtrl.playlist.length > 1
          ? 1000 * playerCtrl.playlist.length
          : 0;
      _currentPage = loopOffset + initialIdx;
      _artworkPageController = PageController(initialPage: _currentPage);

      _trackWorker = ever(playerCtrl.currentTrack, (track) {
        if (track != null && mounted) {
          if (!_isSwipingFromPage) {
            _syncPageToCurrentTrack();
          }
          _loadLyrics(track);
          _updateColor(track.artworkUrl);
        }
      });

      if (playerCtrl.currentTrack.value != null) {
        _loadLyrics(playerCtrl.currentTrack.value!);
      }

      _updateColor(playerCtrl.currentTrack.value?.artworkUrl);
    } else {
      _artworkPageController = PageController();
    }
  }

  void _loadLyrics(TrackModel track) {
    if (!mounted) return;
    setState(() {
      _isLoadingLyrics = true;
      _currentLyrics = null;
    });
    _lyricsService.getLyrics(track).then((lyrics) {
      if (mounted && controller.currentTrack.value?.trackId == track.trackId) {
        setState(() {
          _currentLyrics = lyrics;
          _isLoadingLyrics = false;
        });
      }
    }).catchError((_) {
      if (mounted) setState(() => _isLoadingLyrics = false);
    });
  }

  void _scrollToLyrics() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      360.h,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
  }

  void _scrollToSimilarSongs() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      620.h,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
  }

  void _syncPageToCurrentTrack({bool animate = true}) {
    if (_isSwipingFromPage ||
        !_artworkPageController.hasClients ||
        controller.playlist.isEmpty) {
      return;
    }

    final targetIndex = controller.currentIndex.value;
    final len = controller.playlist.length;
    final currentPage = _artworkPageController.page?.round() ?? _currentPage;

    // Calculate nearest page index where (targetPage % len) == targetIndex
    final currentCycle = (currentPage / len).floor();
    final candidate1 = currentCycle * len + targetIndex;
    final candidate2 = (currentCycle + 1) * len + targetIndex;
    final candidate3 = (currentCycle - 1) * len + targetIndex;

    int targetPage = candidate1;
    if ((candidate2 - currentPage).abs() < (targetPage - currentPage).abs()) {
      targetPage = candidate2;
    }
    if ((candidate3 - currentPage).abs() < (targetPage - currentPage).abs()) {
      targetPage = candidate3;
    }

    if (targetPage == currentPage) return;

    _currentPage = targetPage;
    _isProgrammaticChange = true;

    if (animate) {
      _artworkPageController
          .animateToPage(
            targetPage,
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
          )
          .then((_) {
            if (mounted) _isProgrammaticChange = false;
          });
    } else {
      _artworkPageController.jumpToPage(targetPage);
      _isProgrammaticChange = false;
    }
  }

  void _onArtworkPageChanged(int pageIndex) {
    _currentPage = pageIndex;
    // Disregard intermediate page ticks caused by programmatic animations
    if (_isProgrammaticChange) return;
    if (controller.playlist.isEmpty) return;

    final actualIndex = pageIndex % controller.playlist.length;
    if (actualIndex != controller.currentIndex.value) {
      _isSwipingFromPage = true;
      final track = controller.playlist[actualIndex];
      controller.currentIndex.value = actualIndex;
      controller.playTrack(track);
      _updateColor(track.artworkUrl);
      _loadLyrics(track);

      _swipeTimer?.cancel();
      _swipeTimer = Timer(const Duration(milliseconds: 350), () {
        if (mounted) _isSwipingFromPage = false;
      });
    }
  }

  void _handleNext() {
    _isProgrammaticChange = true;
    controller.playNext();
    _syncPageToCurrentTrack();
  }

  void _handlePrevious() {
    _isProgrammaticChange = true;
    controller.playPrevious();
    _syncPageToCurrentTrack();
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final t = (_scrollController.offset / 48.0).clamp(0.0, 1.0);
    if ((_scrollProgress.value - t).abs() > 0.01) {
      _scrollProgress.value = t;
    }
  }

  @override
  void dispose() {
    _swipeTimer?.cancel();
    _trackWorker?.dispose();
    _artworkPageController.dispose();
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _scrollProgress.dispose();
    super.dispose();
  }

  void _updateColor(String? artworkUrl) {
    if (artworkUrl == null || artworkUrl.isEmpty) {
      if (mounted) setState(() => _artworkColor = const Color(0xFF282828));
      return;
    }
    final cached = ArtworkColorExtractor.getCachedColor(artworkUrl);
    if (cached != null && _artworkColor != cached) {
      if (mounted) setState(() => _artworkColor = cached);
    }
    ArtworkColorExtractor.extractDominantColor(artworkUrl).then((color) {
      if (mounted && _artworkColor != color) {
        setState(() => _artworkColor = color);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<PlayerController>();

    const baseDark = Color(0xFF101010);
    final bgTop = Color.lerp(baseDark, _artworkColor, 0.68)!;
    final bgMid = Color.lerp(baseDark, _artworkColor, 0.28)!;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Color(0xFF080808),
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          // Full-screen Spotify-style ambient gradient derived from song artwork
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [bgTop, bgMid, baseDark, const Color(0xFF080808)],
            stops: const [0.0, 0.38, 0.72, 1.0],
          ),
        ),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            scrolledUnderElevation: 0,
            elevation: 0,
            flexibleSpace: ValueListenableBuilder<double>(
              valueListenable: _scrollProgress,
              builder: (context, t, _) {
                if (t <= 0.0) return const SizedBox.shrink();
                return GlassSurface(
                  isTopBar: true,
                  blurSigma: 16.0 * t,
                  topOpacity: 0.34 * t,
                  bottomOpacity: 0.54 * t,
                  tintColor: Color.lerp(AppColors.bottomBar, _artworkColor, 0.22)!,
                  child: const SizedBox.expand(),
                );
              },
            ),
            leading: const SpotifyBackButton(),
            centerTitle: true,
            title: Column(
              children: [
                Text(
                  'PLAYING FROM CATALOGUE',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 10.sp,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2,
                  ),
                ),
                SizedBox(height: 2.h),
                Obx(() => Text(
                      controller.currentTrack.value?.albumName ?? 'Now Playing',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    )),
              ],
            ),
            actions: [
              IconButton(
                icon: Icon(
                  Icons.more_vert_rounded,
                  size: 22.sp,
                  color: Colors.white,
                ),
                onPressed: () {
                  final track = controller.currentTrack.value;
                  if (track != null) {
                    AddToCollectionSheet.show(context, track);
                  }
                },
              ),
            ],
          ),
          body: Obx(() {
            final track = controller.currentTrack.value;
            if (track == null) {
              return Center(
                child: Text(
                  'No track selected',
                  style: TextStyle(color: const Color(0xFFB3B3B3)),
                ),
              );
            }

            final topInset = MediaQuery.paddingOf(context).top + kToolbarHeight;
            return SafeArea(
              top: false,
              child: SingleChildScrollView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(
                  parent: ClampingScrollPhysics(),
                ),
                padding: EdgeInsets.fromLTRB(24.w, topInset, 24.w, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: 6.h),
                    // Spotify Large Square Artwork with ambient shadow & interactive swipe carousel
                    _buildArtworkCarousel(controller),
                    SizedBox(height: 18.h),
                    // Track Info Header (Title, Artist, Like Heart, Download)
                    _buildTrackInfo(context, track),
                    SizedBox(height: 10.h),
                    // Subtle Media Notification Active Badge
                    _buildMediaNotificationBadge(),
                    SizedBox(height: 14.h),
                    // Progress Slider & Timestamps
                    _buildProgressSlider(context),
                    SizedBox(height: 10.h),
                    // Playback Controls Row (Spotify Shuffle, Prev, White Play/Pause, Next, Repeat)
                    _buildPlaybackControls(),
                    SizedBox(height: 16.h),
                    // Spotify Bottom Controls (Lyrics, -10s, +10s, Queue)
                    _buildBottomIcons(),
                    SizedBox(height: 14.h),
                    // Scroll up hint
                    _buildScrollHint(),
                    SizedBox(height: 20.h),
                    // Spotify-Style Lyrics Section
                    _buildLyricsSection(track),
                    SizedBox(height: 28.h),
                    // Similar Songs in Category Section
                    _buildSimilarSongsSection(track),
                    SizedBox(height: 48.h),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildArtworkCarousel(PlayerController controller) {
    return Obx(() {
      final playlist = controller.playlist;
      final int count = playlist.length > 1 ? playlist.length * 2000 : 1;

      return SizedBox(
        height: 310.w,
        child: PageView.builder(
          controller: _artworkPageController,
          itemCount: count,
          physics: const BouncingScrollPhysics(),
          clipBehavior: Clip.none,
          onPageChanged: _onArtworkPageChanged,
          itemBuilder: (context, index) {
            final track = playlist.isNotEmpty
                ? playlist[index % playlist.length]
                : controller.currentTrack.value;
            if (track == null) return const SizedBox.shrink();
            return Center(
              child: _buildArtwork(track),
            );
          },
        ),
      );
    });
  }

  Widget _buildArtwork(TrackModel track) {
    final cachedColor = ArtworkColorExtractor.getCachedColor(track.artworkUrl);
    final glowColor = cachedColor ?? _artworkColor;

    return Container(
      width: 290.w,
      height: 290.w,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8.r),
        boxShadow: [
          // Soft ambient color glow matching the song artwork
          BoxShadow(
            color: glowColor.withValues(alpha: 0.38),
            blurRadius: 36.r,
            offset: Offset(0, 14.h),
            spreadRadius: 2.r,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.65),
            blurRadius: 24.r,
            offset: Offset(0, 10.h),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8.r),
        child: track.artworkUrl != null && track.artworkUrl!.isNotEmpty
            ? Image.network(
                track.artworkUrl!,
                key: ValueKey(track.artworkUrl ?? track.trackId),
                fit: BoxFit.cover,
                errorBuilder: (context, error, _) => _buildArtworkFallback(),
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return Container(
                    color: const Color(0xFF1E1E1E),
                    child: const Center(
                      child: CircularProgressIndicator(
                        valueColor:
                            AlwaysStoppedAnimation<Color>(AppColors.primary),
                      ),
                    ),
                  );
                },
              )
            : _buildArtworkFallback(),
      ),
    );
  }

  Widget _buildArtworkFallback() {
    return Container(
      color: const Color(0xFF1E1E1E),
      child: Icon(
        Icons.music_note_rounded,
        size: 80.sp,
        color: AppColors.primary,
      ),
    );
  }

  Widget _buildTrackInfo(BuildContext context, TrackModel track) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                track.title,
                key: const Key('player_current_title'),
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20.sp,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              SizedBox(height: 4.h),
              Text(
                track.artistName,
                key: const Key('player_current_artist'),
                style: TextStyle(
                  color: const Color(0xFFB3B3B3),
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        Obx(() {
          final isLiked = controller.isTrackLiked(track.trackId);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              controller.toggleLike(track);
              // Open the collection/wishlist transfer sheet when clicking like
              AddToCollectionSheet.show(context, track);
            },
            onLongPress: () {
              HapticFeedback.mediumImpact();
              AddToCollectionSheet.show(context, track);
            },
            child: Padding(
              padding: EdgeInsets.all(8.w),
              child: Icon(
                isLiked ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
                size: 26.sp,
                color: isLiked ? AppColors.primary : const Color(0xFFB3B3B3),
              ),
            ),
          );
        }),
        SizedBox(width: 4.w),
        // Download option
        Obx(() {
          final isDownloaded = controller.isTrackDownloaded(track.trackId);
          final isDownloading = controller.isDownloading(track.trackId);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.lightImpact();
              controller.toggleDownload(track);
            },
            child: Padding(
              padding: EdgeInsets.all(8.w),
              child: isDownloading
                  ? SizedBox(
                      width: 24.w,
                      height: 24.w,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2.w,
                        valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
                      ),
                    )
                  : Icon(
                      isDownloaded
                          ? CupertinoIcons.arrow_down_circle_fill
                          : CupertinoIcons.arrow_down_circle,
                      size: 26.sp,
                      color: isDownloaded
                          ? AppColors.primary
                          : const Color(0xFFB3B3B3),
                    ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildMediaNotificationBadge() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
        decoration: BoxDecoration(
          color: const Color(0xFF1E1E1E),
          borderRadius: BorderRadius.circular(16.r),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.graphic_eq_rounded,
              size: 13.sp,
              color: AppColors.primary,
            ),
            SizedBox(width: 6.w),
            Text(
              'Media Notification Active',
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 10.5.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressSlider(BuildContext context) {
    return Obx(() {
      final pos = controller.position.value;
      final dur = controller.duration.value;
      final maxSec = dur.inMilliseconds.toDouble();
      final currentSec =
          pos.inMilliseconds.toDouble().clamp(0.0, maxSec > 0 ? maxSec : 1.0);

      return Column(
        children: [
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3.h,
              thumbShape: RoundSliderThumbShape(enabledThumbRadius: 5.r),
              overlayShape: RoundSliderOverlayShape(overlayRadius: 12.r),
              activeTrackColor: AppColors.primary,
              inactiveTrackColor: const Color(0xFF383838),
              thumbColor: Colors.white,
              overlayColor: AppColors.primary.withValues(alpha: 0.2),
            ),
            child: Slider(
              value: currentSec,
              min: 0.0,
              max: maxSec > 0 ? maxSec : 1.0,
              onChanged: (val) {
                controller.seek(Duration(milliseconds: val.toInt()));
              },
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 6.w),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  controller.formatDuration(pos),
                  style: TextStyle(
                    color: const Color(0xFFB3B3B3),
                    fontSize: 11.5.sp,
                    fontFamily: 'monospace',
                  ),
                ),
                Text(
                  controller.formatDuration(dur),
                  style: TextStyle(
                    color: const Color(0xFFB3B3B3),
                    fontSize: 11.5.sp,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    });
  }

  Widget _buildPlaybackControls() {
    return Obx(() => Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Shuffle
        IconButton(
          icon: Icon(
            Icons.shuffle_rounded,
            size: 22.sp,
            color: controller.isShuffle.value
                ? AppColors.primary
                : const Color(0xFF8E8E8E),
          ),
          onPressed: () => controller.toggleShuffle(),
        ),
        // Previous
        IconButton(
          icon: Icon(
            Icons.skip_previous_rounded,
            size: 38.sp,
            color: Colors.white,
          ),
          onPressed: _handlePrevious,
        ),
        // Big White Play/Pause Button (Spotify Signature High Contrast)
        GestureDetector(
          onTap: () => controller.togglePlayPause(),
          child: Container(
            width: 64.w,
            height: 64.w,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
            ),
            child: Center(
              child: controller.isBuffering.value
                  ? SizedBox(
                      width: 26.w,
                      height: 26.w,
                      child: const CircularProgressIndicator(
                        strokeWidth: 2.5,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(Colors.black),
                      ),
                    )
                  : Icon(
                      controller.isPlaying.value
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      size: 36.sp,
                      color: Colors.black,
                    ),
            ),
          ),
        ),
        // Next
        IconButton(
          icon: Icon(
            Icons.skip_next_rounded,
            size: 38.sp,
            color: Colors.white,
          ),
          onPressed: _handleNext,
        ),
        // Repeat
        IconButton(
          tooltip: controller.isRepeat.value ? 'Repeat: On' : 'Repeat: Off',
          icon: Icon(
            controller.isRepeat.value
                ? Icons.repeat_one_rounded
                : Icons.repeat_rounded,
            size: 22.sp,
            color: controller.isRepeat.value
                ? AppColors.primary
                : const Color(0xFF8E8E8E),
          ),
          onPressed: () => controller.toggleRepeat(),
        ),
      ],
    ));
  }

  Widget _buildBottomIcons() {
    final hasEq = Get.isRegistered<EqualizerService>();
    final eqBtn = hasEq
        ? Obx(() {
            final eqActive = Get.find<EqualizerService>().isModified;
            return IconButton(
              padding: EdgeInsets.zero,
              constraints: BoxConstraints(minWidth: 34.w, minHeight: 34.w),
              icon: Icon(
                Icons.graphic_eq_rounded,
                size: 21.sp,
                color: eqActive ? AppColors.primary : const Color(0xFFB3B3B3),
              ),
              tooltip: 'Equalizer & Lo-Fi FX',
              onPressed: () => EqualizerSheet.show(context),
            );
          })
        : IconButton(
            padding: EdgeInsets.zero,
            constraints: BoxConstraints(minWidth: 34.w, minHeight: 34.w),
            icon: Icon(
              Icons.graphic_eq_rounded,
              size: 21.sp,
              color: const Color(0xFFB3B3B3),
            ),
            tooltip: 'Equalizer & Lo-Fi FX',
            onPressed: null,
          );

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          padding: EdgeInsets.zero,
          constraints: BoxConstraints(minWidth: 34.w, minHeight: 34.w),
          icon: Icon(
            Icons.lyrics_rounded,
            size: 21.sp,
            color: _currentLyrics != null ? AppColors.primary : const Color(0xFFB3B3B3),
          ),
          tooltip: 'Lyrics',
          onPressed: _scrollToLyrics,
        ),
        eqBtn,
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.symmetric(horizontal: 6.w),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => controller.seekBackward10(),
                  icon: Icon(
                    Icons.replay_10_rounded,
                    size: 16.sp,
                    color: const Color(0xFFB3B3B3),
                  ),
                  label: Text(
                    '-10s',
                    style: TextStyle(
                      color: const Color(0xFFB3B3B3),
                      fontSize: 11.sp,
                    ),
                  ),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.symmetric(horizontal: 6.w),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => controller.seekForward10(),
                  icon: Icon(
                    Icons.forward_10_rounded,
                    size: 16.sp,
                    color: const Color(0xFFB3B3B3),
                  ),
                  label: Text(
                    '+10s',
                    style: TextStyle(
                      color: const Color(0xFFB3B3B3),
                      fontSize: 11.sp,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        IconButton(
          padding: EdgeInsets.zero,
          constraints: BoxConstraints(minWidth: 34.w, minHeight: 34.w),
          icon: Icon(
            CupertinoIcons.car_detailed,
            size: 20.sp,
            color: const Color(0xFFB3B3B3),
          ),
          tooltip: 'Car / Driving Mode',
          onPressed: () {
            if (Get.isRegistered<DrivingModeService>()) {
              Get.find<DrivingModeService>().openDrivingMode();
            }
          },
        ),
        IconButton(
          padding: EdgeInsets.zero,
          constraints: BoxConstraints(minWidth: 34.w, minHeight: 34.w),
          icon: Icon(
            Icons.queue_music_rounded,
            size: 21.sp,
            color: const Color(0xFFB3B3B3),
          ),
          tooltip: 'Similar songs in category',
          onPressed: _scrollToSimilarSongs,
        ),
      ],
    );
  }

  Widget _buildScrollHint() {
    Widget pillIcon({
      required IconData icon,
      required String tooltip,
      required VoidCallback onTap,
    }) {
      return Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20.r),
          child: Container(
            padding: EdgeInsets.all(8.w),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.12),
                width: 1,
              ),
            ),
            child: Icon(icon, size: 17.sp, color: const Color(0xFFE0E0E0)),
          ),
        ),
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        pillIcon(
          icon: CupertinoIcons.bell,
          tooltip: 'Set as Ringtone',
          onTap: () {
            final track = controller.currentTrack.value;
            if (track != null) {
              RingtoneCutterSheet.show(context, track);
            }
          },
        ),
        SizedBox(width: 8.w),
        Flexible(
          child: GestureDetector(
            onTap: _scrollToLyrics,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(20.r),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.12),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.keyboard_arrow_up_rounded,
                    size: 16.sp,
                    color: const Color(0xFFB3B3B3),
                  ),
                  SizedBox(width: 4.w),
                  Flexible(
                    child: Text(
                      'Swipe up for lyrics',
                      style: TextStyle(
                        color: const Color(0xFFB3B3B3),
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        SizedBox(width: 8.w),
        pillIcon(
          icon: CupertinoIcons.share,
          tooltip: 'Share Story Card',
          onTap: () {
            final track = controller.currentTrack.value;
            if (track != null) {
              ShareStoryCardSheet.show(context, track);
            }
          },
        ),
      ],
    );
  }

  Widget _buildLyricsSection(TrackModel track) {
    final cardBg = Color.lerp(const Color(0xFF1E1E1E), _artworkColor, 0.32)!;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 16.r,
            offset: Offset(0, 6.h),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.lyrics_rounded,
                    size: 20.sp,
                    color: Colors.white,
                  ),
                  SizedBox(width: 8.w),
                  Text(
                    'Lyrics',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18.sp,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.3,
                    ),
                  ),
                ],
              ),
              if (_currentLyrics != null && _currentLyrics!.isNotEmpty)
                GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    setState(() => _isLyricsExpanded = !_isLyricsExpanded);
                  },
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(14.r),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _isLyricsExpanded ? 'COLLAPSE' : 'EXPAND',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10.sp,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                          ),
                        ),
                        SizedBox(width: 4.w),
                        Icon(
                          _isLyricsExpanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          size: 16.sp,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: 16.h),
          if (_isLoadingLyrics)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 24.h),
              child: const Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white70),
                  ),
                ),
              ),
            )
          else if (_currentLyrics != null && _currentLyrics!.isNotEmpty)
            GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                setState(() => _isLyricsExpanded = !_isLyricsExpanded);
              },
              child: Text(
                _currentLyrics!,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.95),
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w600,
                  height: 1.85,
                  letterSpacing: 0.2,
                ),
                maxLines: _isLyricsExpanded ? null : 8,
                overflow: _isLyricsExpanded ? TextOverflow.visible : TextOverflow.fade,
              ),
            )
          else
            Padding(
              padding: EdgeInsets.symmetric(vertical: 20.h),
              child: Row(
                children: [
                  Icon(
                    Icons.music_off_rounded,
                    size: 20.sp,
                    color: Colors.white54,
                  ),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: Text(
                      'Lyrics not available for this song',
                      style: TextStyle(
                        color: Colors.white60,
                        fontSize: 13.5.sp,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSimilarSongsSection(TrackModel currentTrack) {
    return Obx(() {
      final currentTrackId = controller.currentTrack.value?.trackId ?? currentTrack.trackId;

      // Collect similar songs:
      // 1. Others in current playlist
      final otherPlaylistTracks = controller.playlist
          .where((t) => t.trackId != currentTrackId)
          .toList();

      final List<TrackModel> candidates = List.from(otherPlaylistTracks);

      // 2. If fewer than 8, supplement from MusicController
      if (candidates.length < 8 && Get.isRegistered<MusicController>()) {
        final musicCtrl = Get.find<MusicController>();
        for (final t in [
          ...musicCtrl.suggestedTracks,
          ...musicCtrl.trendingTracks,
          ...musicCtrl.topCharts,
        ]) {
          if (t.trackId != currentTrackId && !candidates.any((c) => c.trackId == t.trackId)) {
            candidates.add(t);
          }
        }
      }

      if (candidates.isEmpty) {
        return const SizedBox.shrink();
      }

      final displayList = candidates.take(10).toList();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(6.w),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.auto_awesome_rounded,
                        size: 16.sp,
                        color: AppColors.primary,
                      ),
                    ),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: Text(
                        'More in this Category',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17.sp,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8.w),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.1),
                    width: 1,
                  ),
                ),
                child: Text(
                  '${displayList.length} Tracks',
                  style: TextStyle(
                    color: const Color(0xFFB3B3B3),
                    fontSize: 11.5.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 14.h),
          Column(
            children: [
              for (int i = 0; i < displayList.length; i++) ...[
                if (i > 0) SizedBox(height: 8.h),
                _buildSimilarSongRow(
                  displayList[i],
                  currentTrack,
                  candidates,
                  displayList[i].trackId == currentTrackId,
                ),
              ],
            ],
          ),
        ],
      );
    });
  }

  Widget _buildSimilarSongRow(
    TrackModel item,
    TrackModel currentTrack,
    List<TrackModel> candidates,
    bool isCurrentlyPlaying,
  ) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12.r),
        onTap: () => _onSimilarSongTapped(item, currentTrack, candidates),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
          decoration: BoxDecoration(
            color: isCurrentlyPlaying
                ? AppColors.primary.withValues(alpha: 0.15)
                : const Color(0xFF1E1E1E).withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(
              color: isCurrentlyPlaying
                  ? AppColors.primary.withValues(alpha: 0.5)
                  : Colors.white.withValues(alpha: 0.08),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8.r),
                child: item.artworkUrl != null && item.artworkUrl!.isNotEmpty
                    ? Image.network(
                        item.artworkUrl!,
                        key: ValueKey('similar_art_${item.trackId}'),
                        width: 48.w,
                        height: 48.w,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Container(
                          width: 48.w,
                          height: 48.w,
                          color: const Color(0xFF282828),
                          child: const Icon(Icons.music_note_rounded, color: AppColors.primary),
                        ),
                      )
                    : Container(
                        width: 48.w,
                        height: 48.w,
                        color: const Color(0xFF282828),
                        child: const Icon(Icons.music_note_rounded, color: AppColors.primary),
                      ),
              ),
              SizedBox(width: 14.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: TextStyle(
                        color: isCurrentlyPlaying
                            ? AppColors.primary
                            : Colors.white,
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: 3.h),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            item.artistName,
                            style: TextStyle(
                              color: const Color(0xFFB3B3B3),
                              fontSize: 12.sp,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (item.albumName.isNotEmpty) ...[
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 4.w),
                            child: Text(
                              '•',
                              style: TextStyle(
                                color: const Color(0xFF8E8E8E),
                                fontSize: 10.sp,
                              ),
                            ),
                          ),
                          Flexible(
                            child: Text(
                              item.albumName,
                              style: TextStyle(
                                color: const Color(0xFF8E8E8E),
                                fontSize: 11.sp,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(
                  isCurrentlyPlaying && controller.isPlaying.value
                      ? Icons.pause_circle_filled_rounded
                      : Icons.play_circle_fill_rounded,
                  size: 32.sp,
                  color: isCurrentlyPlaying
                      ? AppColors.primary
                      : Colors.white70,
                ),
                onPressed: () => _onSimilarSongTapped(item, currentTrack, candidates),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _onSimilarSongTapped(
    TrackModel item,
    TrackModel currentTrack,
    List<TrackModel> candidates,
  ) {
    HapticFeedback.lightImpact();

    // Construct full queue with currentTrack and all candidates
    final fullQueue = <TrackModel>[];
    if (!candidates.any((c) => c.trackId == currentTrack.trackId)) {
      fullQueue.add(currentTrack);
    }
    for (final c in candidates) {
      if (!fullQueue.any((t) => t.trackId == c.trackId)) {
        fullQueue.add(c);
      }
    }

    _isProgrammaticChange = true;
    _isSwipingFromPage = false;

    // Immediately play the selected track
    controller.playTrack(item, queue: fullQueue);
    _updateColor(item.artworkUrl);
    _loadLyrics(item);

    // Sync artwork PageView carousel to the newly selected track
    _syncPageToCurrentTrack(animate: true);

    // Smoothly scroll back to top of player so user sees new track & artwork
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    }
  }
}
