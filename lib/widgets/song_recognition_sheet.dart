import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../constants/app_colors.dart';
import '../controllers/music_controller.dart';
import '../services/song_recognition_service.dart';
import 'glass_surface.dart';

enum _RecognitionStage {
  permissionRequired,
  listening,
  identifying,
  matched,
  failed,
}

class SongRecognitionSheet extends StatefulWidget {
  final MicPermissionStatus initialPermission;

  const SongRecognitionSheet({
    super.key,
    required this.initialPermission,
  });

  static Future<void> show(BuildContext context) async {
    final perm = await SongRecognitionService.checkMicPermission();
    if (!context.mounted) return;

    await Get.bottomSheet<void>(
      SongRecognitionSheet(initialPermission: perm),
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      isScrollControlled: true,
    );
  }

  @override
  State<SongRecognitionSheet> createState() => _SongRecognitionSheetState();
}

class _SongRecognitionSheetState extends State<SongRecognitionSheet>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _pulseCtrl;
  late MicPermissionStatus _micStatus;
  _RecognitionStage _stage = _RecognitionStage.permissionRequired;
  RecognizedSong? _matchedSong;
  String? _errorMessage;
  bool _openedSettings = false;
  bool _isDisposed = false;
  int _countdownSeconds = 6;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _micStatus = widget.initialPermission;
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    if (_micStatus == MicPermissionStatus.granted) {
      _startListening();
    } else {
      _stage = _RecognitionStage.permissionRequired;
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _countdownTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _pulseCtrl.dispose();
    SongRecognitionService.cancelRecording();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _openedSettings) {
      _openedSettings = false;
      _recheckAfterSettings();
    }
  }

  Future<void> _recheckAfterSettings() async {
    final status = await SongRecognitionService.checkMicPermission();
    if (_isDisposed || !mounted) return;
    setState(() => _micStatus = status);
    if (status == MicPermissionStatus.granted) {
      _startListening();
    }
  }

  Future<void> _handlePermissionButton() async {
    HapticFeedback.mediumImpact();
    if (_micStatus == MicPermissionStatus.permanentlyDenied) {
      _openedSettings = true;
      await SongRecognitionService.openAppSettings();
      return;
    }

    final result = await SongRecognitionService.requestMicPermission();
    if (_isDisposed || !mounted) return;
    setState(() => _micStatus = result);

    if (result == MicPermissionStatus.granted) {
      _startListening();
    }
  }

  Future<void> _startListening() async {
    if (_isDisposed || !mounted) return;
    _countdownTimer?.cancel();
    setState(() {
      _stage = _RecognitionStage.listening;
      _matchedSong = null;
      _errorMessage = null;
      _countdownSeconds = 6;
    });

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_isDisposed || !mounted) {
        t.cancel();
        return;
      }
      if (_countdownSeconds > 1) {
        setState(() => _countdownSeconds--);
      } else {
        t.cancel();
      }
    });

    try {
      final path = await SongRecognitionService.recordSnippet(durationMs: 6000);
      _countdownTimer?.cancel();
      if (_isDisposed || !mounted) return;
      if (path == null || path.isEmpty) {
        setState(() {
          _stage = _RecognitionStage.failed;
          _errorMessage =
              'Microphone recording is not available on this device.';
        });
        return;
      }

      setState(() => _stage = _RecognitionStage.identifying);
      final result = await SongRecognitionService.identifyAudioFile(path);
      if (_isDisposed || !mounted) return;

      if (result.hasMatch) {
        HapticFeedback.heavyImpact();
        setState(() {
          _matchedSong = result.song;
          _stage = _RecognitionStage.matched;
        });
      } else {
        setState(() {
          _errorMessage = result.errorMessage;
          _stage = _RecognitionStage.failed;
        });
      }
    } catch (e) {
      _countdownTimer?.cancel();
      if (_isDisposed || !mounted) return;
      setState(() {
        _stage = _RecognitionStage.failed;
        _errorMessage = 'Could not capture audio. Please try again.';
      });
    }
  }

  void _searchInWhatsPlay(RecognizedSong song) {
    Get.back();
    if (Get.isRegistered<MusicController>()) {
      final musicCtrl = Get.find<MusicController>();
      musicCtrl.changeTab(1);
      final query = '${song.title} ${song.artist}'.trim();
      musicCtrl.searchTextController.text = query;
      musicCtrl.performSearch(query);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      child: GlassSurface(
        topOpacity: 0.72,
        bottomOpacity: 0.88,
        child: SafeArea(
          top: false,
          child: SizedBox(
            width: double.infinity,
            child: Padding(
              padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 22.h),
              child: Column(
                mainAxisSize: MainAxisSize.min,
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
                          'Identify Playing Song',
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
                  SizedBox(height: 20.h),
                  _buildBody(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    switch (_stage) {
      case _RecognitionStage.permissionRequired:
        return _buildPermissionView();
      case _RecognitionStage.listening:
        return _buildListeningView();
      case _RecognitionStage.identifying:
        return _buildIdentifyingView();
      case _RecognitionStage.matched:
        return _buildMatchedCard(_matchedSong!);
      case _RecognitionStage.failed:
        return _buildErrorView();
    }
  }

  Widget _buildPermissionView() {
    final isPermDenied = _micStatus == MicPermissionStatus.permanentlyDenied;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 72.w,
          height: 72.w,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.primary.withValues(alpha: 0.16),
            border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.5),
              width: 1.5,
            ),
          ),
          child: Icon(
            isPermDenied ? Icons.mic_off_rounded : Icons.mic_rounded,
            color: AppColors.primary,
            size: 34.sp,
          ),
        ),
        SizedBox(height: 16.h),
        Text(
          isPermDenied
              ? 'Microphone Permission Required'
              : 'Allow Microphone Access',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 17.sp,
            fontWeight: FontWeight.w800,
          ),
        ),
        SizedBox(height: 8.h),
        Text(
          isPermDenied
              ? 'Microphone access was permanently denied. Open Android Settings to allow WhatsPlay to listen and identify playing songs.'
              : 'WhatsPlay listens briefly through your microphone to recognize songs playing around you and show the track details.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13.sp,
            height: 1.45,
          ),
        ),
        SizedBox(height: 22.h),
        SizedBox(
          width: double.infinity,
          height: 48.h,
          child: ElevatedButton(
            onPressed: _handlePermissionButton,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24.r),
              ),
            ),
            child: Text(
              isPermDenied ? 'Open Settings' : 'Allow Microphone',
              style: TextStyle(fontSize: 14.5.sp, fontWeight: FontWeight.w800),
            ),
          ),
        ),
        SizedBox(height: 6.h),
        TextButton(
          onPressed: () => Get.back(),
          child: Text(
            'Not Now',
            style: TextStyle(color: AppColors.textMuted, fontSize: 13.sp),
          ),
        ),
      ],
    );
  }

  Widget _buildListeningView() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(height: 8.h),
        AnimatedBuilder(
          animation: _pulseCtrl,
          builder: (_, child) {
            final scale = 1.0 + (_pulseCtrl.value * 0.22);
            return Stack(
              alignment: Alignment.center,
              children: [
                Transform.scale(
                  scale: scale,
                  child: Container(
                    width: 108.w,
                    height: 108.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.primary.withValues(
                        alpha: 0.22 * (1 - _pulseCtrl.value * 0.5),
                      ),
                    ),
                  ),
                ),
                child!,
              ],
            );
          },
          child: Container(
            width: 82.w,
            height: 82.w,
            padding: EdgeInsets.all(4.w),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.primary, width: 2.5),
              color: const Color(0xFF141414),
            ),
            child: ClipOval(
              child: Image.asset(
                'assets/icons/app_logo.png',
                fit: BoxFit.cover,
              ),
            ),
          ),
        ),
        SizedBox(height: 22.h),
        Text(
          'Listening for music...',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 17.sp,
            fontWeight: FontWeight.w800,
          ),
        ),
        SizedBox(height: 6.h),
        Text(
          'Hold close to the audio source ($_countdownSeconds s)',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13.sp),
        ),
        SizedBox(height: 16.h),
      ],
    );
  }

  Widget _buildIdentifyingView() {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 28.h),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 44.w,
            height: 44.w,
            child: const CircularProgressIndicator(
              strokeWidth: 3,
              valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
            ),
          ),
          SizedBox(height: 18.h),
          Text(
            'Matching song details...',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 16.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMatchedCard(RecognizedSong song) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GlassSurface(
          topOpacity: 0.35,
          bottomOpacity: 0.55,
          borderRadius: BorderRadius.circular(18.r),
          borderColor: AppColors.primary.withValues(alpha: 0.45),
          child: Padding(
            padding: EdgeInsets.all(14.w),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12.r),
                  child: song.artworkUrl != null && song.artworkUrl!.isNotEmpty
                      ? Image.network(
                          song.artworkUrl!,
                          width: 78.w,
                          height: 78.w,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => _artworkFallback(),
                        )
                      : _artworkFallback(),
                ),
                SizedBox(width: 14.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 8.w,
                          vertical: 2.h,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(100.r),
                        ),
                        child: Text(
                          'MATCH FOUND',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontSize: 10.sp,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                      SizedBox(height: 6.h),
                      Text(
                        song.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        song.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (song.album.isNotEmpty) ...[
                        SizedBox(height: 2.h),
                        Text(
                          song.album,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 11.5.sp,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: 18.h),
        SizedBox(
          width: double.infinity,
          height: 48.h,
          child: ElevatedButton.icon(
            onPressed: () => _searchInWhatsPlay(song),
            icon: const Icon(CupertinoIcons.play_fill, size: 18),
            label: Text(
              'Search & Play in WhatsPlay',
              style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24.r),
              ),
            ),
          ),
        ),
        SizedBox(height: 8.h),
        TextButton(
          onPressed: _startListening,
          child: Text(
            'Listen Again',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _artworkFallback() {
    return Container(
      width: 78.w,
      height: 78.w,
      color: AppColors.surfaceLight,
      child: Icon(
        CupertinoIcons.music_note_2,
        color: AppColors.primary,
        size: 30.sp,
      ),
    );
  }

  Widget _buildErrorView() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 66.w,
          height: 66.w,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.08),
          ),
          child: Icon(
            CupertinoIcons.waveform_path,
            color: AppColors.textSecondary,
            size: 30.sp,
          ),
        ),
        SizedBox(height: 14.h),
        Text(
          'Couldn’t Identify Song',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 16.5.sp,
            fontWeight: FontWeight.w800,
          ),
        ),
        SizedBox(height: 6.h),
        Text(
          _errorMessage ?? 'Please try again closer to the music.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13.sp,
            height: 1.4,
          ),
        ),
        SizedBox(height: 20.h),
        SizedBox(
          width: double.infinity,
          height: 46.h,
          child: ElevatedButton(
            onPressed: _startListening,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(23.r),
              ),
            ),
            child: Text(
              'Try Again',
              style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }
}
