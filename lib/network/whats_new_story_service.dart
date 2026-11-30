import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:http/http.dart' as http;
import 'package:profit_from_it_investors/model/whats_new_story.dart';
import 'package:profit_from_it_investors/model/whats_new_story_feature.dart';
import 'package:profit_from_it_investors/utility/constant.dart';
import 'package:profit_from_it_investors/utility/local_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Authenticated, admin-managed video story. The automatic gate is tied to
/// an actual installed app version/build change, not the calendar day.
class WhatsNewStoryService {
  WhatsNewStoryService._();

  static const _timeout = Duration(seconds: 5);
  static final http.Client _client = http.Client();

  /// Run on splash BEFORE WhatsNewService.checkAfterAppUpdate(): the latter
  /// can save the new release signature after showing release notes. Copy the
  /// previously completed build as this story's baseline only on first use.
  /// On a clean installation there is no previous build, so establish the
  /// current build as the baseline without showing an update video.
  static Future<void> prepareForAppLaunch() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey(LocalStorage.whatsNewStoryHandledAppSignatureKey)) {
        return;
      }
      final current = await _currentAppSignature();
      final previous = await LocalStorage.getWhatsNewCompletedAppSignature();
      await prefs.setString(
        LocalStorage.whatsNewStoryHandledAppSignatureKey,
        previous.isNotEmpty ? previous : current,
      );
    } catch (error) {
      debugPrint(
        '[WHATS NEW STORY] Could not establish release baseline: $error',
      );
    }
  }

  static Future<String> _currentAppSignature() async {
    final info = await PackageInfo.fromPlatform();
    return '${info.version.trim()}+${info.buildNumber.trim()}';
  }

  static Future<bool> _eligibleForCurrentBuild() async {
    final prefs = await SharedPreferences.getInstance();
    final current = await _currentAppSignature();
    final handled = prefs.getString(
      LocalStorage.whatsNewStoryHandledAppSignatureKey,
    );
    if (handled == null || handled.isEmpty) {
      // Defensive fallback for login flows that did not pass through splash.
      // Do not incorrectly show an update video on a fresh installation.
      await prefs.setString(
        LocalStorage.whatsNewStoryHandledAppSignatureKey,
        current,
      );
      return false;
    }
    return handled != current;
  }

  /// Commit BEFORE presenting the video, so skipping, closing or reopening
  /// the app does not show the same build's video again.
  static Future<void> markShownForCurrentBuild() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      LocalStorage.whatsNewStoryHandledAppSignatureKey,
      await _currentAppSignature(),
    );
  }

  static Future<Map<String, String>?> _headers() async {
    final token = await LocalStorage.getAccessToken();
    final userId = await LocalStorage.getId();
    if (token.isEmpty || userId.isEmpty) return null;
    return {
      'Authorization': 'Bearer $token',
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'Cache-Control': 'no-cache',
    };
  }

  static Uri _endpoint(String path) => Uri.parse('${Constants.apiUrl}$path');

  static Map<String, dynamic>? _data(http.Response response) {
    if (response.statusCode != 200) return null;
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) return null;
    final data = decoded['data'];
    return data is Map<String, dynamic> ? data : null;
  }

  /// Fail open: missing/failed API responses never block the dashboard.
  /// Fetch only when an installed app version/build differs from the version
  /// on which the video was last handled. No daily repeat is permitted.
  static Future<WhatsNewStory?> fetchForUpdatedApp() async {
    try {
      if (!await _eligibleForCurrentBuild()) return null;

      final headers = await _headers();
      if (headers == null) return null;

      final response = await _client
          .get(_endpoint('whats-new-stories/active'), headers: headers)
          .timeout(_timeout);
      final data = _data(response);
      if (data == null) return null;

      // The API's `viewed_today` flag is retained for its existing daily
      // analytics, but is not an eligibility rule for a new app build.
      return WhatsNewStory.fromJson(data);
    } catch (error) {
      debugPrint('[WHATS NEW STORY] Availability check failed: $error');
      return null;
    }
  }

  /// Fetch admin-managed feature cards when Know More or the sidebar is
  /// explicitly opened. No one-time/daily gate applies to reading cards.
  static Future<WhatsNewStoryFeatureBundle?> fetchFeatureCards({
    int? storyId,
  }) async {
    try {
      final headers = await _headers();
      if (headers == null) return null;
      final path = storyId == null
          ? 'whats-new-stories/features'
          : 'whats-new-stories/$storyId/features';
      final response = await _client
          .get(_endpoint(path), headers: headers)
          .timeout(_timeout);
      final data = _data(response);
      if (data == null) return null;
      return WhatsNewStoryFeatureBundle.fromJson(data);
    } catch (error) {
      debugPrint('[WHATS NEW FEATURES] Could not load cards: $error');
      return null;
    }
  }

  /// Opening (or skipping) the video counts as a server view. Keep the local
  /// build marker even if this API request fails so the popup never repeats.
  static Future<void> recordOpened(int storyId) async {
    try {
      await markShownForCurrentBuild();
      final headers = await _headers();
      if (headers == null) return;
      final response = await _client
          .post(
            _endpoint('whats-new-stories/$storyId/view'),
            headers: headers,
            body: '{}',
          )
          .timeout(_timeout);
      if (response.statusCode != 200) {
        debugPrint(
          '[WHATS NEW STORY] View sync status: ${response.statusCode}',
        );
      }
    } catch (error) {
      debugPrint('[WHATS NEW STORY] View sync failed: $error');
    }
  }

  /// The server is authoritative for both current like count and user state.
  static Future<({int count, bool liked})?> getLikes(int storyId) async {
    try {
      final headers = await _headers();
      if (headers == null) return null;
      final response = await _client
          .get(_endpoint('whats-new-stories/$storyId/likes'), headers: headers)
          .timeout(_timeout);
      return _parseLikes(_data(response));
    } catch (error) {
      debugPrint('[WHATS NEW STORY] Like refresh failed: $error');
      return null;
    }
  }

  static Future<({int count, bool liked})?> setLike(
    int storyId, {
    required bool liked,
  }) async {
    try {
      final headers = await _headers();
      if (headers == null) return null;
      final uri = _endpoint('whats-new-stories/$storyId/like');
      final response =
          await (liked
                  ? _client.post(uri, headers: headers, body: '{}')
                  : _client.delete(uri, headers: headers))
              .timeout(_timeout);
      return _parseLikes(_data(response));
    } catch (error) {
      debugPrint('[WHATS NEW STORY] Like update failed: $error');
      return null;
    }
  }

  static ({int count, bool liked})? _parseLikes(Map<String, dynamic>? data) {
    if (data == null) return null;
    final count = int.tryParse('${data['likes_count']}');
    if (count == null) return null;
    final value = data['is_liked'];
    return (
      count: count < 0 ? 0 : count,
      liked: value == true || value == 1 || value == '1',
    );
  }
}
