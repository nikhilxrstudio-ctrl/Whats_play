import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/secrets/api_secrets_vault.dart';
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

/// Uses Gemini AI (with automatic model fallback) to curate mood-based
/// playlists personalized by the user's profile genres & time of day,
/// then resolves every track to playable JioSaavn audio.
class MoodPlaylistService {
  MoodPlaylistService._();

  static const String _envGeminiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
    defaultValue: '',
  );

  static String get _apiKey =>
      _envGeminiKey.isNotEmpty ? _envGeminiKey : ApiSecretsVault.geminiApiKey;

  static const List<String> _models = [
    'gemini-3.5-flash-lite',
    'gemini-flash-lite-latest',
    'gemini-3.8-flash',
  ];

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

    final timeOfDay = currentTimeContext();
    final genresText = preferredGenres
        .where((g) => g.trim().isNotEmpty && g != 'All')
        .join(', ');
    final effectiveGenres =
        genresText.isNotEmpty ? genresText : 'Bollywood, Punjabi, Hindi, Pop';

    final prompt = '''
You are a music curator for the WhatsPlay app.
User: ${userName != null && userName.trim().isNotEmpty ? userName.trim() : 'Listener'}
Time of day: $timeOfDay
User mood / feeling: "$cleanMood"
User's favorite genres: $effectiveGenres

Suggest exactly $trackCount real, popular songs (mostly Indian / matching the user's favorite genres and mood) available on JioSaavn.
Also invent a short catchy playlist name matching the mood and time of day (max 4 words).

Respond with ONLY valid JSON (no markdown fences, no extra text):
{
  "playlistName": "Morning Calm Vibes",
  "summary": "One short line describing this vibe.",
  "songs": [
    {"title": "Song Title", "artist": "Primary Artist"}
  ]
}
''';

    Map<String, dynamic>? parsed;
    String? lastError;

    for (final model in _models) {
      try {
        final uri = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$_apiKey',
        );
        final response = await http
            .post(
              uri,
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({
                'contents': [
                  {
                    'parts': [
                      {'text': prompt},
                    ],
                  },
                ],
                'generationConfig': {
                  'temperature': 0.7,
                  'maxOutputTokens': 512,
                },
              }),
            )
            .timeout(const Duration(seconds: 20));

        debugPrint(
          '[MoodPlaylistService] $model HTTP ${response.statusCode}',
        );

        if (response.statusCode != 200) {
          lastError = 'Gemini HTTP ${response.statusCode}';
          continue;
        }

        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final candidates = data['candidates'] as List<dynamic>?;
        if (candidates == null || candidates.isEmpty) {
          lastError = 'Empty response from Gemini';
          continue;
        }
        final parts =
            (candidates.first['content']?['parts'] as List<dynamic>?) ?? [];
        final rawText = parts
            .map((p) => (p['text'] ?? '').toString())
            .join()
            .trim();
        final jsonText = _extractJsonObject(rawText);
        if (jsonText == null) {
          lastError = 'Invalid JSON format from Gemini';
          continue;
        }
        parsed = jsonDecode(jsonText) as Map<String, dynamic>;
        break;
      } on SocketException {
        return const MoodPlaylistResult.error(
          'No internet connection. Please connect to get mood suggestions.',
        );
      } catch (e) {
        debugPrint('[MoodPlaylistService] $model error: $e');
        lastError = e.toString();
      }
    }

    if (parsed == null) {
      debugPrint('[MoodPlaylistService] All models failed: $lastError');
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

    // Resolve each Gemini suggestion to a real playable JioSaavn TrackModel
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
          debugPrint('[MoodPlaylistService] JioSaavn resolve error ($title): $e');
        }
      }),
    );

    if (resolved.isEmpty) {
      return const MoodPlaylistResult.error(
        'Found ideas, but could not load playable tracks right now. Please try again.',
      );
    }

    return MoodPlaylistResult.success(
      playlistName: playlistName.isNotEmpty ? playlistName : '$timeOfDay $cleanMood',
      moodLabel: cleanMood,
      summary: summary,
      tracks: resolved,
    );
  }

  static String? _extractJsonObject(String text) {
    final cleaned = text
        .replaceAll(RegExp(r'^```(?:json)?\s*', multiLine: true), '')
        .replaceAll(RegExp(r'\s*```$', multiLine: true), '')
        .trim();
    final start = cleaned.indexOf('{');
    final end = cleaned.lastIndexOf('}');
    if (start == -1 || end == -1 || end <= start) return null;
    return cleaned.substring(start, end + 1);
  }
}
