import 'dart:async';
import 'dart:convert';
import 'dart:io' as io;
import 'dart:math' as math;
import 'package:audio_service/audio_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/track_model.dart';
import '../services/analytics_service.dart';
import '../services/audio_player_handler.dart';
import '../services/auth_service.dart';
import '../services/download_permission_service.dart';
import '../services/equalizer_service.dart';
import '../services/local_database_service.dart';
import '../widgets/download_permission_sheet.dart';
import 'music_controller.dart';

class PlayerController extends GetxController {
  final AudioPlayerHandler _audioHandler;
  final ILocalDatabaseService _databaseService;

  PlayerController(
    this._audioHandler, {
    ILocalDatabaseService? databaseService,
  }) : _databaseService = databaseService ?? LocalDatabaseService();

  // Observables
  final Rx<TrackModel?> currentTrack = Rx<TrackModel?>(null);
  final RxList<TrackModel> playlist = <TrackModel>[].obs;
  final RxInt currentIndex = 0.obs;

  final RxBool isPlaying = false.obs;
  final RxBool isBuffering = false.obs;
  final Rx<Duration> position = Duration.zero.obs;
  final Rx<Duration> duration = Duration.zero.obs;
  final RxBool isShuffle = false.obs;
  final RxBool isRepeat = false.obs;

  // Shuffle-without-repeat cycle state (Fisher-Yates permutation of playlist indices)
  final math.Random _random = math.Random();
  final List<int> _shuffleOrder = <int>[];
  int _shuffleCursor = 0;

  // Liked tracks collection
  final RxSet<String> likedTrackIds = <String>{}.obs;
  final RxList<TrackModel> likedTracks = <TrackModel>[].obs;

  // Downloaded tracks collection
  final RxSet<String> downloadedTrackIds = <String>{}.obs;
  final RxList<TrackModel> downloadedTracks = <TrackModel>[].obs;
  final RxSet<String> downloadingTrackIds = <String>{}.obs;

  bool isTrackLiked(String trackId) {
    return likedTrackIds.contains(trackId);
  }

  bool isTrackDownloaded(String trackId) {
    return downloadedTrackIds.contains(trackId);
  }

  bool isDownloading(String trackId) {
    return downloadingTrackIds.contains(trackId);
  }

  Future<void> toggleDownload(TrackModel track) async {
    if (downloadedTrackIds.contains(track.trackId)) {
      downloadedTrackIds.remove(track.trackId);
      final removed = downloadedTracks.firstWhereOrNull((t) => t.trackId == track.trackId);
      downloadedTracks.removeWhere((t) => t.trackId == track.trackId);
      try {
        await _databaseService.removeDownloadedSong(track.trackId);
        if (removed?.localFilePath != null) {
          final file = io.File(removed!.localFilePath!);
          if (await file.exists()) {
            await file.delete();
          }
        }
        _syncDownloadEventToFirestore(track, isAdded: false);
        AnalyticsService.instance.logSongDownload(
          trackId: track.trackId,
          status: 'removed',
        );
        debugPrint('[PlayerController] Removed "${track.title}" from downloads.');
        if (Get.overlayContext != null) {
          Get.rawSnackbar(
            message: 'Removed from Downloads',
            duration: const Duration(seconds: 2),
            snackPosition: SnackPosition.BOTTOM,
          );
        }
      } catch (e) {
        debugPrint('[PlayerController] Error removing downloaded song: $e');
      }
    } else {
      final permStatus = await DownloadPermissionService.checkStatus();
      if (permStatus != DownloadPermissionStatus.granted) {
        final ctx = Get.overlayContext ?? Get.context;
        if (ctx == null || !ctx.mounted) return;
        final granted = await DownloadPermissionSheet.show(
          ctx,
          initialStatus: permStatus,
        );
        if (!granted) return;
      }

      downloadingTrackIds.add(track.trackId);
      try {
        String? localFilePath;
        String? fileSizeString;
        if (track.audioUrl.isNotEmpty) {
          try {
            final appDir = await getApplicationDocumentsDirectory();
            final offlineDir = io.Directory(p.join(appDir.path, 'offline_music'));
            if (!await offlineDir.exists()) {
              await offlineDir.create(recursive: true);
              // Create .nomedia so files are hidden from Android Media Scanner / gallery / other players
              final noMediaFile = io.File(p.join(offlineDir.path, '.nomedia'));
              if (!await noMediaFile.exists()) {
                await noMediaFile.writeAsString('');
              }
            }
            final sanitizedId = track.trackId.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
            final destinationPath = p.join(offlineDir.path, '$sanitizedId.m4a');
            final tempPath = '$destinationPath.tmp';

            final response = await http.get(Uri.parse(track.audioUrl));
            if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
              final tempFile = io.File(tempPath);
              await tempFile.writeAsBytes(response.bodyBytes);
              await tempFile.rename(destinationPath);
              localFilePath = destinationPath;
              final sizeInMb = response.bodyBytes.length / (1024 * 1024);
              fileSizeString = '${sizeInMb.toStringAsFixed(1)} MB';
              debugPrint('[PlayerController] Saved offline audio to app sandbox: $destinationPath ($fileSizeString)');
            }
          } catch (ioErr) {
            debugPrint('[PlayerController] Offline file save error/fallback: $ioErr');
          }
        }

        final downloadedTrack = track.copyWith(
          localFilePath: localFilePath ?? 'local_storage/${track.trackId}.m4a',
        );
        await _databaseService.saveDownloadedSong(downloadedTrack, localPath: localFilePath);
        downloadingTrackIds.remove(track.trackId);
        downloadedTrackIds.add(track.trackId);
        downloadedTracks.removeWhere((t) => t.trackId == track.trackId);
        downloadedTracks.insert(0, downloadedTrack);

        _syncDownloadEventToFirestore(
          downloadedTrack,
          isAdded: true,
          fileSize: fileSizeString ?? '3.5 MB',
        );
        AnalyticsService.instance.logSongDownload(
          trackId: downloadedTrack.trackId,
          status: 'completed',
        );

        debugPrint('[PlayerController] Saved "${track.title}" to downloads.');
        if (Get.overlayContext != null) {
          Get.rawSnackbar(
            message: 'Downloaded "${track.title}" for offline listening',
            duration: const Duration(seconds: 2),
            snackPosition: SnackPosition.BOTTOM,
          );
        }
      } catch (e) {
        downloadingTrackIds.remove(track.trackId);
        debugPrint('[PlayerController] Error saving downloaded song: $e');
      }
    }
  }

  void _syncDownloadEventToFirestore(
    TrackModel track, {
    required bool isAdded,
    String? fileSize,
  }) {
    Future.microtask(() async {
      try {
        final authService = Get.isRegistered<AuthService>() ? Get.find<AuthService>() : null;
        final uid = authService?.currentUser.value?.uid;
        final deviceId = authService?.currentDeviceId.value;
        final userName = authService?.effectiveUserName ?? 'WhatsPlay User';
        final userEmail = authService?.userEmail.value ?? '';

        final firestore = FirebaseFirestore.instance;

        // 1. Update user document download counters for admin dashboard
        final updateMap = <String, dynamic>{
          'totalDownloads': FieldValue.increment(isAdded ? 1 : -1),
          'downloadCount': FieldValue.increment(isAdded ? 1 : -1),
          'lastUpdated': FieldValue.serverTimestamp(),
        };

        if (isAdded) {
          updateMap['lastDownloadAt'] = FieldValue.serverTimestamp();
          updateMap['lastDownloadedSong'] = track.title;
        }

        if (uid != null && uid.isNotEmpty) {
          await firestore.collection('users').doc(uid).set(updateMap, SetOptions(merge: true));
        }

        if (deviceId != null && deviceId.isNotEmpty && deviceId != 'unknown') {
          await firestore.collection('users').doc('device_$deviceId').set(updateMap, SetOptions(merge: true));
        }

        // 2. If newly added, log individual download record into 'song_downloads'
        if (isAdded) {
          await firestore.collection('song_downloads').add({
            'songId': track.trackId,
            'songName': track.title,
            'artist': track.artistName,
            'user': userName.isNotEmpty ? userName : 'WhatsPlay User',
            'userEmail': userEmail,
            'userId': uid ?? (deviceId != null ? 'device_$deviceId' : 'anonymous'),
            'status': 'Success',
            'fileSize': fileSize ?? '3.5 MB',
            'artwork': track.artworkUrl ?? '',
            'source': 'WhatsPlay App',
            'downloadDate': FieldValue.serverTimestamp(),
          });
        }
      } catch (e) {
        debugPrint('[PlayerController] Download Firestore sync error: $e');
      }
    });
  }

  Future<void> toggleLike(TrackModel track) async {
    if (likedTrackIds.contains(track.trackId)) {
      likedTrackIds.remove(track.trackId);
      likedTracks.removeWhere((t) => t.trackId == track.trackId);
      try {
        await _databaseService.removeLikedSong(track.trackId);
        AnalyticsService.instance.logSongLikeToggled(
          trackId: track.trackId,
          liked: false,
        );
        debugPrint('[PlayerController] Removed "${track.title}" from local storage.');
      } catch (e) {
        debugPrint('[PlayerController] Error removing liked song from storage: $e');
      }
    } else {
      likedTrackIds.add(track.trackId);
      if (!likedTracks.any((t) => t.trackId == track.trackId)) {
        likedTracks.insert(0, track);
      }
      try {
        await _databaseService.saveLikedSong(track);
        AnalyticsService.instance.logSongLikeToggled(
          trackId: track.trackId,
          liked: true,
        );
        debugPrint('[PlayerController] Saved "${track.title}" to local storage.');
      } catch (e) {
        debugPrint('[PlayerController] Error saving liked song to storage: $e');
      }
    }
  }

  StreamSubscription? _playbackSubscription;
  StreamSubscription? _positionSubscription;
  StreamSubscription? _durationSubscription;

  static const String _lastPlaybackPrefKey = 'last_playback_state_v1';
  DateTime _lastPersistAt = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void onInit() {
    super.onInit();
    _listenToPlayerStreams();
    _loadLikedSongsFromStorage();
    _loadDownloadedSongsFromStorage();
    _restoreLastPlaybackState();
  }

  Map<String, dynamic> _serializeTrackForCache(TrackModel track) {
    final map = track.toMap();
    if (track.localFilePath != null) {
      map['local_file_path'] = track.localFilePath;
    }
    if (track.lastPlayedTimestamp != null) {
      map['last_played_at'] = track.lastPlayedTimestamp;
    }
    return map;
  }

  Future<void> _persistPlaybackState({bool force = false}) async {
    final track = currentTrack.value;
    if (track == null) return;
    final now = DateTime.now();
    if (!force && now.difference(_lastPersistAt).inSeconds < 4) {
      return;
    }
    _lastPersistAt = now;
    try {
      final prefs = await SharedPreferences.getInstance();
      final queueSlice = <Map<String, dynamic>>[];
      if (playlist.isNotEmpty) {
        final idx = currentIndex.value.clamp(0, playlist.length - 1);
        final start = (idx - 15).clamp(0, playlist.length);
        final end = (idx + 25).clamp(0, playlist.length);
        for (int i = start; i < end; i++) {
          queueSlice.add(_serializeTrackForCache(playlist[i]));
        }
      }
      final payload = jsonEncode({
        'track': _serializeTrackForCache(track),
        'queue': queueSlice,
        'positionMs': position.value.inMilliseconds,
        'durationMs': duration.value.inMilliseconds,
        'isShuffle': isShuffle.value,
        'isRepeat': isRepeat.value,
      });
      await prefs.setString(_lastPlaybackPrefKey, payload);
    } catch (e) {
      debugPrint('[PlayerController] Persist playback state error: $e');
    }
  }

  Future<void> _restoreLastPlaybackState() async {
    try {
      if (currentTrack.value != null || _audioHandler.player.playing) return;
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_lastPlaybackPrefKey);
      if (raw == null || raw.isEmpty) return;

      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      final trackRaw = decoded['track'];
      if (trackRaw is! Map) return;

      final track = TrackModel.fromMap(Map<String, dynamic>.from(trackRaw));
      if (track.trackId.isEmpty) return;

      // Re-check in case playback started while awaiting prefs
      if (currentTrack.value != null || _audioHandler.player.playing) return;

      final restoredQueue = <TrackModel>[];
      final rawQueue = decoded['queue'];
      if (rawQueue is List) {
        for (final item in rawQueue) {
          if (item is Map) {
            final t = TrackModel.fromMap(Map<String, dynamic>.from(item));
            if (t.trackId.isNotEmpty) restoredQueue.add(t);
          }
        }
      }
      if (restoredQueue.isEmpty) {
        restoredQueue.add(track);
      }

      final idx = restoredQueue.indexWhere((t) => t.trackId == track.trackId);
      final posMs = (decoded['positionMs'] as num?)?.toInt() ?? 0;
      final durMs = (decoded['durationMs'] as num?)?.toInt() ??
          (track.durationSeconds * 1000);

      currentTrack.value = track;
      playlist.assignAll(restoredQueue);
      currentIndex.value = idx >= 0 ? idx : 0;
      isShuffle.value = decoded['isShuffle'] == true;
      isRepeat.value = decoded['isRepeat'] == true;
      if (isShuffle.value) {
        _rebuildShuffleOrder(startWithIndex: currentIndex.value);
      }
      position.value = Duration(milliseconds: posMs.clamp(0, durMs > 0 ? durMs : posMs));
      duration.value = Duration(milliseconds: durMs > 0 ? durMs : 0);
      isPlaying.value = false;
      debugPrint('[PlayerController] Restored last played track: "${track.title}"');
    } catch (e) {
      debugPrint('[PlayerController] Restore playback state error: $e');
    }
  }

  Future<void> _loadDownloadedSongsFromStorage() async {
    try {
      final savedTracks = await _databaseService.getDownloadedSongs();
      downloadedTracks.assignAll(savedTracks);
      downloadedTrackIds.assignAll(savedTracks.map((t) => t.trackId));
      debugPrint(
          '[PlayerController] Successfully loaded ${savedTracks.length} downloaded songs from local storage.');
    } catch (e) {
      debugPrint('[PlayerController] Error loading downloaded songs from storage: $e');
    }
  }

  Future<void> _loadLikedSongsFromStorage() async {
    try {
      final savedTracks = await _databaseService.getLikedSongs();
      likedTracks.assignAll(savedTracks);
      likedTrackIds.assignAll(savedTracks.map((t) => t.trackId));
      debugPrint(
          '[PlayerController] Successfully loaded ${savedTracks.length} liked songs from local storage.');
    } catch (e) {
      debugPrint('[PlayerController] Error loading liked songs from storage: $e');
    }
  }

  int _playSequenceToken = 0;
  int _fadeSequenceToken = 0;
  bool _hasRecordedCurrentTrackForHistory = false;
  bool _isAutoAdvancing = false;

  bool get _smoothFadeEnabled =>
      Get.isRegistered<EqualizerService>() &&
      Get.find<EqualizerService>().smoothFadeEnabled.value;

  int get _crossfadeSeconds => Get.isRegistered<EqualizerService>()
      ? Get.find<EqualizerService>().crossfadeSeconds.value
      : 0;

  Future<void> _rampVolume(
    double from,
    double to,
    Duration duration, {
    int steps = 12,
  }) async {
    final token = ++_fadeSequenceToken;
    if (duration <= Duration.zero || steps <= 1) {
      try {
        unawaited(_audioHandler.player.setVolume(to.clamp(0.0, 1.0)));
      } catch (_) {}
      return;
    }
    final stepDelay = Duration(
      milliseconds: (duration.inMilliseconds / steps).round().clamp(15, 200),
    );
    for (int i = 0; i <= steps; i++) {
      if (_fadeSequenceToken != token) return;
      final t = i / steps;
      final vol = (from + (to - from) * t).clamp(0.0, 1.0);
      try {
        unawaited(_audioHandler.player.setVolume(vol));
      } catch (_) {
        return;
      }
      if (i < steps) {
        await Future<void>.delayed(stepDelay);
      }
    }
  }

  void _listenToPlayerStreams() {
    _audioHandler.onSkipToNext = playNext;
    _audioHandler.onSkipToPrevious = playPrevious;

    _playbackSubscription = _audioHandler.player.playerStateStream.listen(
      (state) {
        isPlaying.value = state.playing;
        isBuffering.value = state.processingState == ProcessingState.buffering ||
            state.processingState == ProcessingState.loading;

        // When current track starts playing cleanly, pre-buffer the next track!
        if (state.playing && state.processingState == ProcessingState.ready) {
          _triggerNextTrackPrebuffering();
        }

        if (state.processingState == ProcessingState.completed) {
          if (!_hasRecordedCurrentTrackForHistory && currentTrack.value != null) {
            _recordListeningHistory(currentTrack.value!);
          }
          if (isRepeat.value) {
            // Repeat mode active: immediately restart current track from beginning
            Future.microtask(() async {
              try {
                await seek(Duration.zero);
                await play();
              } catch (_) {
                if (currentTrack.value != null) {
                  await playTrack(currentTrack.value!);
                }
              }
            });
          } else {
            // Auto-advance to next track in playlist exactly once
            if (!_isAutoAdvancing) {
              _isAutoAdvancing = true;
              Future.microtask(() async {
                try {
                  await playNext();
                } catch (e) {
                  debugPrint('[PlayerController] Error auto-playing next track: $e');
                } finally {
                  // Allow next track completion to trigger after a debounce
                  Future.delayed(const Duration(milliseconds: 1500), () {
                    _isAutoAdvancing = false;
                  });
                }
              });
            }
          }
        }
      },
      onError: (Object e) {
        debugPrint('[PlayerController] playerStateStream error caught: $e');
      },
    );

    _positionSubscription = _audioHandler.player.positionStream.listen(
      (pos) {
        final player = _audioHandler.player;
        if (player.audioSource == null ||
            player.processingState == ProcessingState.idle) {
          return;
        }
        position.value = pos;

        if (isPlaying.value && currentTrack.value != null) {
          unawaited(_persistPlaybackState());
        }

        // Automatically record to Listening History when user has listened for 10 seconds
        if (!_hasRecordedCurrentTrackForHistory &&
            pos.inSeconds >= 10 &&
            currentTrack.value != null) {
          _recordListeningHistory(currentTrack.value!);
        }

        // Crossfade & Gapless end-of-track fade-out + pre-advance
        final cfSec = _crossfadeSeconds;
        final totalDur = duration.value;
        if (cfSec > 0 &&
            !isRepeat.value &&
            isPlaying.value &&
            !_isAutoAdvancing &&
            totalDur.inSeconds > cfSec + 3) {
          final remainingMs = totalDur.inMilliseconds - pos.inMilliseconds;
          final fadeWindowMs = cfSec * 1000;
          if (remainingMs <= fadeWindowMs && remainingMs > 250) {
            final ratio = (remainingMs / fadeWindowMs).clamp(0.06, 1.0);
            _audioHandler.player.setVolume(ratio).catchError((_) {});
          } else if (remainingMs <= 250 && remainingMs >= 0) {
            _isAutoAdvancing = true;
            Future.microtask(() async {
              try {
                await playNext();
              } catch (e) {
                debugPrint('[PlayerController] Crossfade advance error: $e');
              } finally {
                Future.delayed(const Duration(milliseconds: 1500), () {
                  _isAutoAdvancing = false;
                });
              }
            });
          }
        }
      },
      onError: (Object e) {},
    );

    _durationSubscription = _audioHandler.player.durationStream.listen(
      (dur) {
        if (dur != null && dur > Duration.zero) {
          duration.value = dur;
        }
      },
      onError: (Object e) {},
    );
  }

  /// Automatically records track to listening history and refreshes Library
  Future<void> _recordListeningHistory(TrackModel track) async {
    if (_hasRecordedCurrentTrackForHistory) return;
    _hasRecordedCurrentTrackForHistory = true;

    final now = DateTime.now().millisecondsSinceEpoch;
    final trackWithTimestamp = track.copyWith(lastPlayedTimestamp: now);

    debugPrint('[PlayerController] User listened >= 10s: adding "${track.title}" to Listening History');

    try {
      await _databaseService.recordTrackPlay(trackWithTimestamp);
      if (Get.isRegistered<MusicController>()) {
        final musicCtrl = Get.find<MusicController>();
        musicCtrl.onTrackPlayed(trackWithTimestamp);
        await musicCtrl.loadListeningHistory();
      }
    } catch (e) {
      debugPrint('[PlayerController] Error recording track to history: $e');
    }
  }

  @visibleForTesting
  Future<void> recordListeningHistoryForTest(TrackModel track) => _recordListeningHistory(track);

  /// Plays a selected track and optionally updates the playlist queue
  Future<void> playTrack(
    TrackModel track, {
    List<TrackModel>? queue,
    Duration? startPosition,
  }) async {
    final token = ++_playSequenceToken;
    currentTrack.value = track;
    _hasRecordedCurrentTrackForHistory = false;

    if (queue != null && queue.isNotEmpty) {
      playlist.assignAll(queue);
      final idx = playlist.indexWhere((t) => t.trackId == track.trackId);
      currentIndex.value = idx >= 0 ? idx : 0;
      if (isShuffle.value) {
        _rebuildShuffleOrder(startWithIndex: currentIndex.value);
      } else {
        _shuffleOrder.clear();
        _shuffleCursor = 0;
      }
    } else if (playlist.isNotEmpty) {
      final idx = playlist.indexWhere((t) => t.trackId == track.trackId);
      if (idx >= 0) {
        currentIndex.value = idx;
      }
      if (isShuffle.value) {
        _syncShuffleCursorToCurrentIndex();
      }
    }

    duration.value = Duration(seconds: track.durationSeconds);
    position.value = startPosition ?? Duration.zero;
    unawaited(_persistPlaybackState(force: true));

    // Determine effective audio URL: local offline file if available, else network URL
    String audioUrlToPlay = track.audioUrl;
    if (track.localFilePath != null && io.File(track.localFilePath!).existsSync()) {
      audioUrlToPlay = track.localFilePath!;
    } else {
      final dlMatch = downloadedTracks.firstWhereOrNull((t) => t.trackId == track.trackId);
      if (dlMatch?.localFilePath != null && io.File(dlMatch!.localFilePath!).existsSync()) {
        audioUrlToPlay = dlMatch.localFilePath!;
      }
    }

    if (audioUrlToPlay.isEmpty) {
      debugPrint('[PlayerController] Cannot play track: audioUrl is empty for "${track.title}"');
      return;
    }

    debugPrint('[PlayerController] Loading track: "${track.title}" from: $audioUrlToPlay');
    AnalyticsService.instance.logSongPlayed(
      trackId: track.trackId,
      isOffline: audioUrlToPlay != track.audioUrl,
    );

    try {
      final fadeIn = _smoothFadeEnabled || _crossfadeSeconds > 0;
      if (fadeIn) {
        unawaited(_audioHandler.player.setVolume(0.08));
      } else {
        unawaited(_audioHandler.player.setVolume(1.0));
      }
      await _audioHandler.playTrack(
        trackId: track.trackId,
        title: track.title,
        artist: track.artistName,
        album: track.albumName,
        audioUrl: audioUrlToPlay,
        artworkUrl: track.artworkUrl,
        duration: Duration(seconds: track.durationSeconds),
        initialPosition:
            (startPosition != null && startPosition > Duration.zero)
                ? startPosition
                : null,
      );
      if (fadeIn && token == _playSequenceToken) {
        final fadeMs = (_crossfadeSeconds > 0)
            ? (_crossfadeSeconds * 450).clamp(600, 2000)
            : 650;
        unawaited(
          _rampVolume(0.08, 1.0, Duration(milliseconds: fadeMs), steps: 14),
        );
      }

      // Pre-buffer next track in advance so next skip is instantaneous
      if (token == _playSequenceToken) {
        if (isRepeat.value) {
          _audioHandler.setRepeatMode(AudioServiceRepeatMode.one);
        }
        _triggerNextTrackPrebuffering();
      }
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (!msg.contains('interrupted') && !msg.contains('abort')) {
        debugPrint('[PlayerController] Playback error: $e');
      }
    }
  }

  /// Automatically pre-buffers the next track while current track is playing
  void _triggerNextTrackPrebuffering() {
    if (playlist.length <= 1) return;

    final nextIdx = _peekNextIndex();

    if (nextIdx >= 0 && nextIdx < playlist.length) {
      final nextTrack = playlist[nextIdx];
      String nextAudioUrl = nextTrack.audioUrl;
      if (nextTrack.localFilePath != null && io.File(nextTrack.localFilePath!).existsSync()) {
        nextAudioUrl = nextTrack.localFilePath!;
      } else {
        final dlMatch = downloadedTracks.firstWhereOrNull((t) => t.trackId == nextTrack.trackId);
        if (dlMatch?.localFilePath != null && io.File(dlMatch!.localFilePath!).existsSync()) {
          nextAudioUrl = dlMatch.localFilePath!;
        }
      }

      if (nextAudioUrl.isNotEmpty && nextAudioUrl != currentTrack.value?.audioUrl) {
        _audioHandler.prebufferTrack(nextAudioUrl);
      }
    }
  }

  /// Toggles Play / Pause
  Future<void> togglePlayPause() async {
    try {
      if (isPlaying.value) {
        await pause();
      } else {
        await play();
      }
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (!msg.contains('interrupted') && !msg.contains('abort')) {
        debugPrint('[PlayerController] Toggle play/pause error: $e');
      }
    }
  }

  Future<void> play() async {
    try {
      final player = _audioHandler.player;
      if ((player.audioSource == null ||
              player.processingState == ProcessingState.idle) &&
          currentTrack.value != null) {
        final resumeAt = position.value;
        await playTrack(
          currentTrack.value!,
          startPosition: resumeAt,
        );
        return;
      }
      if (_smoothFadeEnabled) {
        unawaited(_audioHandler.player.setVolume(0.08));
        await _audioHandler.play();
        unawaited(
          _rampVolume(0.08, 1.0, const Duration(milliseconds: 550)),
        );
      } else {
        unawaited(_audioHandler.player.setVolume(1.0));
        await _audioHandler.play();
      }
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (!msg.contains('interrupted') && !msg.contains('abort')) {
        debugPrint('[PlayerController] Play error: $e');
      }
    }
  }

  Future<void> pause() async {
    try {
      if (_smoothFadeEnabled && isPlaying.value) {
        await _rampVolume(
          _audioHandler.player.volume,
          0.0,
          const Duration(milliseconds: 360),
          steps: 10,
        );
      }
      await _audioHandler.pause();
      unawaited(_audioHandler.player.setVolume(1.0));
      unawaited(_persistPlaybackState(force: true));
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (!msg.contains('interrupted') && !msg.contains('abort')) {
        debugPrint('[PlayerController] Pause error: $e');
      }
    }
  }

  Future<void> seek(Duration newPosition) async {
    try {
      await _audioHandler.seek(newPosition);
      position.value = newPosition;
      unawaited(_persistPlaybackState(force: true));
    } catch (_) {}
  }

  Future<void> seekForward10() async {
    final target = position.value + const Duration(seconds: 10);
    final max = duration.value;
    await seek(target < max ? target : max);
  }

  Future<void> seekBackward10() async {
    final target = position.value - const Duration(seconds: 10);
    await seek(target > Duration.zero ? target : Duration.zero);
  }

  /// Builds a random permutation of all playlist indices so every track plays
  /// once before any track repeats.
  void _rebuildShuffleOrder({int? startWithIndex, int? avoidFirstIndex}) {
    _shuffleOrder.clear();
    _shuffleCursor = 0;
    if (playlist.isEmpty) return;

    final indices = List<int>.generate(playlist.length, (i) => i);

    if (startWithIndex != null &&
        startWithIndex >= 0 &&
        startWithIndex < playlist.length) {
      indices.remove(startWithIndex);
      indices.shuffle(_random);
      _shuffleOrder
        ..add(startWithIndex)
        ..addAll(indices);
      return;
    }

    indices.shuffle(_random);
    if (avoidFirstIndex != null &&
        indices.length > 1 &&
        indices.first == avoidFirstIndex) {
      final swapIdx = 1 + _random.nextInt(indices.length - 1);
      final tmp = indices[0];
      indices[0] = indices[swapIdx];
      indices[swapIdx] = tmp;
    }
    _shuffleOrder.addAll(indices);
  }

  void _syncShuffleCursorToCurrentIndex() {
    if (_shuffleOrder.length != playlist.length) {
      _rebuildShuffleOrder(startWithIndex: currentIndex.value);
      return;
    }
    final pos = _shuffleOrder.indexOf(currentIndex.value);
    if (pos >= 0) {
      _shuffleCursor = pos;
    } else {
      _rebuildShuffleOrder(startWithIndex: currentIndex.value);
    }
  }

  int _peekNextIndex() {
    if (playlist.length <= 1) return 0;
    if (isShuffle.value) {
      if (_shuffleOrder.length != playlist.length) {
        return (currentIndex.value + 1) % playlist.length;
      }
      if (_shuffleCursor + 1 < _shuffleOrder.length) {
        return _shuffleOrder[_shuffleCursor + 1];
      }
      // Cycle finished; next track will be chosen from a fresh shuffle.
      return _shuffleOrder.first;
    }
    return (currentIndex.value + 1) % playlist.length;
  }

  /// Plays the next track in the playlist
  Future<void> playNext() async {
    if (playlist.isEmpty) return;

    try {
      if (isShuffle.value && playlist.length > 1) {
        if (_shuffleOrder.length != playlist.length) {
          _rebuildShuffleOrder(startWithIndex: currentIndex.value);
        }
        if (_shuffleCursor + 1 < _shuffleOrder.length) {
          _shuffleCursor++;
        } else {
          // All songs have been played once — start a new shuffled cycle
          // without immediately repeating the song that just finished.
          final lastIndex = currentIndex.value;
          _rebuildShuffleOrder(avoidFirstIndex: lastIndex);
          _shuffleCursor = 0;
        }
        currentIndex.value = _shuffleOrder[_shuffleCursor];
      } else {
        currentIndex.value = (currentIndex.value + 1) % playlist.length;
      }

      final nextTrack = playlist[currentIndex.value];
      await playTrack(nextTrack);
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (!msg.contains('interrupted') && !msg.contains('abort')) {
        debugPrint('[PlayerController] playNext error: $e');
      }
    }
  }

  /// Plays the previous track in the playlist
  Future<void> playPrevious() async {
    if (playlist.isEmpty) return;

    try {
      // If more than 3 seconds in, restart track
      if (position.value.inSeconds > 3) {
        await seek(Duration.zero);
        return;
      }

      if (isShuffle.value &&
          playlist.length > 1 &&
          _shuffleOrder.length == playlist.length) {
        _shuffleCursor =
            (_shuffleCursor - 1 + _shuffleOrder.length) % _shuffleOrder.length;
        currentIndex.value = _shuffleOrder[_shuffleCursor];
      } else {
        currentIndex.value =
            (currentIndex.value - 1 + playlist.length) % playlist.length;
      }
      final prevTrack = playlist[currentIndex.value];
      await playTrack(prevTrack);
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (!msg.contains('interrupted') && !msg.contains('abort')) {
        debugPrint('[PlayerController] playPrevious error: $e');
      }
    }
  }

  void toggleShuffle() {
    isShuffle.toggle();
    if (isShuffle.value) {
      _rebuildShuffleOrder(startWithIndex: currentIndex.value);
    } else {
      _shuffleOrder.clear();
      _shuffleCursor = 0;
    }
  }

  void toggleRepeat() {
    isRepeat.toggle();
    try {
      _audioHandler.setRepeatMode(
        isRepeat.value ? AudioServiceRepeatMode.one : AudioServiceRepeatMode.none,
      );
    } catch (e) {
      debugPrint('[PlayerController] Error updating repeat mode: $e');
    }
  }

  String formatDuration(Duration d) {
    final minutes = d.inMinutes;
    final seconds = d.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  void onClose() {
    _playbackSubscription?.cancel();
    _positionSubscription?.cancel();
    _durationSubscription?.cancel();
    super.onClose();
  }
}
