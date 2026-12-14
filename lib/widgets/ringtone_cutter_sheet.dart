import 'dart:async';
import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import '../constants/app_colors.dart';
import '../controllers/player_controller.dart';
import '../models/track_model.dart';
import 'glass_surface.dart';

class _RingtoneSuggestion {
  final String label;
  final String subtitle;
  final double startSec;
  final double endSec;

  const _RingtoneSuggestion({
    required this.label,
    required this.subtitle,
    required this.startSec,
    required this.endSec,
  });
}

class RingtoneCutterSheet extends StatefulWidget {
  final TrackModel track;

  const RingtoneCutterSheet({super.key, required this.track});

  static Future<void> show(BuildContext context, TrackModel track) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RingtoneCutterSheet(track: track),
    );
  }

  @override
  State<RingtoneCutterSheet> createState() => _RingtoneCutterSheetState();
}

class _RingtoneCutterSheetState extends State<RingtoneCutterSheet> {
  static const MethodChannel _ringtoneChannel =
      MethodChannel('com.whatsplay.music.app/ringtone');

  late double _totalSec;
  late double _startSec;
  late double _endSec;
  String _selectedSuggestion = 'Best Hook';
  late List<_RingtoneSuggestion> _suggestions;

  String? _localSourcePath;
  bool _isPreparingSource = false;
  bool _isSettingRingtone = false;
  bool _isPreviewing = false;
  String? _statusMessage;

  AudioPlayer? _previewPlayer;
  StreamSubscription<Duration>? _posSub;

  @override
  void initState() {
    super.initState();
    final rawDur = widget.track.durationSeconds > 10
        ? widget.track.durationSeconds.toDouble()
        : 180.0;
    _totalSec = rawDur;
    _suggestions = _buildSuggestions(rawDur);
    final best = _suggestions.first;
    _startSec = best.startSec;
    _endSec = best.endSec;
    _prepareAudioSource();
  }

  List<_RingtoneSuggestion> _buildSuggestions(double total) {
    final clipLen = total < 30 ? total : 30.0;
    final hookStart = (total * 0.34).clamp(0.0, (total - clipLen).clamp(0.0, total));
    final bridgeStart = (total * 0.60).clamp(0.0, (total - clipLen).clamp(0.0, total));
    return [
      _RingtoneSuggestion(
        label: 'Best Hook',
        subtitle: '${_fmt(hookStart)} – ${_fmt(hookStart + clipLen)}',
        startSec: hookStart,
        endSec: hookStart + clipLen,
      ),
      _RingtoneSuggestion(
        label: 'Intro',
        subtitle: '0:00 – ${_fmt(clipLen)}',
        startSec: 0.0,
        endSec: clipLen,
      ),
      _RingtoneSuggestion(
        label: 'Drop / Bridge',
        subtitle: '${_fmt(bridgeStart)} – ${_fmt(bridgeStart + clipLen)}',
        startSec: bridgeStart,
        endSec: bridgeStart + clipLen,
      ),
    ];
  }

  Future<void> _prepareAudioSource() async {
    final existing = widget.track.localFilePath;
    if (existing != null && existing.isNotEmpty && File(existing).existsSync()) {
      setState(() => _localSourcePath = existing);
      return;
    }

    final url = widget.track.audioUrl;
    if (url.isEmpty) {
      setState(() => _statusMessage = 'Audio stream unavailable for this track.');
      return;
    }

    setState(() {
      _isPreparingSource = true;
      _statusMessage = 'Preparing audio clip...';
    });

    try {
      final resp = await http.get(Uri.parse(url)).timeout(
            const Duration(seconds: 25),
          );
      if (!mounted) return;
      if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
        final tempDir = await getTemporaryDirectory();
        final ext = url.toLowerCase().contains('.mp3') ? 'mp3' : 'm4a';
        final file = File('${tempDir.path}/ringtone_src_${widget.track.trackId}.$ext');
        await file.writeAsBytes(resp.bodyBytes, flush: true);
        if (!mounted) return;
        setState(() {
          _localSourcePath = file.path;
          _isPreparingSource = false;
          _statusMessage = null;
        });
      } else {
        setState(() {
          _isPreparingSource = false;
          _statusMessage = 'Could not download audio for ringtone.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isPreparingSource = false;
        _statusMessage = 'Download failed: $e';
      });
    }
  }

  Future<void> _togglePreview() async {
    if (_isPreviewing) {
      await _stopPreview();
      return;
    }
    final path = _localSourcePath;
    if (path == null) return;

    // Pause main player so preview is clear
    if (Get.isRegistered<PlayerController>()) {
      final mainPlayer = Get.find<PlayerController>();
      if (mainPlayer.isPlaying.value) {
        await mainPlayer.togglePlayPause();
      }
    }

    _previewPlayer ??= AudioPlayer();
    try {
      if (mounted) setState(() => _isPreviewing = true);
      await _previewPlayer!.setFilePath(path);
      if (!_isPreviewing || !mounted) return;
      await _previewPlayer!.seek(Duration(milliseconds: (_startSec * 1000).round()));
      if (!_isPreviewing || !mounted) return;
      _posSub?.cancel();
      _posSub = _previewPlayer!.positionStream.listen((pos) {
        if (pos.inMilliseconds >= (_endSec * 1000).round()) {
          _stopPreview();
        }
      });
      unawaited(
        _previewPlayer!.play().whenComplete(() {
          if (mounted && _isPreviewing) {
            _stopPreview();
          }
        }),
      );
    } catch (_) {
      await _stopPreview();
    }
  }

  Future<void> _stopPreview() async {
    _posSub?.cancel();
    _posSub = null;
    try {
      await _previewPlayer?.stop();
    } catch (_) {}
    if (mounted) setState(() => _isPreviewing = false);
  }

  Future<void> _setAsRingtone() async {
    final path = _localSourcePath;
    if (path == null || _isSettingRingtone) return;

    await _stopPreview();

    try {
      final canWrite =
          await _ringtoneChannel.invokeMethod<bool>('canWriteSettings') ??
              false;
      if (!canWrite) {
        await _ringtoneChannel.invokeMethod('openWriteSettings');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Please allow "Modify system settings", then tap Set as Ringtone again.',
              ),
              duration: Duration(seconds: 4),
            ),
          );
        }
        return;
      }

      setState(() => _isSettingRingtone = true);
      final result = await _ringtoneChannel.invokeMethod<String>(
        'trimAndSetRingtone',
        {
          'sourcePath': path,
          'title': widget.track.title,
          'startMs': (_startSec * 1000).round(),
          'endMs': (_endSec * 1000).round(),
        },
      );

      if (!mounted) return;
      setState(() => _isSettingRingtone = false);

      if (result == 'OK') {
        Navigator.pop(context);
        Get.snackbar(
          'Ringtone Set',
          '"${widget.track.title}" (${_fmt(_startSec)}–${_fmt(_endSec)}) is now your ringtone!',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.surfaceLight,
          colorText: AppColors.textPrimary,
          duration: const Duration(seconds: 3),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not set ringtone ($result)')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSettingRingtone = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _previewPlayer?.dispose();
    super.dispose();
  }

  String _fmt(double sec) {
    final total = sec.round().clamp(0, 3600);
    final m = total ~/ 60;
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? Colors.white : const Color(0xFF141414);
    final textMuted =
        isDark ? const Color(0xFFA0A4AD) : const Color(0xFF666A73);
    final borderCol = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.08);
    final cardBg = isDark
        ? Colors.white.withValues(alpha: 0.06)
        : Colors.black.withValues(alpha: 0.05);

    final clipSeconds = (_endSec - _startSec).round().clamp(1, 30);

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: GlassSurface(
          blurSigma: 22.0,
          topOpacity: 0.72,
          bottomOpacity: 0.90,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(18.w, 12.h, 18.w, 22.h),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40.w,
                    height: 4.h,
                    decoration: BoxDecoration(
                      color: textMuted.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(99.r),
                    ),
                  ),
                ),
                SizedBox(height: 12.h),
                Row(
                  children: [
                    Icon(
                      CupertinoIcons.bell_fill,
                      color: AppColors.primary,
                      size: 20.sp,
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ringtone Cutter',
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${widget.track.title} • ${widget.track.artistName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: textMuted,
                              fontSize: 11.5.sp,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(CupertinoIcons.xmark, color: textMuted),
                    ),
                  ],
                ),
                SizedBox(height: 12.h),
                Text(
                  'Suggested Best Parts (30s)',
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 8.h),
                SizedBox(
                  height: 44.h,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _suggestions.length,
                    separatorBuilder: (_, _) => SizedBox(width: 8.w),
                    itemBuilder: (_, idx) {
                      final s = _suggestions[idx];
                      final selected = _selectedSuggestion == s.label;
                      return InkWell(
                        onTap: () {
                          _stopPreview();
                          setState(() {
                            _selectedSuggestion = s.label;
                            _startSec = s.startSec;
                            _endSec = s.endSec;
                          });
                        },
                        borderRadius: BorderRadius.circular(20.r),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: EdgeInsets.symmetric(
                            horizontal: 14.w,
                            vertical: 6.h,
                          ),
                          decoration: BoxDecoration(
                            color: selected ? AppColors.primary : cardBg,
                            borderRadius: BorderRadius.circular(20.r),
                            border: selected
                                ? null
                                : Border.all(color: borderCol),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.label,
                                style: TextStyle(
                                  color: selected ? Colors.black : textPrimary,
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                s.subtitle,
                                style: TextStyle(
                                  color: selected
                                      ? Colors.black.withValues(alpha: 0.72)
                                      : textMuted,
                                  fontSize: 10.sp,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                SizedBox(height: 16.h),
                Container(
                  padding: EdgeInsets.all(14.w),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(color: borderCol),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Trim Clip (${clipSeconds}s)',
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${_fmt(_startSec)}  →  ${_fmt(_endSec)}',
                            style: TextStyle(
                              color: AppColors.primary,
                              fontSize: 12.5.sp,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 6.h),
                      RangeSlider(
                        values: RangeValues(_startSec, _endSec),
                        min: 0.0,
                        max: _totalSec,
                        activeColor: AppColors.primary,
                        inactiveColor: textMuted.withValues(alpha: 0.25),
                        onChanged: (values) {
                          double start = values.start;
                          double end = values.end;
                          if (end - start > 30.0) {
                            if ((start - _startSec).abs() > 0.01) {
                              end = (start + 30.0).clamp(0.0, _totalSec);
                            } else {
                              start = (end - 30.0).clamp(0.0, _totalSec);
                            }
                          }
                          if (end - start < 5.0 && _totalSec >= 5.0) {
                            end = (start + 5.0).clamp(0.0, _totalSec);
                            if (end - start < 5.0) {
                              start = (end - 5.0).clamp(0.0, _totalSec);
                            }
                          }
                          setState(() {
                            _selectedSuggestion = 'Custom';
                            _startSec = start;
                            _endSec = end;
                          });
                        },
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '0:00',
                            style: TextStyle(color: textMuted, fontSize: 10.5.sp),
                          ),
                          Text(
                            'Max 30 sec ringtone',
                            style: TextStyle(color: textMuted, fontSize: 10.5.sp),
                          ),
                          Text(
                            _fmt(_totalSec),
                            style: TextStyle(color: textMuted, fontSize: 10.5.sp),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (_statusMessage != null) ...[
                  SizedBox(height: 10.h),
                  Row(
                    children: [
                      if (_isPreparingSource) ...[
                        SizedBox(
                          width: 14.w,
                          height: 14.w,
                          child: const CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 8.w),
                      ],
                      Expanded(
                        child: Text(
                          _statusMessage!,
                          style: TextStyle(color: textMuted, fontSize: 12.sp),
                        ),
                      ),
                    ],
                  ),
                ],
                SizedBox(height: 16.h),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed:
                            (_localSourcePath == null || _isPreparingSource)
                                ? null
                                : _togglePreview,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: textPrimary,
                          side: BorderSide(color: borderCol),
                          padding: EdgeInsets.symmetric(vertical: 13.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24.r),
                          ),
                        ),
                        icon: Icon(
                          _isPreviewing
                              ? CupertinoIcons.stop_fill
                              : CupertinoIcons.play_fill,
                          size: 16.sp,
                        ),
                        label: Text(
                          _isPreviewing ? 'Stop' : 'Preview',
                          style: TextStyle(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 10.w),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        onPressed: (_localSourcePath == null ||
                                _isPreparingSource ||
                                _isSettingRingtone)
                            ? null
                            : _setAsRingtone,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.black,
                          padding: EdgeInsets.symmetric(vertical: 13.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24.r),
                          ),
                        ),
                        icon: _isSettingRingtone
                            ? SizedBox(
                                width: 16.w,
                                height: 16.w,
                                child: const CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.black,
                                ),
                              )
                            : Icon(CupertinoIcons.bell_fill, size: 16.sp),
                        label: Text(
                          _isSettingRingtone ? 'Setting...' : 'Set as Ringtone',
                          style: TextStyle(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
