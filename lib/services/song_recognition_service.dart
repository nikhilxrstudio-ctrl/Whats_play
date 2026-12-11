import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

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
  final String? releaseDate;

  const RecognizedSong({
    required this.title,
    required this.artist,
    this.album = '',
    this.artworkUrl,
    this.releaseDate,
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

class SongRecognitionService {
  SongRecognitionService._();

  static const MethodChannel _channel =
      MethodChannel('com.whatsplay.music.app/device_actions');

  static const String _auddApiToken = String.fromEnvironment(
    'AUDD_API_TOKEN',
    defaultValue: 'test',
  );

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

  static Future<void> cancelRecording() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('cancelAudioRecording');
    } catch (_) {}
  }

  static Future<String?> recordSnippet({int durationMs = 6000}) async {
    if (kIsWeb || !Platform.isAndroid) return null;
    final path = await _channel.invokeMethod<String>(
      'recordAudioSnippet',
      {'durationMs': durationMs},
    );
    return path;
  }

  static Future<SongRecognitionResult> identifyAudioFile(
    String filePath,
  ) async {
    final file = File(filePath);
    if (!await file.exists() || await file.length() == 0) {
      return const SongRecognitionResult.error(
        'Could not capture enough audio. Move closer to the speaker and try again.',
      );
    }

    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('https://api.audd.io/'),
      )
        ..fields['api_token'] = _auddApiToken
        ..fields['return'] = 'apple_music,spotify'
        ..files.add(await http.MultipartFile.fromPath('file', filePath));

      final streamed =
          await request.send().timeout(const Duration(seconds: 20));
      final body = await streamed.stream.bytesToString();
      final decoded = jsonDecode(body) as Map<String, dynamic>;

      if (decoded['status'] != 'success') {
        final err = decoded['error'] as Map<String, dynamic>?;
        final errMsg = err?['error_message']?.toString();
        return SongRecognitionResult.error(
          errMsg ?? 'Song recognition service returned an error. Try again.',
        );
      }

      final result = decoded['result'];
      if (result == null || result is! Map<String, dynamic>) {
        return const SongRecognitionResult.error(
          'No matching song found. Try holding your phone closer to the music.',
        );
      }

      final title = (result['title'] ?? '').toString().trim();
      final artist = (result['artist'] ?? '').toString().trim();
      final album = (result['album'] ?? '').toString().trim();
      final releaseDate = result['release_date']?.toString();

      String? artworkUrl;
      final appleMusic = result['apple_music'];
      if (appleMusic is Map<String, dynamic>) {
        final art = appleMusic['artwork'];
        if (art is Map<String, dynamic> && art['url'] != null) {
          artworkUrl = art['url']
              .toString()
              .replaceAll('{w}', '500')
              .replaceAll('{h}', '500');
        }
      }
      if (artworkUrl == null || artworkUrl.isEmpty) {
        final spotify = result['spotify'];
        if (spotify is Map<String, dynamic>) {
          final spAlbum = spotify['album'];
          if (spAlbum is Map<String, dynamic>) {
            final images = spAlbum['images'];
            if (images is List && images.isNotEmpty) {
              final first = images.first;
              if (first is Map<String, dynamic> && first['url'] != null) {
                artworkUrl = first['url'].toString();
              }
            }
          }
        }
      }

      if (title.isEmpty) {
        return const SongRecognitionResult.error(
          'Could not identify the song title. Please try again.',
        );
      }

      return SongRecognitionResult.match(
        RecognizedSong(
          title: title,
          artist: artist.isNotEmpty ? artist : 'Unknown Artist',
          album: album,
          artworkUrl: artworkUrl,
          releaseDate: releaseDate,
        ),
      );
    } on SocketException {
      return const SongRecognitionResult.error(
        'No internet connection. Please connect to identify playing music.',
      );
    } catch (e) {
      debugPrint('[SongRecognitionService] identifyAudioFile error: $e');
      return const SongRecognitionResult.error(
        'Could not identify the song right now. Please try again.',
      );
    } finally {
      try {
        if (await file.exists()) {
          await file.delete();
        }
      } catch (_) {}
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
