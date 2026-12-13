import 'package:Highlanders/core/network/session_http_client.dart';
import 'package:Highlanders/shared/widgets/club_page_body.dart';
import 'package:Highlanders/features/feed/widgets/feed_background.dart';

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import 'package:Highlanders/shared/widgets/club_header.dart';
import 'package:Highlanders/shared/widgets/startup_loader.dart';
import 'package:Highlanders/features/feed/widgets/feed_match_sections.dart';
import 'package:Highlanders/features/feed/widgets/feed_matchday_stories.dart';
import 'package:Highlanders/shared/data/club_repository.dart';
import 'package:Highlanders/shared/models/club_content.dart';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'package:Highlanders/features/gallery/data/gallery_repository.dart';
import 'package:Highlanders/features/feed/data/feed_focus_repository.dart';
import 'package:Highlanders/features/feed/services/feed_startup.dart';
import 'package:Highlanders/core/session/session.dart';
import 'package:Highlanders/features/auth/data/otp_api.dart';
import 'package:Highlanders/core/network/realtime_client.dart';
import 'package:Highlanders/features/feed/widgets/app_quick_links.dart';
import 'package:Highlanders/features/feed/widgets/app_feed_banners.dart';
import 'package:Highlanders/features/feed/widgets/app_feed_marquee.dart';
import 'package:Highlanders/features/polls/widgets/app_feed_poll.dart';
import 'package:Highlanders/features/posts/data/post_pager.dart';
import 'package:Highlanders/core/network/network_read.dart';
import 'package:Highlanders/features/posts/widgets/post_list_view.dart';
import 'package:Highlanders/features/feed/widgets/feed_loading_gate.dart';
import 'package:Highlanders/features/feed/widgets/feed_welcome.dart';
import 'package:Highlanders/features/settings/data/app_settings_repository.dart';
import 'package:Highlanders/features/feed/data/app_banners_repository.dart';
import 'package:Highlanders/features/feed/data/app_marquee_repository.dart';
import 'package:Highlanders/features/polls/data/app_poll_repository.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({
    super.key,
    this.client,
    this.clubRepository,
    this.now,
    this.welcomeGreetingSlot,
  });
  final http.Client? client;
  final ClubRepository? clubRepository;
  final DateTime? now;
  final Widget? welcomeGreetingSlot;
  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> with WidgetsBindingObserver {
  StreamSubscription<Map<String, dynamic>>? _subscription;
  late final http.Client _client;
  late final PostPager _pager;
  late Future<ClubContent> _clubContent;
  int _focusAfter = 2;
  int _recentResultsSectionNumber = 2;
  bool _showRecentResults = true;
  int _matchdayStoriesSectionNumber = 4;
  bool _showMatchdayStories = true;
  FeedFocusRepository? _focus;
  late Future<void> _initialPosts;
  late Future<void> _initialFocus;
  Future<void>? _preparing;
  bool _preparedOnce = false;
  Timer? _settingsPoll;

  @override
  void initState() {
    super.initState();
    _client = SessionHttpClient(widget.client ?? http.Client());
    _pager = PostPager(_fetchPage)..addListener(_pageChanged);
    _clubContent = (widget.clubRepository ?? ClubRepository.instance).load();
    _focus = FeedFocusRepository.instance;
    _focusAfter = _focus!.focusAfterPosts;
    _recentResultsSectionNumber = _focus!.recentResultsSectionNumber;
    _showRecentResults = _focus!.showRecentResults;
    _matchdayStoriesSectionNumber =
        _focus!.matchdayStoriesSectionNumber;
    _showMatchdayStories = _focus!.showMatchdayStories;
    _focus!.addListener(_onFocus);
    _initialFocus = _focus!.load();
    unawaited(_initialFocus);
    WidgetsBinding.instance.addObserver(this);
    _initialPosts = _loadPosts();
    unawaited(_initialPosts);
    _settingsPoll = Timer.periodic(
      const Duration(seconds: 5),
      (_) {
        if (mounted) unawaited(_focus?.load(forceRefresh: true));
      },
    );
    _subscription = RealtimeClient.instance.settingsChanges.listen((event) {
      if (event['resource'] == 'post-visibility') {
        FeedStartup.discardPosts();
        unawaited(_pager.refresh(discardCurrent: true));
        return;
      }
      // A like already updates the card. Reloading the list only shows the
      // footer spinner.
      if ([
            'posts',
            'all',
            'matches',
            'knockoutMatches',
          ].contains(event['resource']) &&
          event['action'] != 'liked') {
        _loadPosts();
      }
      if (['all', 'feed-focus', 'recent-results'].contains(event['resource'])) {
        if (event['resource'] == 'recent-results') {
          _focus?.applyRecentResultsUpdate(event);
          final showValue =
              event['showRecentResults'] ?? event['show_recent_results'];
          final sectionValue =
              event['recentResultsSectionNumber'] ??
              event['recent_results_section_number'];
          if (mounted) {
            setState(() {
              if (showValue is bool) {
                _showRecentResults = showValue;
              }
              if (sectionValue is int &&
                  sectionValue >= 1 &&
                  sectionValue <= 30) {
                _recentResultsSectionNumber = sectionValue;
              }
            });
          }
        }
        unawaited(_focus?.load(forceRefresh: true));
      }
      if ([
        'all',
        'feed-match',
        'knockoutMatches',
        'matches',
      ].contains(event['resource'])) {
        if (event['resource'] == 'feed-match') {
          _focus?.applyMatchdayStoriesUpdate(event);
          final showValue =
              event['showMatchdayStories'] ??
              event['show_matchday_stories'];
          final sectionValue =
              event['matchdayStoriesSectionNumber'] ??
              event['matchday_stories_section_number'];
          if (mounted) {
            setState(() {
              if (showValue is bool) _showMatchdayStories = showValue;
              if (sectionValue is int &&
                  sectionValue >= 1 &&
                  sectionValue <= 30) {
                _matchdayStoriesSectionNumber = sectionValue;
              }
            });
          }
          unawaited(_focus?.load(forceRefresh: true));
        }
        final club = (widget.clubRepository ?? ClubRepository.instance).load(
          forceRefresh: true,
        );
        setState(() {
          _clubContent = club;
        });
      }
    });
  }

  void _pageChanged() {
    if (mounted) setState(() {});
  }

  void _onFocus() {
    final focus = _focus?.focusAfterPosts ?? 2;
    final recentSectionNumber =
        _focus?.recentResultsSectionNumber ?? 2;
    final matchdaySectionNumber =
        _focus?.matchdayStoriesSectionNumber ?? 4;
    final showRecentResults = _focus?.showRecentResults ?? true;
    final showMatchdayStories = _focus?.showMatchdayStories ?? true;
    if (mounted &&
        (focus != _focusAfter ||
            recentSectionNumber != _recentResultsSectionNumber ||
            showRecentResults != _showRecentResults ||
            matchdaySectionNumber != _matchdayStoriesSectionNumber ||
            showMatchdayStories != _showMatchdayStories)) {
      setState(() {
        _focusAfter = focus;
        _recentResultsSectionNumber = recentSectionNumber;
        _showRecentResults = showRecentResults;
        _matchdayStoriesSectionNumber = matchdaySectionNumber;
        _showMatchdayStories = showMatchdayStories;
      });
    }
  }

  Future<void> _loadPosts() => _pager.refresh();

  Future<void> _prepareInitialFeed() {
    final pending = _preparing;
    if (pending != null) return pending;
    final retry = _preparedOnce;
    _preparedOnce = true;
    final request = _prepareFeed(retry: retry);
    _preparing = request;
    return request.whenComplete(() {
      if (identical(_preparing, request)) _preparing = null;
    });
  }

  Future<void> _prepareFeed({required bool retry}) async {
    final posts = retry ? _loadPosts() : _initialPosts;
    if (retry) {
      setState(() {
        _clubContent = (widget.clubRepository ?? ClubRepository.instance).load(
          forceRefresh: true,
        );
      });
    }
    await Future.wait([
      posts,
      _clubContent,
      AppSettingsRepository.instance.ensureLoaded(),
      AppBannersRepository.instance.ensureLoaded(),
      AppMarqueeRepository.instance.load(),
      if (Session.token.isNotEmpty) AppPollRepository.instance.load(),
      if (retry) ?_focus?.load() else _initialFocus,
    ]);
    if (!mounted) return;
    if (_pager.posts.isEmpty && _pager.error != null) {
      throw StateError('The initial feed is unavailable');
    }
    await FeedStartup.prepareVisibleImages(
      await _clubContent,
      _pager.posts,
      now: widget.now,
    );
    if (mounted) {
      FeedStartup.prefetchOtherScreens();
    }
  }

  Future<void> _refresh() async {
    final club = (widget.clubRepository ?? ClubRepository.instance).load(
      forceRefresh: true,
    );
    setState(() {
      _clubContent = club;
    });
    await Future.wait([
      club,
      _loadPosts(),
      ?_focus?.load(),
      GalleryRepository.instance.revalidate('videos'),
      RealtimeClient.instance.refreshFeed(),
    ]);
  }

  Future<Map<String, dynamic>> _fetchPage(String? cursor) async {
    if (cursor == null && widget.client == null) {
      final warmed = FeedStartup.claimPosts();
      if (warmed != null) return warmed;
    }
    final path = Session.token.isEmpty
        ? '/api/public/posts'
        : '/api/user/posts';
    final sessionToken = Session.token;
    final response = await getWithRetry(
      _client,
      Uri.parse('${OtpApi.apiBase}$path').replace(
        queryParameters: {'limit': '10', if (cursor != null) 'cursor': cursor},
      ),
      headers: sessionToken.isEmpty
          ? const {}
          : {'Authorization': 'Bearer $sessionToken'},
      canRetry: () => mounted && Session.token == sessionToken,
    );
    final data = jsonDecode(response.body);
    if (response.statusCode != 200 ||
        data is! Map ||
        data['success'] != true ||
        data['posts'] is! List) {
      throw Exception('Could not load posts.');
    }
    return Map<String, dynamic>.from(data);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_focus?.load(forceRefresh: true));
      _refresh();
    }
  }

  @override
  void dispose() {
    _settingsPoll?.cancel();
    _focus?.removeListener(_onFocus);
    _pager.dispose();
    _subscription?.cancel();
    if (widget.client == null) _client.close();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.welcomeGreetingSlot == null
      ? FeedWelcome(now: widget.now, builder: _buildFeed)
      : _buildFeed(widget.welcomeGreetingSlot!);

  Widget _buildFeed(
    Widget greetingSlot,
  ) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light.copyWith(
      statusBarColor: Colors.transparent,
    ),
    child: FeedBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: ClubHeaderLayout(
          header: _FeedHeader(greetingSlot: greetingSlot),
          body: ClubPageBody(
            color: Colors.transparent,
            child: FeedLoadingGate(
              prepare: _prepareInitialFeed,
              child: RefreshIndicator(
                onRefresh: _refresh,
                child: PostListView(
                  key: const PageStorageKey('feed-scroll'),
                  pager: _pager,
                  onChanged: _loadPosts,
                  spacing: 12,
                  emptyLoading: const StartupLoader(),
                  inserts: [
                    PostListInsert(
                      afterPosts: _focusAfter,
                      child: const FeedGalleryFocus(),
                    ),
                  ],
                  padding: EdgeInsets.fromLTRB(
                    12,
                    0,
                    12,
                    MediaQuery.paddingOf(context).bottom + 20,
                  ),
                  beforeHeader: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_showRecentResults &&
                                _recentResultsSectionNumber == 1)
                              RecentResultsSection(
                                key: const ValueKey('recent-results-section'),
                                content: _clubContent,
                              ),
                            if (_showMatchdayStories &&
                                _matchdayStoriesSectionNumber == 1)
                              FeedMatchdayStories(content: _clubContent),
                            const AppQuickLinks(),
                            FeedMatchFeature(
                              content: _clubContent,
                              now: widget.now,
                              liveOnly: true,
                            ),
                            if (_showRecentResults &&
                                _recentResultsSectionNumber == 2)
                              RecentResultsSection(
                                key: const ValueKey('recent-results-section'),
                                content: _clubContent,
                              ),
                            if (_showMatchdayStories &&
                                _matchdayStoriesSectionNumber == 2)
                              FeedMatchdayStories(content: _clubContent),
                            const AppFeedBanners(
                              padding: EdgeInsets.only(bottom: 12),
                            ),
                            if (_showRecentResults &&
                                _recentResultsSectionNumber == 3)
                              RecentResultsSection(
                                key: const ValueKey('recent-results-section'),
                                content: _clubContent,
                              ),
                            if (_showMatchdayStories &&
                                _matchdayStoriesSectionNumber == 3)
                              FeedMatchdayStories(content: _clubContent),
                          ],
                        ),
                      ),
                      if (_showMatchdayStories &&
                          _matchdayStoriesSectionNumber >= 4)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: FeedMatchdayStories(content: _clubContent),
                        ),
                      if (_showRecentResults &&
                          _recentResultsSectionNumber >= 4)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                          ),
                          child: RecentResultsSection(
                            key: const ValueKey('recent-results-section'),
                            content: _clubContent,
                          ),
                        ),
                    ],
                  ),
                  header: const [
                    AppFeedMarquee(key: ValueKey('feed-announcements')),
                    AppFeedPoll(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _FeedHeader extends StatelessWidget implements PreferredSizeWidget {
  const _FeedHeader({required this.greetingSlot});
  final Widget greetingSlot;
  @override
  Size get preferredSize => const ClubHeader(title: '').preferredSize;
  @override
  Widget build(BuildContext context) => ClubHeader(
    title: 'NORTHEAST UNITED',
    showBack: false,
    titleWidget: greetingSlot,
    trailingPadding: 12,
    uppercaseTitle: true,
    // subtitle: 'FAN COMMUNITY',
    embedded: true,
  );
}
