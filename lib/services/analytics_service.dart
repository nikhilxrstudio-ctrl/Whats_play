import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Centralized Firebase Analytics event logger for key product funnels.
///
/// Only logs structured, actionable funnel events so Firebase Analytics
/// remains clean and useful for product decisions.
class AnalyticsService {
  AnalyticsService._();

  static final AnalyticsService instance = AnalyticsService._();

  FirebaseAnalytics? get _analytics {
    if (!kReleaseMode || Firebase.apps.isEmpty) return null;
    return FirebaseAnalytics.instance;
  }

  Future<void> _logEvent(
    String name, {
    Map<String, Object>? parameters,
  }) async {
    if (!kReleaseMode) return;
    try {
      final analytics = _analytics;
      if (analytics == null) return;
      await analytics.logEvent(name: name, parameters: parameters);
    } catch (e) {
      debugPrint('[AnalyticsService] Failed to log $name: $e');
    }
  }

  // ── Onboarding Funnel ────────────────────────────────────────────────

  Future<void> logOnboardingStarted() => _logEvent('onboarding_started');

  Future<void> logOnboardingCompleted({
    required bool hasName,
    required int genreCount,
  }) =>
      _logEvent(
        'onboarding_completed',
        parameters: {
          'has_name': hasName ? 1 : 0,
          'genre_count': genreCount,
        },
      );

  // ── Auth Funnel ──────────────────────────────────────────────────────

  Future<void> logSignIn({
    required String source,
    required bool isNewUser,
  }) =>
      _logEvent(
        'auth_sign_in',
        parameters: {
          'source': source,
          'is_new_user': isNewUser ? 1 : 0,
        },
      );

  Future<void> logSignOut() => _logEvent('auth_sign_out');

  // ── Navigation Funnel ────────────────────────────────────────────────

  Future<void> logTabSelected(int index) {
    const tabNames = ['home', 'search', 'library', 'profile'];
    final tabName = (index >= 0 && index < tabNames.length)
        ? tabNames[index]
        : 'tab_$index';
    return _logEvent(
      'tab_selected',
      parameters: {'tab_name': tabName},
    );
  }

  // ── Playback & Engagement Funnel ─────────────────────────────────────

  Future<void> logSongPlayed({
    required String trackId,
    required bool isOffline,
  }) =>
      _logEvent(
        'song_played',
        parameters: {
          'track_id': trackId,
          'playback_mode': isOffline ? 'offline' : 'streaming',
        },
      );

  Future<void> logSongLikeToggled({
    required String trackId,
    required bool liked,
  }) =>
      _logEvent(
        'song_like_toggled',
        parameters: {
          'track_id': trackId,
          'action': liked ? 'liked' : 'unliked',
        },
      );

  // ── Download & Permission Funnel ─────────────────────────────────────

  Future<void> logDownloadPermissionPrompted(String initialStatus) => _logEvent(
        'download_permission_prompted',
        parameters: {'initial_status': initialStatus},
      );

  Future<void> logDownloadPermissionResult(String result) => _logEvent(
        'download_permission_result',
        parameters: {'result': result},
      );

  Future<void> logSongDownload({
    required String trackId,
    required String status,
  }) =>
      _logEvent(
        'song_download',
        parameters: {
          'track_id': trackId,
          'status': status,
        },
      );

  // ── Feedback Funnel ──────────────────────────────────────────────────

  Future<void> logFeedbackSubmitted({
    required String topic,
    required String authType,
  }) =>
      _logEvent(
        'feedback_submitted',
        parameters: {
          'topic': topic,
          'auth_type': authType,
        },
      );

  // ── App Update Funnel ────────────────────────────────────────────────

  Future<void> logAppUpdateEvent({
    required String action,
    required String version,
  }) =>
      _logEvent(
        'app_update_event',
        parameters: {
          'action': action,
          'version': version,
        },
      );
}
