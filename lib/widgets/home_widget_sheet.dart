import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../controllers/music_controller.dart';
import '../controllers/player_controller.dart';
import '../services/font_service.dart';
import '../services/home_widget_service.dart';
import 'glass_surface.dart';

class HomeWidgetSheet extends StatelessWidget {
  const HomeWidgetSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const HomeWidgetSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final widgetService = Get.find<HomeWidgetService>();
    final player = Get.isRegistered<PlayerController>()
        ? Get.find<PlayerController>()
        : null;
    final fontFamily = Get.isRegistered<FontService>()
        ? Get.find<FontService>().selectedFontFamily.value
        : 'Roboto';
    final isDarkSheet = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDarkSheet ? Colors.white : const Color(0xFF141414);
    final textMuted =
        isDarkSheet ? const Color(0xFFA0A4AD) : const Color(0xFF666A73);
    final borderCol = isDarkSheet
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.08);

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: GlassSurface(
          blurSigma: 22.0,
          topOpacity: 0.72,
          bottomOpacity: 0.90,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
          child: Obx(() {
            final themeStyle = widgetService.widgetThemeStyle.value;
            final track = player?.currentTrack.value;
            final title = track?.title ?? 'WhatsPlay Music';
            final artist = track?.artistName ?? 'Tap to play music';
            final artUrl = track?.artworkUrl;

            final isLightCard = themeStyle == 'cream';
            final List<Color> cardGrad = isLightCard
                ? const [Color(0xFFF6F4EE), Color(0xFFE7E2D8)]
                : themeStyle == 'midnight'
                    ? const [Color(0xFF1E2028), Color(0xFF111216)]
                    : const [Color(0xFF2B2F3C), Color(0xFF15171E)];
            final cardText =
                isLightCard ? const Color(0xFF18181A) : Colors.white;
            final cardSub = isLightCard
                ? const Color(0xFF5A5D66)
                : Colors.white.withValues(alpha: 0.72);

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(height: 10.h),
                Container(
                  width: 40.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: textMuted.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(99.r),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(18.w, 12.h, 12.w, 10.h),
                  child: Row(
                    children: [
                      Icon(
                        CupertinoIcons.rectangle_stack,
                        color: textPrimary,
                        size: 20.sp,
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Home Screen Widgets',
                              style: TextStyle(
                                color: textPrimary,
                                fontSize: 16.sp,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Uses your "$fontFamily" font • 4 widget styles',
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
                ),
                Divider(height: 1, color: borderCol),
                Flexible(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 22.h),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Widget Color Style',
                          style: TextStyle(
                            color: textPrimary,
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 8.h),
                        Row(
                          children: [
                            _stylePill(
                              label: 'Album Mood',
                              selected: themeStyle == 'album',
                              onTap: () =>
                                  widgetService.setWidgetThemeStyle('album'),
                              isDark: isDarkSheet,
                              textPrimary: textPrimary,
                              borderCol: borderCol,
                            ),
                            SizedBox(width: 8.w),
                            _stylePill(
                              label: 'Midnight',
                              selected: themeStyle == 'midnight',
                              onTap: () =>
                                  widgetService.setWidgetThemeStyle('midnight'),
                              isDark: isDarkSheet,
                              textPrimary: textPrimary,
                              borderCol: borderCol,
                            ),
                            SizedBox(width: 8.w),
                            _stylePill(
                              label: 'Soft Cream',
                              selected: themeStyle == 'cream',
                              onTap: () =>
                                  widgetService.setWidgetThemeStyle('cream'),
                              isDark: isDarkSheet,
                              textPrimary: textPrimary,
                              borderCol: borderCol,
                            ),
                          ],
                        ),
                        SizedBox(height: 18.h),

                        // 1. Compact 4x1
                        _widgetSectionHeader(
                          label: 'Compact Bar (4×1)',
                          textPrimary: textPrimary,
                          onAdd: () => _pin(context, widgetService, 'compact'),
                          isDark: isDarkSheet,
                        ),
                        SizedBox(height: 8.h),
                        _previewContainer(
                          grad: cardGrad,
                          isLight: isLightCard,
                          child: Row(
                            children: [
                              _artThumb(artUrl, 42.w),
                              SizedBox(width: 10.w),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: fontFamily,
                                        color: cardText,
                                        fontSize: 13.sp,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      artist,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: fontFamily,
                                        color: cardSub,
                                        fontSize: 11.sp,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(CupertinoIcons.backward_fill,
                                  color: cardText, size: 17.sp),
                              SizedBox(width: 10.w),
                              Icon(CupertinoIcons.play_fill,
                                  color: cardText, size: 20.sp),
                              SizedBox(width: 10.w),
                              Icon(CupertinoIcons.forward_fill,
                                  color: cardText, size: 17.sp),
                            ],
                          ),
                        ),
                        SizedBox(height: 18.h),

                        // 2. Square 2x2 (Vinyl Disc)
                        _widgetSectionHeader(
                          label: 'Vinyl Disc Player (2×2)',
                          textPrimary: textPrimary,
                          onAdd: () => _pin(context, widgetService, 'square'),
                          isDark: isDarkSheet,
                        ),
                        SizedBox(height: 8.h),
                        Center(
                          child: SizedBox(
                            width: 196.w,
                            child: _previewContainer(
                              grad: cardGrad,
                              isLight: isLightCard,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      _VinylDiscThumb(
                                        url: artUrl,
                                        size: 46.w,
                                        isSpinning:
                                            player?.isPlaying.value ?? false,
                                      ),
                                      SizedBox(width: 8.w),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontFamily: fontFamily,
                                                color: cardText,
                                                fontSize: 12.sp,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            Text(
                                              artist,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontFamily: fontFamily,
                                                color: cardSub,
                                                fontSize: 10.5.sp,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  SizedBox(height: 12.h),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceEvenly,
                                    children: [
                                      Icon(CupertinoIcons.backward_fill,
                                          color: cardText, size: 18.sp),
                                      Icon(CupertinoIcons.play_circle_fill,
                                          color: cardText, size: 28.sp),
                                      Icon(CupertinoIcons.forward_fill,
                                          color: cardText, size: 18.sp),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: 18.h),

                        // 3. Editorial 4x2
                        _widgetSectionHeader(
                          label: 'Editorial Card (4×2)',
                          textPrimary: textPrimary,
                          onAdd: () =>
                              _pin(context, widgetService, 'editorial'),
                          isDark: isDarkSheet,
                        ),
                        SizedBox(height: 8.h),
                        _previewContainer(
                          grad: cardGrad,
                          isLight: isLightCard,
                          child: Row(
                            children: [
                              _artThumb(artUrl, 74.w),
                              SizedBox(width: 12.w),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'NOW PLAYING',
                                      style: TextStyle(
                                        color: cardSub,
                                        fontSize: 9.sp,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.1,
                                      ),
                                    ),
                                    SizedBox(height: 3.h),
                                    Text(
                                      title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: fontFamily,
                                        color: cardText,
                                        fontSize: 14.sp,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      artist,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: fontFamily,
                                        color: cardSub,
                                        fontSize: 11.5.sp,
                                      ),
                                    ),
                                    SizedBox(height: 8.h),
                                    Row(
                                      children: [
                                        Icon(CupertinoIcons.backward_fill,
                                            color: cardText, size: 18.sp),
                                        SizedBox(width: 16.w),
                                        Icon(CupertinoIcons.play_circle_fill,
                                            color: cardText, size: 26.sp),
                                        SizedBox(width: 16.w),
                                        Icon(CupertinoIcons.forward_fill,
                                            color: cardText, size: 18.sp),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: 18.h),

                        // 4. AI Mood Playlists (4x2)
                        _widgetSectionHeader(
                          label: 'AI Mood Playlists (4×2)',
                          textPrimary: textPrimary,
                          onAdd: () =>
                              _pin(context, widgetService, 'ai_playlist'),
                          isDark: isDarkSheet,
                        ),
                        SizedBox(height: 8.h),
                        Builder(
                          builder: (_) {
                            final playlists =
                                Get.isRegistered<MusicController>()
                                    ? Get.find<MusicController>()
                                        .customPlaylists
                                    : const [];
                            return _previewContainer(
                              grad: cardGrad,
                              isLight: isLightCard,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'AI Mood Playlists',
                                        style: TextStyle(
                                          fontFamily: fontFamily,
                                          color: cardText,
                                          fontSize: 13.sp,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        '+ Create',
                                        style: TextStyle(
                                          color: cardSub,
                                          fontSize: 11.sp,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                  SizedBox(height: 10.h),
                                  if (playlists.isEmpty)
                                    Center(
                                      child: Column(
                                        children: [
                                          Text(
                                            'Create your first AI Mood Playlist',
                                            style: TextStyle(
                                              fontFamily: fontFamily,
                                              color: cardSub,
                                              fontSize: 11.5.sp,
                                            ),
                                          ),
                                          SizedBox(height: 6.h),
                                          Container(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 12.w,
                                              vertical: 5.h,
                                            ),
                                            decoration: BoxDecoration(
                                              color: cardText.withValues(
                                                alpha: 0.14,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(20.r),
                                            ),
                                            child: Text(
                                              'Generate AI Playlist',
                                              style: TextStyle(
                                                color: cardText,
                                                fontSize: 11.sp,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  else
                                    ...playlists.take(3).map(
                                          (pl) => Padding(
                                            padding: EdgeInsets.symmetric(
                                              vertical: 2.5.h,
                                            ),
                                            child: Text(
                                              '• ${pl.name} (${pl.songCount})',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontFamily: fontFamily,
                                                color: cardText,
                                                fontSize: 12.sp,
                                              ),
                                            ),
                                          ),
                                        ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }

  Future<void> _pin(
    BuildContext context,
    HomeWidgetService service,
    String style,
  ) async {
    final ok = await service.pinWidget(style);
    if (!context.mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Long-press your Home Screen → Widgets → WhatsPlay Music to add.',
          ),
        ),
      );
    }
  }

  Widget _stylePill({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    required bool isDark,
    required Color textPrimary,
    required Color borderCol,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20.r),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(horizontal: 13.w, vertical: 7.h),
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? Colors.white : const Color(0xFF18191D))
              : (isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : Colors.black.withValues(alpha: 0.05)),
          borderRadius: BorderRadius.circular(20.r),
          border: selected ? null : Border.all(color: borderCol),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected
                ? (isDark ? const Color(0xFF141518) : Colors.white)
                : textPrimary,
            fontSize: 12.sp,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _widgetSectionHeader({
    required String label,
    required Color textPrimary,
    required VoidCallback onAdd,
    required bool isDark,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: textPrimary,
            fontSize: 13.sp,
            fontWeight: FontWeight.w700,
          ),
        ),
        InkWell(
          onTap: onAdd,
          borderRadius: BorderRadius.circular(20.r),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
            decoration: BoxDecoration(
              color: isDark ? Colors.white : const Color(0xFF18191D),
              borderRadius: BorderRadius.circular(20.r),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  CupertinoIcons.add,
                  size: 13.sp,
                  color: isDark ? const Color(0xFF141518) : Colors.white,
                ),
                SizedBox(width: 4.w),
                Text(
                  'Add Widget',
                  style: TextStyle(
                    color: isDark ? const Color(0xFF141518) : Colors.white,
                    fontSize: 11.5.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _previewContainer({
    required List<Color> grad,
    required bool isLight,
    required Widget child,
  }) {
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: grad,
        ),
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(
          color: isLight
              ? Colors.black.withValues(alpha: 0.08)
              : Colors.white.withValues(alpha: 0.14),
        ),
      ),
      child: child,
    );
  }

  Widget _artThumb(String? url, double size) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10.r),
      child: SizedBox(
        width: size,
        height: size,
        child: (url != null && url.isNotEmpty)
            ? Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  color: Colors.white12,
                  child: Icon(
                    CupertinoIcons.music_note,
                    color: Colors.white54,
                    size: size * 0.45,
                  ),
                ),
              )
            : Container(
                color: Colors.white12,
                child: Icon(
                  CupertinoIcons.music_note,
                  color: Colors.white54,
                  size: size * 0.45,
                ),
              ),
      ),
    );
  }
}

class _VinylDiscThumb extends StatefulWidget {
  final String? url;
  final double size;
  final bool isSpinning;

  const _VinylDiscThumb({
    required this.url,
    required this.size,
    required this.isSpinning,
  });

  @override
  State<_VinylDiscThumb> createState() => _VinylDiscThumbState();
}

class _VinylDiscThumbState extends State<_VinylDiscThumb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spinCtrl;

  @override
  void initState() {
    super.initState();
    _spinCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );
    if (widget.isSpinning) {
      _spinCtrl.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant _VinylDiscThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSpinning && !_spinCtrl.isAnimating) {
      _spinCtrl.repeat();
    } else if (!widget.isSpinning && _spinCtrl.isAnimating) {
      _spinCtrl.stop();
    }
  }

  @override
  void dispose() {
    _spinCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disc = Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF141518),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.22),
          width: 1.5,
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          ClipOval(
            child: SizedBox(
              width: widget.size * 0.72,
              height: widget.size * 0.72,
              child: (widget.url != null && widget.url!.isNotEmpty)
                  ? Image.network(
                      widget.url!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        color: Colors.white12,
                        child: Icon(
                          CupertinoIcons.music_note,
                          color: Colors.white54,
                          size: widget.size * 0.32,
                        ),
                      ),
                    )
                  : Container(
                      color: Colors.white12,
                      child: Icon(
                        CupertinoIcons.music_note,
                        color: Colors.white54,
                        size: widget.size * 0.32,
                      ),
                    ),
            ),
          ),
          Container(
            width: widget.size * 0.16,
            height: widget.size * 0.16,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFF141518),
            ),
          ),
          Container(
            width: widget.size * 0.06,
            height: widget.size * 0.06,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.75),
            ),
          ),
        ],
      ),
    );

    return RotationTransition(turns: _spinCtrl, child: disc);
  }
}
