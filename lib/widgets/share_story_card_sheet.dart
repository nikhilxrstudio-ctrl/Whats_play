import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/track_model.dart';
import '../utils/artwork_color_extractor.dart';
import 'glass_surface.dart';

enum _StoryCardTheme { albumMood, midnightGlass, softCream }

class ShareStoryCardSheet extends StatefulWidget {
  final TrackModel track;

  const ShareStoryCardSheet({super.key, required this.track});

  static Future<void> show(BuildContext context, TrackModel track) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ShareStoryCardSheet(track: track),
    );
  }

  @override
  State<ShareStoryCardSheet> createState() => _ShareStoryCardSheetState();
}

class _ShareStoryCardSheetState extends State<ShareStoryCardSheet> {
  final GlobalKey _cardBoundaryKey = GlobalKey();
  _StoryCardTheme _selectedTheme = _StoryCardTheme.albumMood;
  Color _dominantColor = const Color(0xFF2B2D42);
  Color _secondaryColor = const Color(0xFF1A1B26);
  bool _isSharing = false;

  @override
  void initState() {
    super.initState();
    _extractColors();
  }

  Future<void> _extractColors() async {
    final url = widget.track.artworkUrl;
    if (url == null || url.isEmpty) return;
    try {
      final dominant = await ArtworkColorExtractor.extractDominantColor(url);
      if (!mounted) return;
      setState(() {
        _dominantColor = Color.lerp(dominant, const Color(0xFF14151A), 0.35)!;
        _secondaryColor = Color.lerp(dominant, const Color(0xFF0A0B0E), 0.65)!;
      });
    } catch (_) {}
  }

  Future<void> _captureAndShare() async {
    if (_isSharing) return;
    setState(() => _isSharing = true);
    try {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      final boundary = _cardBoundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Unable to render story card')),
          );
        }
        return;
      }

      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;

      final bytes = byteData.buffer.asUint8List();
      final tempDir = await getTemporaryDirectory();
      final file = File(
        '${tempDir.path}/whatsplay_story_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes, flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text:
              'Listening to ${widget.track.title} by ${widget.track.artistName} on WhatsPlay Music\nhttps://whats-play-web.vercel.app/open.html',
        ),
      );

      await Clipboard.setData(
        const ClipboardData(text: 'https://whats-play-web.vercel.app/open.html'),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Link copied! Paste it as a Link Sticker in your Instagram Story.',
            ),
            duration: Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Share failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkSheet = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDarkSheet ? Colors.white : const Color(0xFF141414);
    final textMuted =
        isDarkSheet ? const Color(0xFFA0A4AD) : const Color(0xFF666A73);
    final borderCol = isDarkSheet
        ? Colors.white.withValues(alpha: 0.1)
        : Colors.black.withValues(alpha: 0.08);

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.90,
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
            children: [
              Container(
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: textMuted.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(99.r),
                ),
              ),
              SizedBox(height: 14.h),
              Row(
                children: [
                  Icon(
                    CupertinoIcons.sparkles,
                    color: textPrimary,
                    size: 20.sp,
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      'Share Song Story Card',
                      style: TextStyle(
                        color: textPrimary,
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(CupertinoIcons.xmark, color: textMuted),
                  ),
                ],
              ),
              SizedBox(height: 10.h),
              // Card style selector (soft neutral pills, no harsh green)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _themePill(
                    label: 'Album Mood',
                    theme: _StoryCardTheme.albumMood,
                    isDarkSheet: isDarkSheet,
                    textPrimary: textPrimary,
                    borderCol: borderCol,
                  ),
                  SizedBox(width: 8.w),
                  _themePill(
                    label: 'Midnight',
                    theme: _StoryCardTheme.midnightGlass,
                    isDarkSheet: isDarkSheet,
                    textPrimary: textPrimary,
                    borderCol: borderCol,
                  ),
                  SizedBox(width: 8.w),
                  _themePill(
                    label: 'Soft Cream',
                    theme: _StoryCardTheme.softCream,
                    isDarkSheet: isDarkSheet,
                    textPrimary: textPrimary,
                    borderCol: borderCol,
                  ),
                ],
              ),
              SizedBox(height: 18.h),
              // Capturable Story Card
              RepaintBoundary(
                key: _cardBoundaryKey,
                child: _buildStoryCard(),
              ),
              SizedBox(height: 20.h),
              SizedBox(
                width: double.infinity,
                height: 48.h,
                child: ElevatedButton.icon(
                  onPressed: _isSharing ? null : _captureAndShare,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDarkSheet
                        ? Colors.white
                        : const Color(0xFF18191D),
                    foregroundColor: isDarkSheet
                        ? const Color(0xFF141518)
                        : Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24.r),
                    ),
                  ),
                  icon: _isSharing
                      ? SizedBox(
                          width: 18.w,
                          height: 18.w,
                          child: const CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : Icon(CupertinoIcons.share, size: 19.sp),
                  label: Text(
                    _isSharing
                        ? 'Preparing Story Card...'
                        : 'Share to Instagram / WhatsApp',
                    style: TextStyle(
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }

  Widget _themePill({
    required String label,
    required _StoryCardTheme theme,
    required bool isDarkSheet,
    required Color textPrimary,
    required Color borderCol,
  }) {
    final selected = _selectedTheme == theme;
    return InkWell(
      onTap: () => setState(() => _selectedTheme = theme),
      borderRadius: BorderRadius.circular(20.r),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 7.h),
        decoration: BoxDecoration(
          color: selected
              ? (isDarkSheet ? Colors.white : const Color(0xFF18191D))
              : (isDarkSheet
                  ? Colors.white.withValues(alpha: 0.06)
                  : Colors.black.withValues(alpha: 0.05)),
          borderRadius: BorderRadius.circular(20.r),
          border: selected ? null : Border.all(color: borderCol),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected
                ? (isDarkSheet ? const Color(0xFF141518) : Colors.white)
                : textPrimary,
            fontSize: 12.sp,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildStoryCard() {
    final isLightCard = _selectedTheme == _StoryCardTheme.softCream;

    final List<Color> gradientColors;
    if (_selectedTheme == _StoryCardTheme.albumMood) {
      gradientColors = [_dominantColor, _secondaryColor];
    } else if (_selectedTheme == _StoryCardTheme.midnightGlass) {
      gradientColors = const [Color(0xFF1E2028), Color(0xFF111216)];
    } else {
      gradientColors = const [Color(0xFFF6F4EE), Color(0xFFE7E2D8)];
    }

    final titleCol = isLightCard ? const Color(0xFF18181A) : Colors.white;
    final subCol = isLightCard
        ? const Color(0xFF5A5D66)
        : Colors.white.withValues(alpha: 0.72);
    final pillBg = isLightCard
        ? Colors.black.withValues(alpha: 0.07)
        : Colors.white.withValues(alpha: 0.12);
    final cardBorder = isLightCard
        ? Colors.black.withValues(alpha: 0.08)
        : Colors.white.withValues(alpha: 0.14);

    return Container(
      width: 276.w,
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.32),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: pillBg,
                  borderRadius: BorderRadius.circular(99.r),
                ),
                child: Text(
                  'NOW PLAYING',
                  style: TextStyle(
                    color: titleCol,
                    fontSize: 9.5.sp,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              Icon(
                CupertinoIcons.headphones,
                color: subCol,
                size: 16.sp,
              ),
            ],
          ),
          SizedBox(height: 16.h),
          Container(
            width: 224.w,
            height: 224.w,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18.r),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18.r),
              child: (widget.track.artworkUrl != null &&
                      widget.track.artworkUrl!.isNotEmpty)
                  ? Image.network(
                      widget.track.artworkUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        color: pillBg,
                        child: Icon(
                          CupertinoIcons.music_note,
                          color: subCol,
                          size: 56.sp,
                        ),
                      ),
                    )
                  : Container(
                      color: pillBg,
                      child: Icon(
                        CupertinoIcons.music_note,
                        color: subCol,
                        size: 56.sp,
                      ),
                    ),
            ),
          ),
          SizedBox(height: 16.h),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              widget.track.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: titleCol,
                fontSize: 16.5.sp,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
              ),
            ),
          ),
          SizedBox(height: 4.h),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              widget.track.artistName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: subCol,
                fontSize: 12.5.sp,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          SizedBox(height: 14.h),
          // Minimalist neutral progress bar (no harsh green)
          Container(
            height: 3.h,
            width: double.infinity,
            decoration: BoxDecoration(
              color: subCol.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(99.r),
            ),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: 0.48,
              child: Container(
                decoration: BoxDecoration(
                  color: titleCol.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(99.r),
                ),
              ),
            ),
          ),
          SizedBox(height: 14.h),
          Row(
            children: [
              Icon(
                CupertinoIcons.play_circle_fill,
                color: titleCol.withValues(alpha: 0.88),
                size: 18.sp,
              ),
              SizedBox(width: 6.w),
              Text(
                'WhatsPlay Music',
                style: TextStyle(
                  color: titleCol.withValues(alpha: 0.9),
                  fontSize: 11.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                'whats-play-web.vercel.app',
                style: TextStyle(
                  color: subCol,
                  fontSize: 9.5.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
