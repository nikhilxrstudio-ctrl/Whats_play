import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../constants/app_colors.dart';
import '../controllers/music_controller.dart';
import '../controllers/player_controller.dart';
import '../routes/app_routes.dart';
import '../services/song_recognition_service.dart';
import 'glass_surface.dart';

enum _RecognitionStage {
  permissionRequired,
  listening,
  searching,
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
  String? _heardText;
  String? _livePartialText;
  double _liveRmsLevel = 0.0;
  String? _errorMessage;
  String _selectedLang = 'en-IN';
  final TextEditingController _manualQueryCtrl = TextEditingController();
  bool _openedSettings = false;
  bool _isDisposed = false;

  static const List<Map<String, String>> _languages = [
    {'code': 'en-IN', 'label': 'EN'},
    {'code': 'hi-IN', 'label': 'HI'},
    {'code': 'pa-IN', 'label': 'PA'},
    {'code': 'gu-IN', 'label': 'GU'},
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _micStatus = widget.initialPermission;
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    SongRecognitionService.onPartialText = (text) {
      if (!_isDisposed &&
          mounted &&
          text.isNotEmpty &&
          _stage == _RecognitionStage.listening) {
        setState(() => _livePartialText = text);
      }
    };
    SongRecognitionService.onRmsLevel = (level) {
      if (!_isDisposed && mounted && _stage == _RecognitionStage.listening) {
        setState(() => _liveRmsLevel = level.clamp(0.0, 1.0));
      }
    };

    if (_micStatus == MicPermissionStatus.granted) {
      _startListening();
    } else {
      _stage = _RecognitionStage.permissionRequired;
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _manualQueryCtrl.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _pulseCtrl.dispose();
    SongRecognitionService.onPartialText = null;
    SongRecognitionService.onRmsLevel = null;
    SongRecognitionService.cancelListening();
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
    setState(() {
      _stage = _RecognitionStage.listening;
      _matchedSong = null;
      _heardText = null;
      _livePartialText = null;
      _liveRmsLevel = 0.0;
      _errorMessage = null;
    });

    final result = await SongRecognitionService.identifyPlayingMusic(
      durationMs: 8000,
    );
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
  }

  Future<void> _startSystemVoiceDialog() async {
    if (_isDisposed || !mounted) return;
    HapticFeedback.mediumImpact();
    SongRecognitionService.cancelListening();
    if (Get.isRegistered<PlayerController>()) {
      final player = Get.find<PlayerController>();
      if (player.isPlaying.value) {
        await player.pause();
      }
    }
    await Future<void>.delayed(const Duration(milliseconds: 150));
    if (_isDisposed || !mounted) return;
    try {
      final candidates = await SongRecognitionService.listenViaSystemDialog(
        languageCode: _selectedLang,
      );
      if (_isDisposed || !mounted) return;
      setState(() {
        _heardText = candidates.first;
        _stage = _RecognitionStage.searching;
      });
      final result =
          await SongRecognitionService.searchJioSaavnCandidates(candidates);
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
    } on PlatformException catch (e) {
      if (_isDisposed || !mounted) return;
      setState(() {
        _stage = _RecognitionStage.failed;
        _errorMessage = e.message ?? 'Could not hear clearly. Try again.';
      });
    }
  }

  Future<void> _playMatchedSong(RecognizedSong song) async {
    Get.back();
    if (song.track != null && Get.isRegistered<PlayerController>()) {
      final playerCtrl = Get.find<PlayerController>();
      await playerCtrl.playTrack(song.track!);
      Get.toNamed(AppRoutes.player);
      return;
    }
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
    return GlassSurface(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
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
                  SizedBox(height: 12.h),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: _languages.map((lang) {
                      final code = lang['code']!;
                      final selected = _selectedLang == code;
                      return Padding(
                        padding: EdgeInsets.symmetric(horizontal: 4.w),
                        child: GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _selectedLang = code);
                            if (_stage == _RecognitionStage.listening) {
                              _startListening();
                            }
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: EdgeInsets.symmetric(
                              horizontal: 14.w,
                              vertical: 5.h,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? AppColors.primary
                                  : AppColors.surfaceLight,
                              borderRadius: BorderRadius.circular(20.r),
                            ),
                            child: Text(
                              lang['label']!,
                              style: TextStyle(
                                color: selected
                                    ? Colors.black
                                    : AppColors.textPrimary,
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  SizedBox(height: 16.h),
                  _buildBody(),
                ],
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
      case _RecognitionStage.searching:
        return _buildSearchingView();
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
              ? 'Microphone access was permanently denied. Open Android Settings to allow WhatsPlay to listen to lyrics or song names.'
              : 'Sing a line, speak the song name, or hold your phone near playing music — WhatsPlay will find it instantly for free.',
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
            final scale =
                1.0 + (_pulseCtrl.value * 0.14) + (_liveRmsLevel * 0.28);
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
          'Listening to song or lyrics...',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 17.sp,
            fontWeight: FontWeight.w800,
          ),
        ),
        SizedBox(height: 6.h),
        Text(
          _livePartialText != null && _livePartialText!.isNotEmpty
              ? '“$_livePartialText”'
              : 'Say the song name, artist, or play clear vocals',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _livePartialText != null && _livePartialText!.isNotEmpty
                ? AppColors.primary
                : AppColors.textSecondary,
            fontSize: 13.sp,
            fontWeight: _livePartialText != null && _livePartialText!.isNotEmpty
                ? FontWeight.w600
                : FontWeight.w400,
          ),
        ),
        SizedBox(height: 16.h),
      ],
    );
  }

  Widget _buildSearchingView() {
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
            'Finding song...',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 16.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (_heardText != null && _heardText!.isNotEmpty) ...[
            SizedBox(height: 6.h),
            Text(
              '“$_heardText”',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 13.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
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
                          'MATCHED IN WHATSPLAY',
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
        SizedBox(height: 14.h),
        if (song.alternatives.isNotEmpty) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Other Matches',
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 11.5.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          SizedBox(height: 6.h),
          ...song.alternatives.map((alt) => InkWell(
                borderRadius: BorderRadius.circular(12.r),
                onTap: () => _playMatchedSong(
                  RecognizedSong(
                    title: alt.title,
                    artist: alt.artistName,
                    album: alt.albumName,
                    artworkUrl: alt.artworkUrl,
                    track: alt,
                  ),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 6.h, horizontal: 4.w),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8.r),
                        child: alt.artworkUrl != null &&
                                alt.artworkUrl!.isNotEmpty
                            ? Image.network(
                                alt.artworkUrl!,
                                width: 38.w,
                                height: 38.w,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => _artworkFallback(),
                              )
                            : _artworkFallback(),
                      ),
                      SizedBox(width: 10.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              alt.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              alt.artistName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 11.sp,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        CupertinoIcons.play_circle_fill,
                        color: AppColors.primary,
                        size: 22.sp,
                      ),
                    ],
                  ),
                ),
              )),
          SizedBox(height: 12.h),
        ],
        SizedBox(
          width: double.infinity,
          height: 48.h,
          child: ElevatedButton.icon(
            onPressed: () => _playMatchedSong(song),
            icon: const Icon(CupertinoIcons.play_fill, size: 18),
            label: Text(
              'Play Now',
              style: TextStyle(fontSize: 14.5.sp, fontWeight: FontWeight.w800),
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

  Future<void> _searchManualQuery() async {
    final q = _manualQueryCtrl.text.trim();
    if (q.isEmpty || _isDisposed || !mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _heardText = q;
      _errorMessage = null;
      _stage = _RecognitionStage.searching;
    });
    final result = await SongRecognitionService.searchJioSaavn(q);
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
          'Couldn’t Find Song',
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
        SizedBox(height: 14.h),
        TextField(
          controller: _manualQueryCtrl,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _searchManualQuery(),
          style: TextStyle(color: AppColors.textPrimary, fontSize: 13.5.sp),
          decoration: InputDecoration(
            hintText: 'Or type song name / lyrics...',
            hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 13.sp),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.08),
            contentPadding: EdgeInsets.symmetric(
              horizontal: 14.w,
              vertical: 11.h,
            ),
            suffixIcon: IconButton(
              icon: Icon(
                CupertinoIcons.search,
                color: AppColors.primary,
                size: 19.sp,
              ),
              onPressed: _searchManualQuery,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14.r),
              borderSide: BorderSide(
                color: Colors.white.withValues(alpha: 0.14),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14.r),
              borderSide: BorderSide(
                color: Colors.white.withValues(alpha: 0.14),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14.r),
              borderSide: const BorderSide(color: AppColors.primary),
            ),
          ),
        ),
        SizedBox(height: 14.h),
        Row(
          children: [
            Expanded(
              child: SizedBox(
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
                    style:
                        TextStyle(fontSize: 13.5.sp, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: SizedBox(
                height: 46.h,
                child: OutlinedButton.icon(
                  onPressed: _startSystemVoiceDialog,
                  icon: const Icon(Icons.mic_rounded, size: 17),
                  label: Text(
                    'Google Mic',
                    style:
                        TextStyle(fontSize: 13.5.sp, fontWeight: FontWeight.w700),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    side: BorderSide(color: AppColors.primary.withValues(alpha: 0.7)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(23.r),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
