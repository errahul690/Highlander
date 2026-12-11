import 'dart:async';

import 'package:flutter/material.dart';
import 'package:Highlanders/app/app_navigation.dart';
import 'package:Highlanders/core/theme/brand_colors.dart';

export 'package:Highlanders/features/feed/widgets/feed_match_feature.dart';

import 'package:Highlanders/features/gallery/data/gallery_repository.dart';
import 'package:Highlanders/features/feed/widgets/feed_focus_showcase.dart';

import 'package:Highlanders/features/feed/data/feed_focus_repository.dart';
import 'package:Highlanders/core/network/realtime_client.dart';

import 'package:Highlanders/shared/models/club_content.dart';
import 'package:Highlanders/features/matches/screens/match_detail_screen.dart';
import 'package:Highlanders/features/matches/screens/matches_screen.dart'
    show MatchesScreen;
import 'package:Highlanders/features/matches/utils/feed_match_schedule.dart';
import 'package:Highlanders/features/matches/widgets/match_page_cards.dart';
import 'package:Highlanders/features/matches/widgets/match_highlights_source.dart';

const _red = brandAccent;
const _ink = Color(0xFF191B24);

void _openMatch(
  BuildContext context,
  Fixture fixture, {
  bool playHighlights = false,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => MatchDetailScreen(
      fixture: fixture,
      showReport: true,
      playHighlights: playHighlights,
    ),
  ),
);
void _allResults(BuildContext context) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => const MatchesScreen(openResults: true),
  ),
);

Widget _sectionTitle(
  BuildContext context,
  String title, {
  String? subtitle,
  VoidCallback? onViewAll,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 8),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: _ink,
                letterSpacing: -.6,
              ),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              alignment: Alignment.centerRight,
            ),
            onPressed: onViewAll ?? () => _allResults(context),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('View all', style: TextStyle(color: _red)),
                Icon(Icons.chevron_right, color: _red, size: 20),
              ],
            ),
          ),
        ],
      ),
      if (subtitle != null)
        Text(
          subtitle,
          style: const TextStyle(color: Color(0xFF818181), fontSize: 14),
        ),
    ],
  ),
);

class RecentResultsSection extends StatefulWidget {
  const RecentResultsSection({super.key, required this.content});
  final Future<ClubContent> content;

  @override
  State<RecentResultsSection> createState() => _RecentResultsSectionState();
}

class _RecentResultsSectionState extends State<RecentResultsSection> {
  final _pages = PageController(viewportFraction: .94);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<ClubContent>(
    future: widget.content,
    builder: (context, snapshot) {
      final results =
          (snapshot.data?.fixtures ?? []).where((f) => f.played).toList()
            ..sort(compareLatestFixtures);
      if (results.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
            context,
            'Recent results',
            subtitle: 'Scores, reports and highlights',
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: LayoutBuilder(
              builder: (context, constraints) {
                const gap = 12.0;
                final width =
                    constraints.maxWidth * _pages.viewportFraction - gap;
                if (width <= 0) return const SizedBox.shrink();
                return SizedBox(
                  height: width * 910 / 1486,
                  child: PageView.builder(
                    key: const PageStorageKey('feed-recent-results-pages'),
                    controller: _pages,
                    padEnds: false,
                    allowImplicitScrolling: true,
                    itemCount: results.length.clamp(0, 6),
                    itemBuilder: (context, index) {
                      final fixture = results[index];
                      final externalHighlights = fixture.highlightsUrl.trim();
                      final canPlayHighlights = matchHighlightsSource(fixture)
                          .isNotEmpty;
                      return Padding(
                        padding: const EdgeInsetsDirectional.only(end: gap),
                        child: AnimatedBuilder(
                          animation: _pages,
                          builder: (context, child) {
                            if (MediaQuery.disableAnimationsOf(context)) {
                              return child!;
                            }
                            final page =
                                _pages.hasClients &&
                                    _pages.position.hasContentDimensions
                                ? (_pages.page ?? 0)
                                : 0;
                            final distance = (page - index).abs().clamp(
                              0.0,
                              1.0,
                            );
                            return Transform.scale(
                              scale: 1 - distance * .035,
                              child: child,
                            );
                          },
                          child: MatchPageHero(
                            fixture: fixture,
                            resultLabel: index == 0
                                ? 'Latest Result'
                                : 'Result',
                            onOpen: () => _openMatch(context, fixture),
                            onHighlights: canPlayHighlights
                                ? () => _openMatch(
                                    context,
                                    fixture,
                                    playHighlights: true,
                                  )
                                : externalHighlights.isNotEmpty
                                ? () => openAppDestination(
                                    context,
                                    externalHighlights,
                                  )
                                : null,
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
        ],
      );
    },
  );
}

class FeedMatchSections extends StatelessWidget {
  const FeedMatchSections({super.key, required this.content});
  final Future<ClubContent> content;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      RecentResultsSection(content: content),
      const FeedGalleryFocus(),
    ],
  );
}

class FeedGalleryFocus extends StatefulWidget {
  const FeedGalleryFocus({super.key});
  @override
  State<FeedGalleryFocus> createState() => _FeedGalleryFocusState();
}

class _FeedGalleryFocusState extends State<FeedGalleryFocus>
    with WidgetsBindingObserver {
  List<GalleryItem> _videos = const [];
  late final FeedFocusRepository _focus;
  final GalleryRepository _gallery = GalleryRepository.instance;
  StreamSubscription<Map<String, dynamic>>? _settingsSubscription;

  @override
  void initState() {
    super.initState();
    _focus = FeedFocusRepository.instance;
    _focus.addListener(_refreshHeading);
    WidgetsBinding.instance.addObserver(this);
    _settingsSubscription = RealtimeClient.instance.settingsChanges.listen((
      event,
    ) {
      if (event['resource'] == 'feed-refresh') {
        final videos = _gallery.revalidate('videos');
        RealtimeClient.instance.trackFeedRefresh(
          Future.wait([videos, _focus.load()]),
        );
      } else if (event['resource'] == 'feed-focus' ||
          event['resource'] == 'all') {
        unawaited(_focus.load());
      }
    });
    unawaited(_focus.load());
    _gallery.addListener(_onGallery);
    if (_gallery.hasLoaded('videos')) {
      _videos = _gallery.current('videos');
    } else {
      unawaited(_gallery.loadGallery(type: 'videos', useFallback: false));
    }
  }

  void _onGallery() {
    final next = _gallery.current('videos');
    if (!mounted || identical(_videos, next)) return;
    setState(() => _videos = next);
  }

  void _refreshHeading() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_focus.load());
  }

  @override
  void dispose() {
    _gallery.removeListener(_onGallery);
    _focus.removeListener(_refreshHeading);
    WidgetsBinding.instance.removeObserver(this);
    _settingsSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final moments = _videos
        .where(
          (item) => item.type == 'videos' && item.videoUrl.trim().isNotEmpty,
        )
        .take(10)
        .toList();
    if (moments.isEmpty) return const SizedBox.shrink();
    return FeedFocusShowcase(
      key: ValueKey('feed-focus-${moments.map((item) => item.id).join(',')}'),
      items: moments,
      title: _focus.title,
      subtitle: _focus.subtitle,
    );
  }
}
