import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../constants/app_colors.dart';
import '../controllers/music_controller.dart';
import '../controllers/player_controller.dart';
import '../models/track_model.dart';
import '../routes/app_routes.dart';
import '../services/auth_service.dart';
import '../services/mood_playlist_service.dart';
import 'glass_surface.dart';

enum _MoodStage {
  prompt,
  loading,
  result,
  error,
}

class MoodPlaylistSheet extends StatefulWidget {
  const MoodPlaylistSheet({super.key});

  static Future<void> show(BuildContext context) async {
    await Get.bottomSheet<void>(
      const MoodPlaylistSheet(),
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      isScrollControlled: true,
    );
  }

  @override
  State<MoodPlaylistSheet> createState() => _MoodPlaylistSheetState();
}

class _MoodPlaylistSheetState extends State<MoodPlaylistSheet> {
  static const List<Map<String, String>> _moodPresets = [
    {'label': 'Happy', 'emoji': '😊'},
    {'label': 'Chill', 'emoji': '😌'},
    {'label': 'Romantic', 'emoji': '❤️'},
    {'label': 'Workout', 'emoji': '💪'},
    {'label': 'Sad', 'emoji': '🌧️'},
    {'label': 'Focus', 'emoji': '🎧'},
    {'label': 'Party', 'emoji': '🎉'},
    {'label': 'Devotional', 'emoji': '🙏'},
  ];

  final TextEditingController _moodTextCtrl = TextEditingController();
  final TextEditingController _playlistNameCtrl = TextEditingController();

  _MoodStage _stage = _MoodStage.prompt;
  String? _selectedMood;
  MoodPlaylistResult? _result;
  String? _errorMessage;
  bool _isSaving = false;
  bool _isSaved = false;
  String? _savedPlaylistName;

  @override
  void dispose() {
    _moodTextCtrl.dispose();
    _playlistNameCtrl.dispose();
    super.dispose();
  }

  String _resolveUserName() {
    if (!Get.isRegistered<AuthService>()) return '';
    final auth = Get.find<AuthService>();
    final user = auth.currentUser.value;
    if (user != null) {
      return AuthService.formatCleanDisplayName(
        displayName: user.displayName,
        email: user.email,
      );
    }
    return auth.guestUserName.value;
  }

  List<String> _resolvePreferredGenres() {
    if (!Get.isRegistered<MusicController>()) return const [];
    return Get.find<MusicController>().userFavoriteCategories.toList();
  }

  String _greetingText() {
    final time = MoodPlaylistService.currentTimeContext();
    final name = _resolveUserName().trim();
    if (name.isNotEmpty && name.toLowerCase() != 'guest') {
      return 'Good $time, $name!';
    }
    return 'Good $time!';
  }

  Future<void> _generatePlaylist() async {
    FocusScope.of(context).unfocus();
    final customText = _moodTextCtrl.text.trim();
    final moodInput = customText.isNotEmpty
        ? customText
        : (_selectedMood ?? '');

    if (moodInput.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Pick a mood or describe how you feel first.'),
          backgroundColor: const Color(0xFF282828),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    HapticFeedback.mediumImpact();
    setState(() {
      _stage = _MoodStage.loading;
      _errorMessage = null;
      _isSaved = false;
      _savedPlaylistName = null;
    });

    final result = await MoodPlaylistService.generateMoodPlaylist(
      moodInput: moodInput,
      preferredGenres: _resolvePreferredGenres(),
      userName: _resolveUserName(),
      trackCount: 6,
    );

    if (!mounted) return;

    if (result.isSuccess) {
      _playlistNameCtrl.text = result.playlistName;
      setState(() {
        _result = result;
        _stage = _MoodStage.result;
      });
    } else {
      setState(() {
        _errorMessage = result.errorMessage ??
            'Could not generate mood songs right now. Please try again.';
        _stage = _MoodStage.error;
      });
    }
  }

  Future<void> _playTrack(TrackModel track, {bool openPlayer = false}) async {
    final tracks = _result?.tracks ?? [track];
    if (!Get.isRegistered<PlayerController>()) return;
    HapticFeedback.selectionClick();
    await Get.find<PlayerController>().playTrack(track, queue: tracks);
    if (openPlayer && mounted) {
      Get.back();
      Get.toNamed(AppRoutes.player);
    }
  }

  Future<void> _savePlaylistToLibrary() async {
    final result = _result;
    if (result == null || _isSaving || _isSaved) return;
    if (!Get.isRegistered<MusicController>()) return;

    final rawName = _playlistNameCtrl.text.trim();
    final playlistName =
        rawName.isNotEmpty ? rawName : result.playlistName.trim();
    final finalName =
        playlistName.isNotEmpty ? playlistName : 'Mood Mix';

    setState(() => _isSaving = true);
    try {
      final musicCtrl = Get.find<MusicController>();
      final playlist = await musicCtrl.createCustomPlaylist(
        finalName,
        'music_note',
      );
      for (final track in result.tracks) {
        await musicCtrl.addTrackToPlaylist(playlist.id, track);
      }
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() {
        _isSaving = false;
        _isSaved = true;
        _savedPlaylistName = finalName;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Saved "$finalName" to Your Library'),
          backgroundColor: const Color(0xFF282828),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save playlist. Please try again.'),
          backgroundColor: Color(0xFF282828),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _openLibrary() {
    if (Get.isRegistered<MusicController>()) {
      final musicCtrl = Get.find<MusicController>();
      musicCtrl.selectLibraryFilter('Playlists');
      musicCtrl.changeTab(2);
    }
    Get.back();
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.85;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: GlassSurface(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
          topOpacity: 0.72,
          bottomOpacity: 0.88,
          child: SafeArea(
              top: false,
              child: SizedBox(
                width: double.infinity,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(18.w, 10.h, 18.w, 16.h),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Drag handle
                      Container(
                        width: 40.w,
                        height: 4.h,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.28),
                          borderRadius: BorderRadius.circular(2.r),
                        ),
                      ),
                      SizedBox(height: 14.h),
                      // Header
                      Row(
                        children: [
                          Container(
                            width: 34.w,
                            height: 34.w,
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.16),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.auto_awesome_rounded,
                              color: AppColors.primary,
                              size: 18.sp,
                            ),
                          ),
                          SizedBox(width: 10.w),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Mood Playlist AI',
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 17.sp,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                Text(
                                  '${MoodPlaylistService.currentTimeContext()} · Powered by Gemini',
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 11.sp,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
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
                      SizedBox(height: 16.h),
                      Flexible(child: _buildBody()),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
    );
  }

  Widget _buildBody() {
    switch (_stage) {
      case _MoodStage.prompt:
        return _buildPromptStage();
      case _MoodStage.loading:
        return _buildLoadingStage();
      case _MoodStage.result:
        return _buildResultStage();
      case _MoodStage.error:
        return _buildErrorStage();
    }
  }

  Widget _buildPromptStage() {
    final genres = _resolvePreferredGenres()
        .where((g) => g.trim().isNotEmpty && g != 'All')
        .toList();

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _greetingText(),
            style: TextStyle(
              color: AppColors.primary,
              fontSize: 13.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            'How are you feeling right now?',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 20.sp,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          if (genres.isNotEmpty) ...[
            SizedBox(height: 6.h),
            Text(
              'Personalized using your preferences: ${genres.take(3).join(', ')}',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12.sp,
              ),
            ),
          ],
          SizedBox(height: 16.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: _moodPresets.map((preset) {
              final label = preset['label']!;
              final emoji = preset['emoji']!;
              final selected = _selectedMood == label;
              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _selectedMood = selected ? null : label;
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: EdgeInsets.symmetric(
                    horizontal: 14.w,
                    vertical: 9.h,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.primary
                        : Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(24.r),
                    border: Border.all(
                      color: selected
                          ? AppColors.primary
                          : Colors.white.withValues(alpha: 0.14),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(emoji, style: TextStyle(fontSize: 14.sp)),
                      SizedBox(width: 6.w),
                      Text(
                        label,
                        style: TextStyle(
                          color:
                              selected ? Colors.black : AppColors.textPrimary,
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          SizedBox(height: 16.h),
          TextField(
            controller: _moodTextCtrl,
            style: TextStyle(color: AppColors.textPrimary, fontSize: 14.sp),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _generatePlaylist(),
            decoration: InputDecoration(
              hintText: 'Or describe your mood (e.g., rainy drive, chai time)...',
              hintStyle: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13.sp,
              ),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.07),
              contentPadding: EdgeInsets.symmetric(
                horizontal: 14.w,
                vertical: 12.h,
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
                borderSide: const BorderSide(
                  color: AppColors.primary,
                  width: 1.5,
                ),
              ),
            ),
          ),
          SizedBox(height: 18.h),
          SizedBox(
            width: double.infinity,
            height: 48.h,
            child: ElevatedButton.icon(
              onPressed: _generatePlaylist,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28.r),
                ),
                elevation: 0,
              ),
              icon: Icon(Icons.auto_awesome_rounded, size: 18.sp),
              label: Text(
                'Generate Mood Playlist',
                style: TextStyle(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingStage() {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 38.h),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 38.w,
            height: 38.w,
            child: const CircularProgressIndicator(
              color: AppColors.primary,
              strokeWidth: 3,
            ),
          ),
          SizedBox(height: 18.h),
          Text(
            'Curating songs for your mood...',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 16.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            'Matching your profile taste & time of day',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12.sp,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultStage() {
    final result = _result!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Editable playlist name
        Text(
          'Playlist Name (editable)',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(height: 6.h),
        TextField(
          controller: _playlistNameCtrl,
          enabled: !_isSaved,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 16.sp,
            fontWeight: FontWeight.w800,
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.08),
            suffixIcon: Icon(
              _isSaved ? Icons.check_circle_rounded : Icons.edit_rounded,
              color: _isSaved ? AppColors.primary : AppColors.textSecondary,
              size: 18.sp,
            ),
            contentPadding: EdgeInsets.symmetric(
              horizontal: 14.w,
              vertical: 11.h,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12.r),
              borderSide: BorderSide(
                color: Colors.white.withValues(alpha: 0.14),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12.r),
              borderSide: BorderSide(
                color: Colors.white.withValues(alpha: 0.14),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12.r),
              borderSide: const BorderSide(
                color: AppColors.primary,
                width: 1.5,
              ),
            ),
          ),
        ),
        SizedBox(height: 8.h),
        Text(
          result.summary,
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12.sp,
          ),
        ),
        SizedBox(height: 12.h),
        Flexible(
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: result.tracks.length,
            separatorBuilder: (_, _) => SizedBox(height: 6.h),
            itemBuilder: (context, index) {
              final track = result.tracks[index];
              return InkWell(
                onTap: () => _playTrack(track, openPlayer: true),
                borderRadius: BorderRadius.circular(12.r),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 8.h),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8.r),
                        child: (track.artworkUrl != null &&
                                track.artworkUrl!.isNotEmpty)
                            ? Image.network(
                                track.artworkUrl!,
                                width: 46.w,
                                height: 46.w,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    _artworkPlaceholder(),
                              )
                            : _artworkPlaceholder(),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: 2.h),
                            Text(
                              track.artistName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12.sp,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.play_circle_fill_rounded,
                        color: AppColors.primary,
                        size: 30.sp,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        SizedBox(height: 14.h),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 46.h,
                child: ElevatedButton.icon(
                  onPressed: () =>
                      _playTrack(result.tracks.first, openPlayer: true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24.r),
                    ),
                    elevation: 0,
                  ),
                  icon: Icon(Icons.play_arrow_rounded, size: 20.sp),
                  label: Text(
                    'Play All',
                    style: TextStyle(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: SizedBox(
                height: 46.h,
                child: OutlinedButton.icon(
                  onPressed: _isSaved
                      ? _openLibrary
                      : (_isSaving ? null : _savePlaylistToLibrary),
                  style: OutlinedButton.styleFrom(
                    foregroundColor:
                        _isSaved ? AppColors.primary : AppColors.textPrimary,
                    side: BorderSide(
                      color: _isSaved
                          ? AppColors.primary
                          : Colors.white.withValues(alpha: 0.26),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24.r),
                    ),
                  ),
                  icon: _isSaving
                      ? SizedBox(
                          width: 15.w,
                          height: 15.w,
                          child: const CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.primary,
                          ),
                        )
                      : Icon(
                          _isSaved
                              ? Icons.library_music_rounded
                              : Icons.playlist_add_rounded,
                          size: 19.sp,
                        ),
                  label: Text(
                    _isSaved ? 'Open Library' : 'Save Playlist',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 8.h),
        Center(
          child: TextButton.icon(
            onPressed: () {
              setState(() {
                _stage = _MoodStage.prompt;
                _isSaved = false;
                _savedPlaylistName = null;
              });
            },
            icon: Icon(
              Icons.refresh_rounded,
              size: 16.sp,
              color: AppColors.textSecondary,
            ),
            label: Text(
              _savedPlaylistName != null
                  ? 'Saved "$_savedPlaylistName" · Try another mood'
                  : 'Try another mood',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorStage() {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 28.h),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56.w,
            height: 56.w,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.cloud_off_rounded,
              color: AppColors.textSecondary,
              size: 26.sp,
            ),
          ),
          SizedBox(height: 14.h),
          Text(
            'Could Not Load Songs',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 17.sp,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            _errorMessage ?? 'Please check your connection and try again.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13.sp,
            ),
          ),
          SizedBox(height: 18.h),
          SizedBox(
            width: double.infinity,
            height: 46.h,
            child: ElevatedButton(
              onPressed: () => setState(() => _stage = _MoodStage.prompt),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24.r),
                ),
                elevation: 0,
              ),
              child: Text(
                'Try Again',
                style: TextStyle(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _artworkPlaceholder() {
    return Container(
      width: 46.w,
      height: 46.w,
      color: AppColors.surfaceLight,
      child: Icon(
        Icons.music_note_rounded,
        color: AppColors.textSecondary,
        size: 20.sp,
      ),
    );
  }
}
