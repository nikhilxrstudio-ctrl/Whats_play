import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/track_model.dart';
import 'recognition/shazam_client.dart';
import 'recognition/shazam_signature_generator.dart';
import 'saavn_service.dart';

enum MicPermissionStatus {
  granted,
  denied,
  permanentlyDenied,
}

class RecognizedSong {
  final String title;
  final String artist;
  final String album;
  final String? artworkUrl;
  final String? heardText;
  final TrackModel? track;
  final List<TrackModel> alternatives;

  const RecognizedSong({
    required this.title,
    required this.artist,
    this.album = '',
    this.artworkUrl,
    this.heardText,
    this.track,
    this.alternatives = const [],
  });
}

class SongRecognitionResult {
  final RecognizedSong? song;
  final String? errorMessage;

  const SongRecognitionResult.match(RecognizedSong this.song)
      : errorMessage = null;

  const SongRecognitionResult.error(String this.errorMessage) : song = null;

  bool get hasMatch => song != null;
}

/// 100% free, zero-API-key Shazam-compatible audio fingerprinting service
/// powered by pure-Dart FFT signature generation + JioSaavn instant playback.
class SongRecognitionService {
  SongRecognitionService._();

  static const MethodChannel _channel =
      MethodChannel('com.whatsplay.music.app/device_actions');

  static final SaavnService _saavnService = SaavnService();
  static void Function(String text)? onPartialText;
  static void Function(double level)? onRmsLevel;

  static Future<MicPermissionStatus> checkMicPermission() async {
    if (kIsWeb || !Platform.isAndroid) {
      return MicPermissionStatus.granted;
    }
    try {
      final raw = await _channel.invokeMethod<String>('checkMicPermission');
      return _parseStatus(raw);
    } on MissingPluginException {
      return MicPermissionStatus.denied;
    } catch (e) {
      debugPrint('[SongRecognitionService] checkMicPermission error: $e');
      return MicPermissionStatus.denied;
    }
  }

  static Future<MicPermissionStatus> requestMicPermission() async {
    if (kIsWeb || !Platform.isAndroid) {
      return MicPermissionStatus.granted;
    }
    try {
      final raw = await _channel.invokeMethod<String>('requestMicPermission');
      return _parseStatus(raw);
    } catch (e) {
      debugPrint('[SongRecognitionService] requestMicPermission error: $e');
      return MicPermissionStatus.denied;
    }
  }

  static Future<bool> openAppSettings() async {
    if (kIsWeb || !Platform.isAndroid) {
      return false;
    }
    try {
      final opened = await _channel.invokeMethod<bool>('openAppSettings');
      return opened ?? false;
    } catch (e) {
      debugPrint('[SongRecognitionService] openAppSettings error: $e');
      return false;
    }
  }

  static Future<void> cancelListening() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('cancelPcmRecording');
    } catch (_) {}
    try {
      await _channel.invokeMethod<bool>('cancelSpeechListening');
    } catch (_) {}
  }

  static Uint8List _normalizePcm(Uint8List raw) {
    final byteData = ByteData.sublistView(raw);
    final sampleCount = raw.length ~/ 2;
    int maxAbs = 0;
    double sumSq = 0;
    for (int i = 0; i < sampleCount; i++) {
      final s = byteData.getInt16(i * 2, Endian.little);
      final a = s.abs();
      if (a > maxAbs) maxAbs = a;
      sumSq += s * s;
    }
    final avgRms = sampleCount > 0 ? (sumSq / sampleCount) : 0.0;
    debugPrint(
      '[SongRecognitionService] Audio stats: samples=$sampleCount peak=$maxAbs rmsSq=${avgRms.toStringAsFixed(1)}',
    );
    if (maxAbs < 150 || maxAbs > 24000) {
      return raw;
    }
    final gain = (24000.0 / maxAbs).clamp(1.0, 12.0);
    if (gain <= 1.15) return raw;
    debugPrint(
      '[SongRecognitionService] Boosting quiet audio by ${gain.toStringAsFixed(2)}x',
    );
    final out = Uint8List(sampleCount * 2);
    final outData = ByteData.sublistView(out);
    for (int i = 0; i < sampleCount; i++) {
      final s = byteData.getInt16(i * 2, Endian.little);
      final boosted = (s * gain).round().clamp(-32768, 32767);
      outData.setInt16(i * 2, boosted, Endian.little);
    }
    return out;
  }

  /// Records raw 16kHz mono 16-bit PCM audio from the Android mic, generates a
  /// Shazam-compatible fingerprint in pure Dart, and matches the playing song.
  static Future<SongRecognitionResult> identifyPlayingMusic({
    int durationMs = 8000,
  }) async {
    if (kIsWeb || !Platform.isAndroid) {
      return const SongRecognitionResult.error(
        'Ambient music recognition is available on Android devices.',
      );
    }

    try {
      debugPrint(
        '[SongRecognitionService] Recording ${durationMs}ms PCM snippet (16kHz mono)...',
      );
      final pcmBytes = await _channel.invokeMethod<Uint8List>(
        'recordPcmSnippet',
        {'durationMs': durationMs},
      );

      if (pcmBytes == null || pcmBytes.length < 32000) {
        return const SongRecognitionResult.error(
          'Could not capture enough audio. Hold closer to the speaker and try again.',
        );
      }

      debugPrint(
        '[SongRecognitionService] Captured ${pcmBytes.length} PCM bytes; normalizing & generating fingerprint...',
      );
      final normalized = _normalizePcm(pcmBytes);
      final signature = VibraSignature.fromI16(normalized);
      final actualDurationMs = ((normalized.length / 2) / 16000 * 1000).round();

      debugPrint(
        '[SongRecognitionService] Querying Shazam discovery (duration=${actualDurationMs}ms, sigLen=${signature.length})...',
      );
      RecognitionResult? match;
      try {
        match = await ShazamClient.recognize(signature, actualDurationMs);
      } catch (firstErr) {
        // Retry with the cleaner final ~5 seconds (skips initial mic pop/fade-in)
        final tailSamples = 5 * 16000;
        final tailBytes = tailSamples * 2;
        if (normalized.length > tailBytes + 8000) {
          final tail = Uint8List.sublistView(
            normalized,
            normalized.length - tailBytes,
          );
          final tailSig = VibraSignature.fromI16(tail);
          debugPrint(
            '[SongRecognitionService] First pass missed; retrying with last 5s (sigLen=${tailSig.length})...',
          );
          match = await ShazamClient.recognize(tailSig, 5000);
        } else {
          rethrow;
        }
      }

      debugPrint(
        '[SongRecognitionService] Shazam MATCH: "${match.title}" by "${match.artist}"',
      );

      // Look up the matched song on JioSaavn so "Play Now" plays immediately.
      TrackModel? playableTrack;
      List<TrackModel> alternatives = const [];
      try {
        final saavnTracks = await _saavnService.searchTracks(
          query: '${match.title} ${match.artist}'.trim(),
          limit: 4,
        );
        if (saavnTracks.isNotEmpty) {
          playableTrack = saavnTracks.first;
          alternatives = saavnTracks.length > 1
              ? saavnTracks.sublist(1, saavnTracks.length.clamp(1, 3))
              : const [];
        }
      } catch (e) {
        debugPrint('[SongRecognitionService] JioSaavn lookup error: $e');
      }

      return SongRecognitionResult.match(
        RecognizedSong(
          title: match.title,
          artist: match.artist,
          album: playableTrack?.albumName ?? '',
          artworkUrl: match.coverArtHqUrl ??
              match.coverArtUrl ??
              playableTrack?.artworkUrl,
          track: playableTrack,
          alternatives: alternatives,
        ),
      );
    } on PlatformException catch (e) {
      debugPrint(
        '[SongRecognitionService] PCM capture error (${e.code}): ${e.message}',
      );
      if (e.code == 'CANCELLED') {
        return const SongRecognitionResult.error('Listening cancelled.');
      }
      return SongRecognitionResult.error(
        e.message ?? 'Could not record audio from microphone.',
      );
    } on SocketException {
      return const SongRecognitionResult.error(
        'No internet connection. Please connect to identify playing music.',
      );
    } catch (e) {
      debugPrint('[SongRecognitionService] Recognition error: $e');
      final msg = e.toString().toLowerCase();
      if (msg.contains('no match')) {
        return const SongRecognitionResult.error(
          'No matching song found. Try holding your phone closer to the speaker for 6 seconds.',
        );
      }
      return const SongRecognitionResult.error(
        'Could not match the audio right now. Please try again.',
      );
    }
  }

  /// Opens Android's full Google Voice Search dialog as a fallback option.
  static Future<List<String>> listenViaSystemDialog({
    String languageCode = 'en-IN',
  }) async {
    if (kIsWeb || !Platform.isAndroid) {
      throw PlatformException(
        code: 'UNSUPPORTED',
        message: 'Voice listening is available on Android devices.',
      );
    }
    final raw = await _channel.invokeMethod<String>(
      'listenViaSystemDialog',
      {'languageCode': languageCode},
    );
    final candidates = (raw ?? '')
        .split('|||')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (candidates.isEmpty) {
      throw PlatformException(
        code: 'NO_MATCH',
        message: 'No lyrics or song name heard. Please try again.',
      );
    }
    return candidates;
  }

  static Future<SongRecognitionResult> searchJioSaavnCandidates(
    List<String> candidates,
  ) async {
    for (final c in candidates) {
      final res = await searchJioSaavn(c);
      if (res.hasMatch) return res;
    }
    final fallback = candidates.isNotEmpty ? candidates.first : '';
    return SongRecognitionResult.error(
      fallback.isNotEmpty
          ? 'No song found on JioSaavn for "$fallback".'
          : 'Could not hear any song name or lyrics.',
    );
  }

  static Future<SongRecognitionResult> searchJioSaavn(String query) async {
    final clean = query.trim();
    if (clean.isEmpty) {
      return const SongRecognitionResult.error(
        'Please enter a song name or lyrics.',
      );
    }
    try {
      final tracks = await _saavnService.searchTracks(query: clean, limit: 5);
      if (tracks.isEmpty) {
        return SongRecognitionResult.error(
          'No song found on JioSaavn for "$clean".',
        );
      }
      final top = tracks.first;
      final alternatives = tracks.length > 1
          ? tracks.sublist(1, tracks.length.clamp(1, 3))
          : <TrackModel>[];
      return SongRecognitionResult.match(
        RecognizedSong(
          title: top.title,
          artist: top.artistName,
          album: top.albumName,
          artworkUrl: top.artworkUrl,
          heardText: clean,
          track: top,
          alternatives: alternatives,
        ),
      );
    } on SocketException {
      return const SongRecognitionResult.error(
        'No internet connection. Please connect to search JioSaavn.',
      );
    } catch (e) {
      debugPrint('[SongRecognitionService] JioSaavn search error: $e');
      return const SongRecognitionResult.error(
        'Could not search JioSaavn right now. Please try again.',
      );
    }
  }

  static MicPermissionStatus _parseStatus(String? raw) {
    switch (raw) {
      case 'granted':
        return MicPermissionStatus.granted;
      case 'permanentlyDenied':
        return MicPermissionStatus.permanentlyDenied;
      default:
        return MicPermissionStatus.denied;
    }
  }
}
