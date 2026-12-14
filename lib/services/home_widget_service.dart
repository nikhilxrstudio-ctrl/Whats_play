import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../controllers/music_controller.dart';
import '../controllers/player_controller.dart';
import '../models/track_model.dart';
import '../utils/artwork_color_extractor.dart';
import 'font_service.dart';

/// Syncs currently playing track, soft adaptive theme colors, and the user's
/// selected app Font Family to the 3 native Android Home Screen Music Widgets.
class HomeWidgetService extends GetxService {
  static const MethodChannel _channel =
      MethodChannel('com.whatsplay.music.app/home_widget');
  static const String _prefWidgetTheme = 'home_widget_theme_style';

  /// 'album' | 'midnight' | 'cream'
  final RxString widgetThemeStyle = 'album'.obs;

  String? _lastArtUrl;
  String? _cachedArtPath;
  bool _isSyncing = false;
  bool _needsResync = false;
  Worker? _trackWorker;
  Worker? _playWorker;
  Worker? _fontWorker;
  Worker? _playlistWorker;

  Future<HomeWidgetService> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefWidgetTheme);
      if (saved != null &&
          (saved == 'album' || saved == 'midnight' || saved == 'cream')) {
        widgetThemeStyle.value = saved;
      }
    } catch (e) {
      debugPrint('[HomeWidgetService] Prefs load error: $e');
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'onWidgetAction') {
          final action = call.arguments as String?;
          _handleWidgetAction(action);
        }
      });
    }

    // Bind reactive listeners once controllers are ready
    Future.microtask(() async {
      _bindListeners();
      await _consumePendingWidgetAction();
    });
    return this;
  }

  Future<void> _consumePendingWidgetAction() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final pending =
          await _channel.invokeMethod<String>('consumePendingWidgetAction');
      if (pending != null && pending.isNotEmpty) {
        await _handleWidgetAction(pending);
      }
    } catch (e) {
      debugPrint('[HomeWidgetService] consumePendingWidgetAction error: $e');
    }
  }

  void _bindListeners() {
    if (Get.isRegistered<PlayerController>()) {
      final player = Get.find<PlayerController>();
      _trackWorker = ever(player.currentTrack, (_) => syncWidget());
      _playWorker = ever(player.isPlaying, (_) => syncWidget());
    }
    if (Get.isRegistered<FontService>()) {
      final fontService = Get.find<FontService>();
      _fontWorker = ever(fontService.selectedFontFamily, (_) => syncWidget());
    }
    if (Get.isRegistered<MusicController>()) {
      final musicCtrl = Get.find<MusicController>();
      _playlistWorker = ever(musicCtrl.customPlaylists, (_) => syncWidget());
    }
    unawaited(syncWidget());
  }

  Future<void> _handleWidgetAction(String? action) async {
    if (!Get.isRegistered<PlayerController>() || action == null) return;
    final player = Get.find<PlayerController>();

    if (player.currentTrack.value != null) {
      switch (action) {
        case 'play_pause':
          await player.togglePlayPause();
          break;
        case 'next':
          await player.playNext();
          break;
        case 'prev':
          await player.playPrevious();
          break;
      }
      return;
    }

    // Cold start after app kill: restore last played or trending track & play
    for (int i = 0; i < 20; i++) {
      final music = Get.isRegistered<MusicController>()
          ? Get.find<MusicController>()
          : null;
      final List<TrackModel> candidates = [
        if (music != null) ...music.listeningHistory,
        ...player.downloadedTracks,
        if (music != null) ...music.trendingTracks,
      ];
      if (candidates.isNotEmpty) {
        final targetIdx = (action == 'next' && candidates.length > 1) ? 1 : 0;
        await player.playTrack(candidates[targetIdx], queue: candidates);
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
  }

  Future<void> setWidgetThemeStyle(String style) async {
    if (style != 'album' && style != 'midnight' && style != 'cream') return;
    widgetThemeStyle.value = style;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefWidgetTheme, style);
    } catch (_) {}
    await syncWidget();
  }

  Future<bool> pinWidget(String style) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    await syncWidget();
    try {
      final ok = await _channel.invokeMethod<bool>(
        'pinMusicWidget',
        {'style': style},
      );
      return ok ?? false;
    } catch (e) {
      debugPrint('[HomeWidgetService] pinWidget error: $e');
      return false;
    }
  }

  Future<void> syncWidget() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    if (_isSyncing) {
      _needsResync = true;
      return;
    }
    _isSyncing = true;
    try {
      final player = Get.isRegistered<PlayerController>()
          ? Get.find<PlayerController>()
          : null;
      final TrackModel? track = player?.currentTrack.value;
      final bool isPlaying = player?.isPlaying.value ?? false;
      final String title = track?.title ?? 'WhatsPlay Music';
      final String artist = track?.artistName ?? 'Tap to play music';
      final String fontFamily = Get.isRegistered<FontService>()
          ? Get.find<FontService>().selectedFontFamily.value
          : 'Roboto';

      // Determine soft, non-harsh-green colors
      Color bgStart;
      Color bgEnd;
      Color textColor;
      Color subColor;
      bool isLight = false;

      if (widgetThemeStyle.value == 'cream') {
        isLight = true;
        bgStart = const Color(0xFFF6F4EE);
        bgEnd = const Color(0xFFE7E2D8);
        textColor = const Color(0xFF18181A);
        subColor = const Color(0xFF5A5D66);
      } else if (widgetThemeStyle.value == 'midnight') {
        bgStart = const Color(0xFF1E2028);
        bgEnd = const Color(0xFF111216);
        textColor = Colors.white;
        subColor = const Color(0xFFB8BCC6);
      } else {
        // Album Mood (softened dominant color)
        Color dominant = const Color(0xFF282B36);
        final artUrl = track?.artworkUrl;
        if (artUrl != null && artUrl.isNotEmpty) {
          try {
            dominant = await ArtworkColorExtractor.extractDominantColor(artUrl);
          } catch (_) {}
        }
        bgStart = Color.lerp(dominant, const Color(0xFF16171D), 0.35)!;
        bgEnd = Color.lerp(dominant, const Color(0xFF0B0C10), 0.65)!;
        textColor = Colors.white;
        subColor = Colors.white.withValues(alpha: 0.75);
      }

      // Cache artwork file
      String? artPath;
      final localPath = track?.localFilePath;
      final artUrl = track?.artworkUrl;
      if (localPath != null &&
          artUrl != null &&
          artUrl.isNotEmpty &&
          artUrl == _lastArtUrl &&
          _cachedArtPath != null &&
          File(_cachedArtPath!).existsSync()) {
        artPath = _cachedArtPath;
      } else if (artUrl != null && artUrl.isNotEmpty) {
        artPath = await _cacheArtwork(artUrl);
      } else {
        _lastArtUrl = null;
        _cachedArtPath = null;
      }

      // Render user's selected Font Family into crisp PNGs for RemoteViews
      final tempDir = await getTemporaryDirectory();
      final titleImgPath = await _renderTextBitmap(
        text: title,
        fontFamily: fontFamily,
        fontSize: 30,
        fontWeight: FontWeight.w700,
        color: textColor,
        maxWidth: 420,
        outPath: '${tempDir.path}/widget_title.png',
      );
      final artistImgPath = await _renderTextBitmap(
        text: artist,
        fontFamily: fontFamily,
        fontSize: 23,
        fontWeight: FontWeight.w500,
        color: subColor,
        maxWidth: 420,
        outPath: '${tempDir.path}/widget_artist.png',
      );

      final playlists = Get.isRegistered<MusicController>()
          ? Get.find<MusicController>().customPlaylists
          : const [];
      String? formatPl(int idx) => idx < playlists.length
          ? '${playlists[idx].name} • ${playlists[idx].songCount} songs'
          : null;

      final aiHeaderImgPath = await _renderTextBitmap(
        text: 'AI Mood Playlists',
        fontFamily: fontFamily,
        fontSize: 30,
        fontWeight: FontWeight.w700,
        color: textColor,
        maxWidth: 360,
        outPath: '${tempDir.path}/widget_ai_header.png',
      );

      final List<String?> playlistTexts = List.generate(4, formatPl);
      final List<String?> playlistImgPaths = [];
      for (int i = 0; i < 4; i++) {
        final label = playlistTexts[i];
        if (label != null) {
          playlistImgPaths.add(
            await _renderTextBitmap(
              text: label,
              fontFamily: fontFamily,
              fontSize: 25,
              fontWeight: FontWeight.w600,
              color: textColor,
              maxWidth: 420,
              outPath: '${tempDir.path}/widget_ai_item_${i + 1}.png',
            ),
          );
        } else {
          playlistImgPaths.add(null);
        }
      }

      await _channel.invokeMethod('updateMusicWidget', {
        'title': title,
        'artist': artist,
        'isPlaying': isPlaying,
        'isLight': isLight,
        'bgStart': bgStart.toARGB32(),
        'bgEnd': bgEnd.toARGB32(),
        'textColor': textColor.toARGB32(),
        'subColor': subColor.toARGB32(),
        'artPath': artPath,
        'titleImgPath': titleImgPath,
        'artistImgPath': artistImgPath,
        'aiHeaderImgPath': aiHeaderImgPath,
        'playlist1': playlistTexts[0],
        'playlist2': playlistTexts[1],
        'playlist3': playlistTexts[2],
        'playlist4': playlistTexts[3],
        'playlist1ImgPath': playlistImgPaths[0],
        'playlist2ImgPath': playlistImgPaths[1],
        'playlist3ImgPath': playlistImgPaths[2],
        'playlist4ImgPath': playlistImgPaths[3],
      });
    } catch (e) {
      debugPrint('[HomeWidgetService] syncWidget error: $e');
    } finally {
      _isSyncing = false;
      if (_needsResync) {
        _needsResync = false;
        unawaited(syncWidget());
      }
    }
  }

  Future<String?> _cacheArtwork(String url) async {
    try {
      if (url == _lastArtUrl &&
          _cachedArtPath != null &&
          File(_cachedArtPath!).existsSync()) {
        return _cachedArtPath;
      }
      final resp = await http.get(Uri.parse(url)).timeout(
            const Duration(seconds: 6),
          );
      if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
        final tempDir = await getTemporaryDirectory();
        final file = File('${tempDir.path}/widget_art.jpg');
        await file.writeAsBytes(resp.bodyBytes, flush: true);
        _lastArtUrl = url;
        _cachedArtPath = file.path;
        return file.path;
      }
    } catch (_) {}
    return _cachedArtPath;
  }

  Future<String?> _renderTextBitmap({
    required String text,
    required String fontFamily,
    required double fontSize,
    required FontWeight fontWeight,
    required Color color,
    required double maxWidth,
    required String outPath,
  }) async {
    try {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: fontFamily,
            fontSize: fontSize,
            fontWeight: fontWeight,
            color: color,
          ),
        ),
        maxLines: 1,
        ellipsis: '…',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: maxWidth);

      final w = painter.width.ceil().clamp(4, maxWidth.ceil());
      final h = painter.height.ceil().clamp(4, 96);

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      painter.paint(canvas, Offset.zero);
      final picture = recorder.endRecording();
      final img = await picture.toImage(w, h);
      final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return null;

      final file = File(outPath);
      await file.writeAsBytes(byteData.buffer.asUint8List(), flush: true);
      return file.path;
    } catch (_) {
      return null;
    }
  }

  @override
  void onClose() {
    _trackWorker?.dispose();
    _playWorker?.dispose();
    _fontWorker?.dispose();
    _playlistWorker?.dispose();
    super.onClose();
  }
}
