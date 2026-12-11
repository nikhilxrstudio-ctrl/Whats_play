import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:math';
import 'package:http/http.dart' as http;

String _generateUuidV4() {
  final rnd = Random.secure();
  final bytes = List<int>.generate(16, (_) => rnd.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  String h(int b) => b.toRadixString(16).padLeft(2, '0');
  return '${h(bytes[0])}${h(bytes[1])}${h(bytes[2])}${h(bytes[3])}-'
      '${h(bytes[4])}${h(bytes[5])}-'
      '${h(bytes[6])}${h(bytes[7])}-'
      '${h(bytes[8])}${h(bytes[9])}-'
      '${h(bytes[10])}${h(bytes[11])}${h(bytes[12])}${h(bytes[13])}${h(bytes[14])}${h(bytes[15])}';
}

class MuzoArtist {
  final String name;
  final String id;

  MuzoArtist({required this.name, required this.id});

  Map<String, dynamic> toJson() => {'name': name, 'id': id};
}

class MuzoAlbum {
  final String name;
  final String id;

  MuzoAlbum({required this.name, required this.id});

  Map<String, dynamic> toJson() => {'name': name, 'id': id};
}

class MuzoThumbnail {
  final String url;
  final int width;
  final int height;

  MuzoThumbnail({required this.url, required this.width, required this.height});

  Map<String, dynamic> toJson() => {'url': url, 'width': width, 'height': height};
}

class RecognitionResult {
  final String trackId;
  final String title;
  final String artist;
  final String? coverArtUrl;
  final String? coverArtHqUrl;

  // Muzo Enrichment Metadata
  final String? videoId;
  final String? playlistId;
  final String? duration;
  final int? durationSeconds;
  final bool? isExplicit;
  final List<MuzoArtist>? muzoArtists;
  final MuzoAlbum? muzoAlbum;
  final List<MuzoThumbnail>? muzoThumbnails;

  RecognitionResult({
    required this.trackId,
    required this.title,
    required this.artist,
    this.coverArtUrl,
    this.coverArtHqUrl,
    this.videoId,
    this.playlistId,
    this.duration,
    this.durationSeconds,
    this.isExplicit,
    this.muzoArtists,
    this.muzoAlbum,
    this.muzoThumbnails,
  });

  factory RecognitionResult.fromJson(Map<String, dynamic> json) {
    developer.log("Parsing RecognitionResult from JSON", name: "ShazamClient");
    final track = json['track'] as Map<String, dynamic>?;
    if (track == null) {
      developer.log("No 'track' object in JSON. No match.", name: "ShazamClient");
      throw Exception("No match found");
    }

    final trackId = track['key']?.toString() ?? '';
    final title = track['title']?.toString() ?? 'Unknown Title';
    final artist = track['subtitle']?.toString() ?? 'Unknown Artist';
    
    final images = track['images'] as Map<String, dynamic>?;
    final coverArtUrl = images?['coverart']?.toString();
    final coverArtHqUrl = images?['coverarthq']?.toString();

    developer.log("Parsed Track: $title by $artist (ID: $trackId)", name: "ShazamClient");
    return RecognitionResult(
      trackId: trackId,
      title: title,
      artist: artist,
      coverArtUrl: coverArtUrl,
      coverArtHqUrl: coverArtHqUrl,
    );
  }
}

enum RecognitionStatusState {
  ready,
  listening,
  processing,
  success,
  noMatch,
  error
}

class RecognitionStatus {
  final RecognitionStatusState state;
  final RecognitionResult? result;
  final String? message;

  RecognitionStatus({
    required this.state,
    this.result,
    this.message,
  });

  factory RecognitionStatus.ready() => RecognitionStatus(state: RecognitionStatusState.ready);
  factory RecognitionStatus.listening() => RecognitionStatus(state: RecognitionStatusState.listening);
  factory RecognitionStatus.processing() => RecognitionStatus(state: RecognitionStatusState.processing);
  factory RecognitionStatus.success(RecognitionResult result) => RecognitionStatus(state: RecognitionStatusState.success, result: result);
  factory RecognitionStatus.noMatch(String message) => RecognitionStatus(state: RecognitionStatusState.noMatch, message: message);
  factory RecognitionStatus.error(String message) => RecognitionStatus(state: RecognitionStatusState.error, message: message);
}

class ShazamClient {
  static const String _baseUrl = "https://amp.shazam.com/discovery/v5/en-IN/IN/android/-/tag";

  static Future<RecognitionResult> recognize(String signature, int sampleDurationMs) async {
    final uuid = _generateUuidV4();
    final sessionUuid = _generateUuidV4();
    final url = Uri.parse("$_baseUrl/$uuid/$sessionUuid?sync=true&webv3=true&sampling=true&shazamapiversion=v3");

    developer.log("Sending signature to Shazam API: $url", name: "ShazamClient");
    developer.log("Signature length: ${signature.length} bytes, duration: ${sampleDurationMs}ms", name: "ShazamClient");

    final headers = {
      "Content-Type": "application/json",
      "User-Agent": "com.shazam.android/13.25.0-230413 (Android; SDK 33;)",
    };

    final body = jsonEncode({
      "signature": {
        "uri": signature,
        "samplems": sampleDurationMs,
      }
    });

    try {
      final response = await http.post(url, headers: headers, body: body);
      developer.log("Received response: Status Code = ${response.statusCode}", name: "ShazamClient");
      
      if (response.statusCode != 200) {
        developer.log("Server error response: ${response.body}", name: "ShazamClient");
        throw Exception("Failed to recognize music: Server returned status code ${response.statusCode}");
      }

      developer.log("Parsing response body...", name: "ShazamClient");
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final result = RecognitionResult.fromJson(decoded);
      return result;
    } catch (e) {
      developer.log("Recognize API: $e", name: "ShazamClient");
      rethrow;
    }
  }

  static Future<RecognitionResult> enrichWithMuzo(RecognitionResult result) async {
    try {
      final query = Uri.encodeComponent("${result.title} ${result.artist}");
      final url = Uri.parse("https://api.muzo.dpdns.org/api/search?q=$query");
      developer.log("Enriching track metadata via Muzo API: $url", name: "ShazamClient");

      final response = await http.get(url);
      if (response.statusCode != 200) {
        developer.log("Muzo API returned non-200 status code: ${response.statusCode}", name: "ShazamClient");
        return result;
      }

      final decoded = jsonDecode(response.body);
      final results = decoded['results'] as List<dynamic>?;
      if (results == null || results.isEmpty) {
        developer.log("No results returned from Muzo search.", name: "ShazamClient");
        return result;
      }

      // Try to find a matching song
      Map<String, dynamic>? match;
      for (final res in results) {
        if (res is! Map<String, dynamic>) continue;
        final type = res['resultType']?.toString().toLowerCase();
        if (type != 'song') continue;

        final title = res['title']?.toString().toLowerCase() ?? '';
        final shazamTitle = result.title.toLowerCase();

        // Check if title matches or contains shazam title (or vice versa)
        if (title.contains(shazamTitle) || shazamTitle.contains(title)) {
          // Check artists
          final artistsList = res['artists'] as List<dynamic>?;
          bool artistMatched = false;
          if (artistsList != null) {
            for (final art in artistsList) {
              if (art is Map<String, dynamic>) {
                final name = art['name']?.toString().toLowerCase() ?? '';
                final shazamArtist = result.artist.toLowerCase();
                if (shazamArtist.contains(name) || name.contains(shazamArtist)) {
                  artistMatched = true;
                  break;
                }
              }
            }
          }
          if (artistMatched) {
            match = res;
            break;
          }
        }
      }

      // Fallback: If no exact match, take the first song result
      if (match == null) {
        for (final res in results) {
          if (res is! Map<String, dynamic>) continue;
          final type = res['resultType']?.toString().toLowerCase();
          if (type == 'song') {
            match = res;
            break;
          }
        }
      }

      if (match != null) {
        developer.log("Muzo track match found: ${match['title']}", name: "ShazamClient");

        final videoId = match['videoId']?.toString();
        final playlistId = match['playlistId']?.toString();
        final duration = match['duration']?.toString();
        final durationSeconds = match['duration_seconds'] as int?;
        final isExplicit = match['isExplicit'] as bool?;

        final artists = <MuzoArtist>[];
        final artistsList = match['artists'] as List<dynamic>?;
        if (artistsList != null) {
          for (final art in artistsList) {
            if (art is Map<String, dynamic>) {
              artists.add(MuzoArtist(
                name: art['name']?.toString() ?? '',
                id: art['id']?.toString() ?? '',
              ));
            }
          }
        }

        MuzoAlbum? album;
        final albumMap = match['album'] as Map<String, dynamic>?;
        if (albumMap != null) {
          album = MuzoAlbum(
            name: albumMap['name']?.toString() ?? '',
            id: albumMap['id']?.toString() ?? '',
          );
        }

        final thumbnails = <MuzoThumbnail>[];
        final thumbnailsList = match['thumbnails'] as List<dynamic>?;
        if (thumbnailsList != null) {
          for (final thumb in thumbnailsList) {
            if (thumb is Map<String, dynamic>) {
              thumbnails.add(MuzoThumbnail(
                url: thumb['url']?.toString() ?? '',
                width: thumb['width'] as int? ?? 0,
                height: thumb['height'] as int? ?? 0,
              ));
            }
          }
        }

        return RecognitionResult(
          trackId: result.trackId,
          title: result.title,
          artist: result.artist,
          coverArtUrl: result.coverArtUrl,
          coverArtHqUrl: result.coverArtHqUrl,
          videoId: videoId,
          playlistId: playlistId,
          duration: duration,
          durationSeconds: durationSeconds,
          isExplicit: isExplicit,
          muzoArtists: artists,
          muzoAlbum: album,
          muzoThumbnails: thumbnails,
        );
      }
    } catch (e, stack) {
      developer.log("Failed to enrich metadata via Muzo API: $e", name: "ShazamClient", error: e, stackTrace: stack);
    }
    return result;
  }
}
