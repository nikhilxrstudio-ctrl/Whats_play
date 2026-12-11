import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/track_model.dart';
import 'saavn_service.dart';

class MoodPlaylistResult {
  final String playlistName;
  final String moodLabel;
  final String summary;
  final List<TrackModel> tracks;
  final String? errorMessage;

  const MoodPlaylistResult.success({
    required this.playlistName,
    required this.moodLabel,
    required this.summary,
    required this.tracks,
  }) : errorMessage = null;

  const MoodPlaylistResult.error(String this.errorMessage)
      : playlistName = '',
        moodLabel = '',
        summary = '',
        tracks = const [];

  bool get isSuccess => errorMessage == null && tracks.isNotEmpty;
}

/// Calls the WhatsPlay Cloudflare Worker proxy so GEMINI_API_KEY never lives
/// inside the Flutter app or APK, then resolves every suggested track to
/// playable audio.
class MoodPlaylistService {
  MoodPlaylistService._();

  /// Override at build time with:
  ///   `--dart-define=MOOD_WORKER_URL=https://whatsplay-mood-ai.<subdomain>.workers.dev`
  static const String _envWorkerUrl = String.fromEnvironment(
    'MOOD_WORKER_URL',
    defaultValue: '',
  );

  /// Paste your deployed Cloudflare Worker URL here after deploying
  /// `cloudflare-worker/src/index.js`.
  static const String _defaultWorkerUrl =
      'https://whatsplay-mood-ai.nikhilxrstudio.workers.dev';

  static String get _workerUrl =>
      _envWorkerUrl.isNotEmpty ? _envWorkerUrl : _defaultWorkerUrl;

  static final SaavnService _saavnService = SaavnService();

  static String currentTimeContext() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) return 'Morning';
    if (hour >= 12 && hour < 17) return 'Afternoon';
    if (hour >= 17 && hour < 21) return 'Evening';
    return 'Late Night';
  }

  static Future<MoodPlaylistResult> generateMoodPlaylist({
    required String moodInput,
    required List<String> preferredGenres,
    String? userName,
    int trackCount = 6,
  }) async {
    final cleanMood = moodInput.trim();
    if (cleanMood.isEmpty) {
      return const MoodPlaylistResult.error(
        'Please pick a mood or tell us how you feel.',
      );
    }

    if (_workerUrl.contains('YOUR-SUBDOMAIN')) {
      return const MoodPlaylistResult.error(
        'Mood AI Worker URL is not configured yet. Deploy cloudflare-worker and set MOOD_WORKER_URL.',
      );
    }

    final timeOfDay = currentTimeContext();
    Map<String, dynamic>? parsed;

    try {
      final response = await http
          .post(
            Uri.parse(_workerUrl),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'moodInput': cleanMood,
              'preferredGenres': preferredGenres,
              'userName': userName ?? '',
              'timeOfDay': timeOfDay,
              'trackCount': trackCount,
            }),
          )
          .timeout(const Duration(seconds: 25));

      debugPrint(
        '[MoodPlaylistService] Worker HTTP ${response.statusCode}',
      );

      if (response.statusCode != 200) {
        return const MoodPlaylistResult.error(
          'Could not generate mood songs right now. Please try again.',
        );
      }

      parsed = jsonDecode(response.body) as Map<String, dynamic>;
    } on SocketException {
      return const MoodPlaylistResult.error(
        'No internet connection. Please connect to get mood suggestions.',
      );
    } catch (e) {
      debugPrint('[MoodPlaylistService] Worker error: $e');
      return const MoodPlaylistResult.error(
        'Could not generate mood songs right now. Please try again.',
      );
    }

    final playlistName = (parsed['playlistName'] ?? '$timeOfDay $cleanMood')
        .toString()
        .trim();
    final summary = (parsed['summary'] ?? 'Curated for your $cleanMood mood.')
        .toString()
        .trim();
    final rawSongs = (parsed['songs'] as List<dynamic>?) ?? [];

    // Resolve each AI suggestion to a real playable TrackModel
    final resolved = <TrackModel>[];
    final seenIds = <String>{};
    await Future.wait(
      rawSongs.map((item) async {
        if (item is! Map) return;
        final title = (item['title'] ?? '').toString().trim();
        final artist = (item['artist'] ?? '').toString().trim();
        if (title.isEmpty) return;
        try {
          final matches = await _saavnService.searchTracks(
            query: '$title $artist'.trim(),
            limit: 2,
          );
          if (matches.isNotEmpty) {
            final track = matches.first;
            if (seenIds.add(track.trackId)) {
              resolved.add(track);
            }
          }
        } catch (e) {
          debugPrint('[MoodPlaylistService] Track resolve error ($title): $e');
        }
      }),
    );

    if (resolved.isEmpty) {
      return const MoodPlaylistResult.error(
        'Found ideas, but could not load playable tracks right now. Please try again.',
      );
    }

    return MoodPlaylistResult.success(
      playlistName:
          playlistName.isNotEmpty ? playlistName : '$timeOfDay $cleanMood',
      moodLabel: cleanMood,
      summary: summary,
      tracks: resolved,
    );
  }
}
