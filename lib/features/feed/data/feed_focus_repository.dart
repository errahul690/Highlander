import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'package:Highlanders/features/auth/data/otp_api.dart';

class FeedFocusRepository extends ChangeNotifier {
  FeedFocusRepository({http.Client? client})
    : _client = client ?? http.Client();
  static FeedFocusRepository instance = FeedFocusRepository();
  final http.Client _client;
  String title = 'NEUFC in Focus';
  String subtitle = 'The latest moments, on & off the pitch.';
  int recentAfterPosts = 2;
  int recentResultsSectionNumber = 2;
  bool showRecentResults = true;
  bool showMatchdayStories = true;
  int matchdayStoriesSectionNumber = 4;
  int focusAfterPosts = 2;
  int _version = 0;

  int _count(dynamic value, dynamic fallback) {
    if (value is int && value >= 0 && value <= 30) return value;
    if (fallback is int && fallback >= 0 && fallback <= 30) return fallback;
    return 2;
  }

  void applyRecentResultsUpdate(Map<String, dynamic> event) {
    var changed = false;
    final showValue =
        event['showRecentResults'] ?? event['show_recent_results'];
    if (showValue is bool && showRecentResults != showValue) {
      showRecentResults = showValue;
      changed = true;
    }
    final sectionValue =
        event['recentResultsSectionNumber'] ??
        event['recent_results_section_number'];
    if (sectionValue is int &&
        sectionValue >= 1 &&
        sectionValue <= 30 &&
        recentResultsSectionNumber != sectionValue) {
      recentResultsSectionNumber = sectionValue;
      recentAfterPosts = sectionValue;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  void applyMatchdayStoriesUpdate(Map<String, dynamic> event) {
    var changed = false;
    final showValue =
        event['showMatchdayStories'] ?? event['show_matchday_stories'];
    if (showValue is bool && showMatchdayStories != showValue) {
      showMatchdayStories = showValue;
      changed = true;
    }
    final sectionValue =
        event['matchdayStoriesSectionNumber'] ??
        event['matchday_stories_section_number'];
    if (sectionValue is int &&
        sectionValue >= 1 &&
        sectionValue <= 30 &&
        matchdayStoriesSectionNumber != sectionValue) {
      matchdayStoriesSectionNumber = sectionValue;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  Future<void> load({bool forceRefresh = false}) async {
    final version = ++_version;
    try {
      final uri = Uri.parse('${OtpApi.apiBase}/api/public/app-settings');
      final response = await _client
          .get(
            forceRefresh
                ? uri.replace(
                    queryParameters: {
                      '_t': DateTime.now().microsecondsSinceEpoch.toString(),
                    },
                  )
                : uri,
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return;
      final data = jsonDecode(response.body);
      if (data is! Map || data['success'] != true || version != _version) {
        return;
      }
      final nextTitle = data['feed_focus_title'];
      final nextSubtitle = data['feed_focus_subtitle'];
      if (nextTitle is String && nextTitle.trim().isNotEmpty) {
        title = nextTitle.replaceAll(
          RegExp(r'Highlanders?', caseSensitive: false),
          'NEUFC',
        );
      }
      if (nextSubtitle is String) {
        final text = nextSubtitle.trim();
        final hasLegacySuffix = RegExp(
          r'^from our latest videos\s+1\.?$',
          caseSensitive: false,
        ).hasMatch(text);
        subtitle = hasLegacySuffix
            ? 'From our latest videos.'
            : text == 'From our latest videos'
            ? 'The latest moments, on & off the pitch.'
            : text;
      }
      recentAfterPosts = _count(
        data['recent_results_after_posts'],
        data['feed_sections_after_posts'],
      );
      recentResultsSectionNumber = _count(
        data['recent_results_section_number'],
        data['recent_results_after_posts'],
      );
      if (recentResultsSectionNumber < 1) recentResultsSectionNumber = 2;
      showRecentResults = data['show_recent_results'] != false;
      showMatchdayStories = data['show_matchday_stories'] != false;
      matchdayStoriesSectionNumber = _count(
        data['matchday_stories_section_number'],
        data['feed_sections_after_posts'],
      );
      if (matchdayStoriesSectionNumber < 1) {
        matchdayStoriesSectionNumber = 4;
      }
      focusAfterPosts = _count(
        data['feed_focus_after_posts'],
        data['feed_sections_after_posts'],
      );
      notifyListeners();
    } catch (_) {
      // Keep the last working text while offline.
    }
  }
}
