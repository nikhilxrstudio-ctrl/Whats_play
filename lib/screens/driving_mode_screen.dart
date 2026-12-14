import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../constants/app_colors.dart';
import '../controllers/player_controller.dart';
import '../models/track_model.dart';
import '../services/driving_mode_service.dart';

class DrivingModeScreen extends StatefulWidget {
  const DrivingModeScreen({super.key});

  @override
  State<DrivingModeScreen> createState() => _DrivingModeScreenState();
}

class _DrivingModeScreenState extends State<DrivingModeScreen>
    with SingleTickerProviderStateMixin {
  final PlayerController _player = Get.find<PlayerController>();
  AnimationController? _snapController;
  Animation<double>? _snapAnim;
  double _dragOffset = 0.0;
  bool _isAnimatingSwipe = false;

  AnimationController _ensureSnapController() {
    return _snapController ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    )..addListener(() {
        if (_snapAnim != null && mounted) {
          setState(() => _dragOffset = _snapAnim!.value);
        }
      });
  }

  @override
  void initState() {
    super.initState();
    _ensureSnapController();
    if (Get.isRegistered<DrivingModeService>()) {
      Get.find<DrivingModeService>().setKeepScreenOn(true);
    }
  }

  @override
  void dispose() {
    _snapController?.dispose();
    _snapController = null;
    if (Get.isRegistered<DrivingModeService>()) {
      Get.find<DrivingModeService>().markClosed();
    }
    super.dispose();
  }

  TrackModel? _peekTrack(int offset) {
    final list = _player.playlist;
    if (list.isEmpty) return null;
    final current = _player.currentTrack.value;
    int idx = current == null
        ? 0
        : list.indexWhere((t) => t.trackId == current.trackId);
    if (idx < 0) idx = 0;
    final target = (idx + offset) % list.length;
    return list[target < 0 ? target + list.length : target];
  }

  void _animateSwipe(double targetOffset, {VoidCallback? onComplete}) {
    final ctrl = _ensureSnapController();
    _isAnimatingSwipe = true;
    _snapAnim = Tween<double>(begin: _dragOffset, end: targetOffset).animate(
      CurvedAnimation(parent: ctrl, curve: Curves.easeOutCubic),
    );
    ctrl.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      onComplete?.call();
      setState(() {
        _dragOffset = 0.0;
        _isAnimatingSwipe = false;
      });
    });
  }

  String _fmt(Duration d) {
    final total = d.inSeconds.clamp(0, 36000);
    final m = total ~/ 60;
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF07080A),
      body: SafeArea(
        child: Obx(() {
          final track = _player.currentTrack.value;
          final prevTrack = _peekTrack(-1);
          final nextTrack = _peekTrack(1);
          final isPlaying = _player.isPlaying.value;
          final isBuffering = _player.isBuffering.value;
          final pos = _player.position.value;
          final dur = _player.duration.value;
          final isLiked =
              track != null && _player.isTrackLiked(track.trackId);

          return Column(
            children: [
              // Top Bar: Compact Centered Driving Mode Badge
              Padding(
                padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 6.h),
                child: Center(
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 10.w,
                      vertical: 5.h,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(20.r),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.14),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          CupertinoIcons.car_detailed,
                          color: AppColors.primary,
                          size: 13.sp,
                        ),
                        SizedBox(width: 5.w),
                        Text(
                          'DRIVING MODE',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10.sp,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Interactive 3-Card Carousel (finger-tracking Stack with half-peek sides)
              Expanded(
                child: track == null
                    ? Center(
                        child: Text(
                          'Play any song to use Driving Mode',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final screenW = constraints.maxWidth;
                          final cardW = (screenW * 0.72).clamp(220.0, 320.0);
                          final sideOffset = screenW * 0.50 + cardW * 0.30;
                          final progress =
                              (_dragOffset / sideOffset).clamp(-1.0, 1.0);
                          final absProg = progress.abs();

                          final hasSides = prevTrack != null &&
                              nextTrack != null &&
                              prevTrack.trackId != track.trackId;

                          return GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onDoubleTap: () {
                              HapticFeedback.mediumImpact();
                              _player.togglePlayPause();
                            },
                            onHorizontalDragUpdate: (details) {
                              if (_isAnimatingSwipe || !hasSides) return;
                              setState(() {
                                _dragOffset = (_dragOffset + details.delta.dx)
                                    .clamp(-sideOffset, sideOffset);
                              });
                            },
                            onHorizontalDragEnd: (details) {
                              if (_isAnimatingSwipe || !hasSides) return;
                              final v = details.primaryVelocity ?? 0;
                              final halfThreshold = sideOffset * 0.35;
                              if (_dragOffset < -halfThreshold || v < -260) {
                                HapticFeedback.lightImpact();
                                _animateSwipe(-sideOffset, onComplete: () {
                                  _player.playNext();
                                });
                              } else if (_dragOffset > halfThreshold ||
                                  v > 260) {
                                HapticFeedback.lightImpact();
                                _animateSwipe(sideOffset, onComplete: () {
                                  _player.playPrevious();
                                });
                              } else {
                                _animateSwipe(0.0);
                              }
                            },
                            child: Stack(
                              alignment: Alignment.center,
                              clipBehavior: Clip.none,
                              children: [
                                // Left Peek Card (Previous Song)
                                if (hasSides)
                                  Transform.translate(
                                    offset: Offset(
                                      -sideOffset + _dragOffset,
                                      0,
                                    ),
                                    child: Transform.scale(
                                      scale: 0.84 +
                                          (progress > 0 ? progress * 0.16 : 0),
                                      child: Opacity(
                                        opacity: (0.48 +
                                                (progress > 0
                                                    ? progress * 0.52
                                                    : 0))
                                            .clamp(0.0, 1.0),
                                        child: GestureDetector(
                                          onTap: () {
                                            HapticFeedback.lightImpact();
                                            _animateSwipe(sideOffset,
                                                onComplete: () {
                                              _player.playPrevious();
                                            });
                                          },
                                          child: _buildSongCard(
                                            track: prevTrack,
                                            width: cardW,
                                            badge: 'PREVIOUS',
                                            isCenter: false,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),

                                // Right Peek Card (Next Song)
                                if (hasSides)
                                  Transform.translate(
                                    offset: Offset(
                                      sideOffset + _dragOffset,
                                      0,
                                    ),
                                    child: Transform.scale(
                                      scale: 0.84 +
                                          (progress < 0
                                              ? (-progress) * 0.16
                                              : 0),
                                      child: Opacity(
                                        opacity: (0.48 +
                                                (progress < 0
                                                    ? (-progress) * 0.52
                                                    : 0))
                                            .clamp(0.0, 1.0),
                                        child: GestureDetector(
                                          onTap: () {
                                            HapticFeedback.lightImpact();
                                            _animateSwipe(-sideOffset,
                                                onComplete: () {
                                              _player.playNext();
                                            });
                                          },
                                          child: _buildSongCard(
                                            track: nextTrack,
                                            width: cardW,
                                            badge: 'UP NEXT',
                                            isCenter: false,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),

                                // Center Active Card (follows finger 1:1)
                                Transform.translate(
                                  offset: Offset(_dragOffset, 0),
                                  child: Transform.scale(
                                    scale: 1.0 - (absProg * 0.14),
                                    child: Opacity(
                                      opacity: (1.0 - (absProg * 0.28))
                                          .clamp(0.0, 1.0),
                                      child: _buildSongCard(
                                        track: track,
                                        width: cardW,
                                        badge: isBuffering
                                            ? 'LOADING...'
                                            : (isPlaying
                                                ? 'NOW PLAYING'
                                                : 'PAUSED'),
                                        isCenter: true,
                                        pos: pos,
                                        dur: dur,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),

              // Swipe hint
              Text(
                'Swipe left / right to change song • Double-tap to play/pause',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 11.sp,
                ),
              ),
              SizedBox(height: 14.h),

              // Centered Main Playback Controls (Prev • Play/Pause • Next)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20.w),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _bigControlBtn(
                      icon: CupertinoIcons.backward_fill,
                      size: 32.sp,
                      bg: Colors.white.withValues(alpha: 0.10),
                      fg: Colors.white,
                      diameter: 68.w,
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        _player.playPrevious();
                      },
                    ),
                    SizedBox(width: 22.w),
                    _bigControlBtn(
                      icon: isPlaying
                          ? CupertinoIcons.pause_fill
                          : CupertinoIcons.play_fill,
                      size: 42.sp,
                      bg: Colors.white,
                      fg: Colors.black,
                      diameter: 88.w,
                      isLoading: isBuffering,
                      onTap: () {
                        HapticFeedback.heavyImpact();
                        _player.togglePlayPause();
                      },
                    ),
                    SizedBox(width: 22.w),
                    _bigControlBtn(
                      icon: CupertinoIcons.forward_fill,
                      size: 32.sp,
                      bg: Colors.white.withValues(alpha: 0.10),
                      fg: Colors.white,
                      diameter: 68.w,
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        _player.playNext();
                      },
                    ),
                  ],
                ),
              ),
              SizedBox(height: 16.h),

              // Bottom Row: Exit & Like
              Padding(
                padding: EdgeInsets.fromLTRB(24.w, 0, 24.w, 20.h),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    InkWell(
                      onTap: () => Get.back<void>(),
                      borderRadius: BorderRadius.circular(22.r),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 18.w,
                          vertical: 11.h,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(22.r),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.16),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              CupertinoIcons.xmark,
                              color: Colors.white,
                              size: 15.sp,
                            ),
                            SizedBox(width: 6.w),
                            Text(
                              'Exit',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _bigControlBtn(
                      icon: isLiked
                          ? CupertinoIcons.heart_fill
                          : CupertinoIcons.heart,
                      size: 24.sp,
                      bg: isLiked
                          ? AppColors.primary.withValues(alpha: 0.22)
                          : Colors.white.withValues(alpha: 0.10),
                      fg: isLiked ? AppColors.primary : Colors.white,
                      borderColor: isLiked
                          ? AppColors.primary.withValues(alpha: 0.5)
                          : Colors.white.withValues(alpha: 0.16),
                      diameter: 50.w,
                      onTap: () {
                        if (track != null) {
                          HapticFeedback.lightImpact();
                          _player.toggleLike(track);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildSongCard({
    required TrackModel track,
    required double width,
    required String badge,
    required bool isCenter,
    Duration pos = Duration.zero,
    Duration dur = Duration.zero,
  }) {
    final progress = (dur.inMilliseconds > 0)
        ? (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      width: width,
      padding: EdgeInsets.all(18.w),
      decoration: BoxDecoration(
        color: isCenter ? const Color(0xFF16181E) : const Color(0xFF111216),
        borderRadius: BorderRadius.circular(26.r),
        border: Border.all(
          color: isCenter
              ? Colors.white.withValues(alpha: 0.18)
              : Colors.white.withValues(alpha: 0.08),
          width: 1.2,
        ),
        boxShadow: isCenter
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.55),
                  blurRadius: 28,
                  offset: const Offset(0, 14),
                ),
              ]
            : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            badge,
            style: TextStyle(
              color: isCenter ? AppColors.primary : Colors.white54,
              fontSize: 10.5.sp,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.3,
            ),
          ),
          SizedBox(height: 12.h),
          ClipRRect(
            borderRadius: BorderRadius.circular(18.r),
            child: SizedBox(
              width: width * 0.72,
              height: width * 0.72,
              child: (track.artworkUrl != null && track.artworkUrl!.isNotEmpty)
                  ? Image.network(
                      track.artworkUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        color: Colors.white10,
                        child: Icon(
                          CupertinoIcons.music_note,
                          color: Colors.white54,
                          size: 48.sp,
                        ),
                      ),
                    )
                  : Container(
                      color: Colors.white10,
                      child: Icon(
                        CupertinoIcons.music_note,
                        color: Colors.white54,
                        size: 48.sp,
                      ),
                    ),
            ),
          ),
          SizedBox(height: 16.h),
          Text(
            track.title,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white,
              fontSize: 20.sp,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          SizedBox(height: 5.h),
          Text(
            track.artistName,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white70,
              fontSize: 14.sp,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (isCenter) ...[
            SizedBox(height: 14.h),
            ClipRRect(
              borderRadius: BorderRadius.circular(99.r),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 5.h,
                backgroundColor: Colors.white12,
                valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
            SizedBox(height: 6.h),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _fmt(pos),
                  style: TextStyle(color: Colors.white54, fontSize: 11.sp),
                ),
                Text(
                  _fmt(dur),
                  style: TextStyle(color: Colors.white54, fontSize: 11.sp),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _bigControlBtn({
    required IconData icon,
    required double size,
    required Color bg,
    required Color fg,
    required double diameter,
    required VoidCallback onTap,
    Color? borderColor,
    bool isLoading = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99.r),
      child: Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          border: borderColor != null ? Border.all(color: borderColor) : null,
        ),
        child: isLoading
            ? Center(
                child: SizedBox(
                  width: size * 0.78,
                  height: size * 0.78,
                  child: CircularProgressIndicator(
                    strokeWidth: 3.2,
                    valueColor: AlwaysStoppedAnimation<Color>(fg),
                  ),
                ),
              )
            : Icon(icon, color: fg, size: size),
      ),
    );
  }
}
