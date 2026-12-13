import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import 'package:Highlanders/core/theme/brand_colors.dart';
import 'package:Highlanders/features/feed/data/matchday_stories.dart';
import 'package:Highlanders/features/feed/widgets/feed_match_feature.dart'
    show MatchStoryThumbnail;
import 'package:Highlanders/features/matches/screens/match_detail_screen.dart';
import 'package:Highlanders/features/matches/screens/match_preview_screen.dart';
import 'package:Highlanders/features/matches/screens/live_match_screen.dart';
import 'package:Highlanders/features/matches/utils/feed_match_schedule.dart';
import 'package:Highlanders/features/matches/utils/match_competition.dart';
import 'package:Highlanders/features/matches/widgets/hero_latest_result_card.dart'
    show getMatchOutcome, MatchOutcome;
import 'package:Highlanders/shared/branding/club_identity.dart';
import 'package:Highlanders/shared/models/club_content.dart';

const _timelineGap = 10.0;
const _timelineInset = 10.0;
const _timelineVisibleCards = 3;

class FeedMatchdayStories extends StatefulWidget {
  const FeedMatchdayStories({super.key, required this.content});

  final Future<ClubContent> content;

  @override
  State<FeedMatchdayStories> createState() => _FeedMatchdayStoriesState();
}

class _FeedMatchdayStoriesState extends State<FeedMatchdayStories> {
  static const _sectionSurface = Color(0xFF0C0C0F);
  static const _gold = Color(0xFFE4BB60);
  static const _storyTitleSize = 16.0;
  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final _pages = PageController();
  late final _timelineScroll = ScrollController();
  late _TimelineLayout _timelineLayout;
  int? _timelineDragStart;
  int _active = 0;

  void _goToStory(int index) {
    if (!_pages.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(index);
    } else {
      _pages.animateToPage(
        index,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    _timelineScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<ClubContent>(
    future: widget.content,
    builder: (context, snapshot) {
      final stories = buildMatchdayStories(snapshot.data?.fixtures ?? const []);
      if (stories.isEmpty) return const SizedBox.shrink();

      final current = _active.clamp(0, stories.length - 1);
      final matchdays = <String>{};
      final timeline =
          [
            for (final (index, story) in stories.indexed) ...[
              _TimelineEntry(story.date, story, index),
              if ((story.report ||
                      story.kickoffDate == indiaDate(DateTime.now())) &&
                  matchdays.add(
                    '${story.fixture.id}|${story.fixture.home}|${story.fixture.away}|${story.fixture.date}|${story.fixture.time}',
                  ))
                _TimelineEntry(story.kickoffDate, story, null),
            ],
          ]..sort((a, b) {
            final order = b.date.compareTo(a.date);
            return order == 0
                ? compareLatestFixtures(a.story.fixture, b.story.fixture)
                : order;
          });
      final competition = matchCompetition(stories.first.fixture);
      return Container(
        key: const ValueKey('feed-matchday-stories'),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.only(top: 20, bottom: 10),
        decoration: BoxDecoration(
          color: _sectionSurface,
          borderRadius: BorderRadius.circular(16),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (competition == 'Competition not available'
                            ? 'Matchday Stories'
                            : 'Matchday Stories · $competition')
                        .toUpperCase(),
                    style: const TextStyle(
                      color: Color(0xFFFF8A87),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: .8,
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'BEFORE. DURING. AFTER.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      height: 1.12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final single = stories.length == 1;
                return SizedBox(
                  height:
                      (constraints.maxWidth * 1.05).clamp(316.0, 490.0) +
                      (MediaQuery.textScalerOf(context).scale(_storyTitleSize) -
                                  _storyTitleSize)
                              .clamp(0.0, double.infinity) *
                          15,
                  child: single
                      ? _storyCard(stories.first, showIndicators: false)
                      : Stack(
                          fit: StackFit.expand,
                          children: [
                            PageView.builder(
                              key: const PageStorageKey(
                                'feed-matchday-story-slides',
                              ),
                              controller: _pages,
                              itemCount: stories.length,
                              allowImplicitScrolling: true,
                              onPageChanged: (index) =>
                                  _onStoryChanged(index, timeline),
                              itemBuilder: (_, index) => _storyCard(
                                stories[index],
                                showIndicators: true,
                              ),
                            ),
                            PositionedDirectional(
                              start: 11,
                              bottom: 9,
                              child: _indicators(current, stories.length),
                            ),
                          ],
                        ),
                );
              },
            ),
            const SizedBox(height: 9),
            _timelineStrip(timeline, current),
          ],
        ),
      );
    },
  );

  void _onStoryChanged(int index, List<_TimelineEntry> entries) {
    setState(() => _active = index);
    if (!_timelineScroll.hasClients ||
        !_timelineScroll.position.hasContentDimensions) {
      return;
    }
    final tileIndex = entries.indexWhere((entry) => entry.storyIndex == index);
    if (tileIndex < 0) return;
    final position = _timelineScroll.position;
    final layout = _TimelineLayout(entries, position.viewportDimension);
    final first = layout.nearestStop(position.pixels);
    if (tileIndex >= first && tileIndex < first + _timelineVisibleCards) {
      return;
    }
    final targetIndex =
        (tileIndex < first ? tileIndex : tileIndex - _timelineVisibleCards + 1)
            .clamp(0, layout.stops.length - 1);
    final target = layout.stops[targetIndex];
    if (MediaQuery.disableAnimationsOf(context)) {
      _timelineScroll.jumpTo(target);
    } else {
      _timelineScroll.animateTo(
        target,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
  }

  String _shortDate(DateTime date) => '${date.day} ${_months[date.month - 1]}';

  Widget _timelineStrip(List<_TimelineEntry> entries, int current) => SizedBox(
    height: 170,
    child: Stack(
      children: [
        const Positioned(
          top: 21,
          left: 10,
          right: 10,
          height: 1,
          child: ColoredBox(color: Color(0xFF37343C)),
        ),
        LayoutBuilder(
          builder: (context, constraints) =>
              _timelineList(entries, current, constraints.maxWidth),
        ),
      ],
    ),
  );

  Widget _timelineList(
    List<_TimelineEntry> entries,
    int current,
    double viewportWidth,
  ) {
    final layout = _timelineLayout = _TimelineLayout(entries, viewportWidth);
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification is ScrollStartNotification &&
            notification.dragDetails != null) {
          _timelineDragStart = layout.nearestStop(notification.metrics.pixels);
        } else if (notification is ScrollEndNotification) {
          _timelineDragStart = null;
        }
        return false;
      },
      child: ListView.separated(
        key: const PageStorageKey('feed-matchday-timeline-cards'),
        controller: _timelineScroll,
        scrollDirection: Axis.horizontal,
        physics: _TimelineScrollPhysics(
          readLayout: () => _timelineLayout,
          dragStart: () => _timelineDragStart,
        ),
        padding: EdgeInsetsDirectional.fromSTEB(
          _timelineInset,
          10,
          layout.trailingInset,
          11,
        ),
        itemCount: entries.length,
        separatorBuilder: (_, _) => const SizedBox(width: _timelineGap),
        itemBuilder: (_, index) {
          final width = layout.widths[index];
          return SizedBox(
            width: width,
            child: AnimatedBuilder(
              animation: _timelineScroll,
              child: _timelineCard(entries[index], current),
              builder: (context, child) {
                final position = _timelineScroll.hasClients
                    ? _timelineScroll.position
                    : null;
                final offset = position?.pixels ?? 0;
                final opacity = layout.cardOpacity(index, offset);
                return IgnorePointer(
                  ignoring: opacity < .99,
                  child: Opacity(opacity: opacity, child: child),
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _timelineCard(_TimelineEntry entry, int current) {
    final storyIndex = entry.storyIndex;
    final selected = storyIndex == current;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 23,
          child: Align(
            alignment: storyIndex == null
                ? Alignment.center
                : AlignmentDirectional.centerStart,
            child: ColoredBox(
              color: _sectionSurface,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.circle,
                      size: storyIndex == null ? 11 : 7,
                      color: selected || storyIndex == null
                          ? const Color(0xFFDB493D)
                          : const Color(0xFF77717C),
                    ),
                    if (storyIndex != null) ...[
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          _shortDate(entry.date).toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _gold,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: .8,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Expanded(
          child: storyIndex == null
              ? _matchdayTile(entry)
              : _timelineStory(entry.story, storyIndex, selected),
        ),
      ],
    );
  }

  Widget _timelineStory(MatchdayStory story, int index, bool selected) {
    final subtitle = _timelineSubtitle(story);
    return Semantics(
      selected: selected,
      child: Material(
        color: const Color(0xFF211F26),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9),
          side: BorderSide(
            color: selected ? const Color(0xFFDB493D) : const Color(0xFF39363F),
          ),
        ),
        child: InkWell(
          onTap: () {
            if (selected) {
              _openStory(story);
            } else {
              _goToStory(index);
            }
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 4,
                child: Stack(
                  key: const ValueKey('matchday-timeline-photo'),
                  fit: StackFit.expand,
                  children: [
                    _artwork(story),
                    PositionedDirectional(
                      start: 6,
                      end: 7,
                      bottom: 3,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Container(
                              key: const ValueKey('matchday-timeline-badge'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: story.report
                                    ? Colors.white
                                    : brandAccent,
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: Text(
                                story.report ? 'REPORT' : 'PREVIEW',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: story.report
                                      ? _sectionSurface
                                      : Colors.white,
                                  fontSize: 8,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: .5,
                                ),
                              ),
                            ),
                          ),
                          if (story.fixture.matchweek case final week?) ...[
                            const SizedBox(width: 4),
                            Text(
                              week.toString().padLeft(2, '0'),
                              key: const ValueKey('matchday-timeline-number'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                height: 1,
                                fontWeight: FontWeight.w900,
                                shadows: [
                                  Shadow(
                                    color: Color(0x99000000),
                                    blurRadius: 8,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 3,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 5, 8, 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (subtitle.isNotEmpty)
                        Text(
                          subtitle,
                          key: const ValueKey('matchday-timeline-subtitle'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF8E8A93),
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: .9,
                          ),
                        ),
                      const SizedBox(height: 2),
                      Flexible(
                        child: Text(
                          story.title.toUpperCase(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            height: 1.18,
                            letterSpacing: .2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Red bar under the story that is showing above, as on the website.
              AnimatedContainer(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                height: selected ? 4 : 0,
                color: const Color(0xFFDB493D),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// "MW8 · L 1–3" for reports, "MW8" for previews; the round when no matchweek.
  String _timelineSubtitle(MatchdayStory story) {
    final label = story.fixture.matchweekLabel;
    final result = story.report ? _resultText(story.fixture) : '';
    return [
      label,
      result,
    ].where((part) => part.isNotEmpty).join(' · ').toUpperCase();
  }

  (String, Color) _result(Fixture fixture) {
    if (fixture.section != 'completed' &&
        fixture.matchStatus.trim().toLowerCase() != 'completed') {
      return ('', Colors.white);
    }
    final (letter, color) = switch (getMatchOutcome(fixture)) {
      MatchOutcome.won => ('W', const Color(0xFF3CCF8E)),
      MatchOutcome.lost => ('L', const Color(0xFFFF8A87)),
      MatchOutcome.draw => ('D', _gold),
      MatchOutcome.unavailable => ('', Colors.white),
    };
    if (letter.isEmpty) return ('', color);
    final score =
        isNorthEastClub(fixture.away) && !isNorthEastClub(fixture.home)
        ? '${fixture.awayScore}–${fixture.homeScore}'
        : '${fixture.homeScore}–${fixture.awayScore}';
    return ('$letter $score', color);
  }

  String _resultText(Fixture fixture) => _result(fixture).$1;

  Widget _matchdayTile(_TimelineEntry entry) {
    final fixture = entry.story.fixture;
    final (result, color) = _result(fixture);
    final live =
        selectFeedMatch([fixture], DateTime.now(), liveOnly: true) != null;
    return Container(
      key: const ValueKey('matchday-timeline-result-card'),
      decoration: BoxDecoration(
        color: const Color(0xFF231719),
        border: Border.all(color: const Color(0xFF4B3C43)),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            'MATCHDAY',
            style: TextStyle(
              color: Color(0xFFFFA29A),
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: .7,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            _shortDate(entry.date),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          SizedBox(
            height: 32,
            child: Center(
              child: live && fixture.liveUrl.trim().isNotEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: FilledButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => LiveMatchScreen(fixture: fixture),
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFA50034),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 7),
                          minimumSize: const Size(0, 32),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: const BorderSide(color: Color(0xFFCC3D67)),
                          ),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          textStyle: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        icon: const _LivePlayIcon(),
                        label: const Text('Watch Live', maxLines: 1),
                      ),
                    )
                  : result.isNotEmpty
                  ? Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: .14),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        result,
                        style: TextStyle(
                          color: color,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    )
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  /// Current page position, including the fraction while a swipe is in progress.
  double _pagePosition(int fallback) =>
      _pages.hasClients && _pages.position.hasContentDimensions
      ? (_pages.page ?? fallback.toDouble())
      : fallback.toDouble();

  Widget _indicators(int current, int count) {
    const maxVisible = 5;
    final visible = count.clamp(1, maxVisible);
    final first = (current - 2).clamp(0, count - visible);
    return Semantics(
      label: 'Story ${current + 1} of $count',
      child: AnimatedBuilder(
        animation: _pages,
        builder: (context, _) {
          final page = _pagePosition(current);
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var index = first; index < first + visible; index++)
                _dot(index, (1 - (page - index).abs()).clamp(0.0, 1.0)),
            ],
          );
        },
      ),
    );
  }

  /// [active] is 1 for the current story and eases to 0 during a swipe.
  Widget _dot(int index, double active) => Semantics(
    button: true,
    label: 'Show story ${index + 1}',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _goToStory(index),
      // Small dots, but a finger-sized tap area around each.
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 10),
        child: Container(
          width: 7 + 16 * active,
          height: 5,
          decoration: BoxDecoration(
            color: Color.lerp(Colors.white38, Colors.white, active),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ),
    ),
  );

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  String _longDate(DateTime date) =>
      '${_weekdays[date.weekday - 1]}, ${_shortDate(date)}';

  /// "7:30 PM" from the admin's "19:30"; empty when no kickoff time is set.
  String _kickoffTime(String raw) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(raw.trim());
    if (match == null) return '';
    final hour = int.parse(match.group(1)!);
    if (hour > 23) return '';
    final twelve = hour % 12 == 0 ? 12 : hour % 12;
    return '$twelve:${match.group(2)} ${hour < 12 ? 'AM' : 'PM'}';
  }

  Widget _storyCard(MatchdayStory story, {required bool showIndicators}) {
    final fixture = story.fixture;
    final kickoff = story.kickoffDate;
    final time = _kickoffTime(fixture.time);
    final venue = fixture.venue.trim();
    final meta = story.report
        ? [
            'Matchday',
            _longDate(kickoff),
            if (venue.isNotEmpty) venue,
          ].join(' · ')
        : [
            'Live match',
            _longDate(kickoff),
            if (time.isNotEmpty) time,
          ].join(' · ');
    return Material(
      clipBehavior: Clip.antiAlias,
      color: _sectionSurface,
      child: InkWell(
        onTap: () => _openStory(story),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _storyPhoto(story),
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                14,
                10,
                14,
                showIndicators ? 40 : 14,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: brandAccent,
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      story.report ? 'MATCH REPORT' : 'MATCH PREVIEW',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.6,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    story.title.toUpperCase(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: _storyTitleSize,
                      height: 1.12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    meta.toUpperCase(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFD9B25C),
                      fontSize: 9,
                      height: 1.35,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _storyPhoto(MatchdayStory story) {
    final matchweek = story.fixture.matchweek;
    return LayoutBuilder(
      key: const ValueKey('matchday-story-photo'),
      builder: (context, constraints) => Stack(
        fit: StackFit.expand,
        children: [
          _artwork(story),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Color(0x800C0C0F),
                  Color(0xF20C0C0F),
                ],
                stops: [.3, .69, 1],
              ),
            ),
          ),
          if (matchweek != null)
            PositionedDirectional(
              end: 5,
              bottom: 1,
              child: ExcludeSemantics(
                child: Text(
                  'MW${matchweek.toString().padLeft(2, '0')}',
                  key: const ValueKey('matchday-story-ghost'),
                  textScaler: TextScaler.noScaling,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: (constraints.maxWidth * .23).clamp(44.0, 110.0),
                    height: 1,
                    fontWeight: FontWeight.w900,
                    foreground: Paint()
                      ..style = PaintingStyle.stroke
                      ..strokeWidth = 1.2
                      ..color = const Color(0x40FFFFFF),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _artwork(MatchdayStory story) => MatchStoryThumbnail(
    url: story.photoUrl,
    fallback: story.report
        ? 'assets/images/match-report-background.png'
        : 'assets/images/before_kickoff_default.png',
  );

  void _openStory(MatchdayStory story) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => story.report
          ? MatchDetailScreen(fixture: story.fixture, showReport: true)
          : MatchPreviewScreen(fixture: story.fixture, allowSample: false),
    ),
  );
}

class _LivePlayIcon extends StatefulWidget {
  const _LivePlayIcon();

  @override
  State<_LivePlayIcon> createState() => _LivePlayIconState();
}

class _LivePlayIconState extends State<_LivePlayIcon>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
    value: 1,
  );
  late final _curve = CurvedAnimation(parent: _pulse, curve: Curves.easeInOut);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.stop();
      _pulse.value = 1;
    } else {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _curve.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _curve,
    child: const Icon(Icons.play_arrow_rounded, size: 16),
    builder: (context, child) => Transform.scale(
      scale: .9 + .2 * _curve.value,
      child: Opacity(opacity: .65 + .35 * _curve.value, child: child),
    ),
  );
}

class _TimelineEntry {
  const _TimelineEntry(this.date, this.story, this.storyIndex);

  final DateTime date;
  final MatchdayStory story;
  final int? storyIndex;
}

class _TimelineLayout {
  _TimelineLayout(List<_TimelineEntry> entries, double viewportWidth) {
    final weights = [
      for (final entry in entries) entry.storyIndex == null ? 4 : 5,
    ];
    final lastStart = (entries.length - _timelineVisibleCards).clamp(
      0,
      entries.length,
    );
    var maxWeight = entries.length < _timelineVisibleCards ? 15 : 0;
    for (var start = 0; start <= lastStart; start++) {
      final weight = weights
          .skip(start)
          .take(_timelineVisibleCards)
          .fold(0, (total, weight) => total + weight);
      if (weight > maxWeight) maxWeight = weight;
    }
    final available =
        (viewportWidth -
                2 * _timelineInset -
                (_timelineVisibleCards - 1) * _timelineGap)
            .clamp(0.0, double.infinity);
    var offset = 0.0;
    final starts = <double>[];
    for (final weight in weights) {
      final width = available * weight / maxWeight;
      starts.add(offset);
      widths.add(width);
      offset += width + _timelineGap;
    }
    stops = starts.take(lastStart + 1).toList();
    final lastCardsWidth = offset - _timelineGap - stops.last;
    trailingInset = (viewportWidth - _timelineInset - lastCardsWidth).clamp(
      _timelineInset,
      double.infinity,
    );
  }

  final widths = <double>[];
  late final List<double> stops;
  late final double trailingInset;

  double cardOpacity(int index, double offset) {
    final enteringStop = index - _timelineVisibleCards + 1;
    final entering = enteringStop > 0
        ? _progress(offset, enteringStop - 1)
        : 1.0;
    final leaving = index + 1 < stops.length ? _progress(offset, index) : 0.0;
    return entering * (1 - leaving);
  }

  double _progress(double offset, int stop) =>
      ((offset - stops[stop]) / (stops[stop + 1] - stops[stop])).clamp(
        0.0,
        1.0,
      );

  int nearestStop(double offset) {
    final next = stops.indexWhere((stop) => stop >= offset);
    if (next < 0) return stops.length - 1;
    if (next == 0 || stops[next] - offset <= offset - stops[next - 1]) {
      return next;
    }
    return next - 1;
  }
}

class _TimelineScrollPhysics extends ClampingScrollPhysics {
  const _TimelineScrollPhysics({
    required this.readLayout,
    required this.dragStart,
    super.parent,
  });

  final _TimelineLayout Function() readLayout;
  final int? Function() dragStart;

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    final start = _dragStartIndex;
    if (start == null) return super.applyPhysicsToUserOffset(position, offset);
    final stops = readLayout().stops;
    final before = stops[(start - 1).clamp(0, stops.length - 1)];
    final after = stops[(start + 1).clamp(0, stops.length - 1)];
    return position.pixels - (position.pixels - offset).clamp(before, after);
  }

  int? get _dragStartIndex =>
      dragStart()?.clamp(0, readLayout().stops.length - 1);

  @override
  _TimelineScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      _TimelineScrollPhysics(
        readLayout: readLayout,
        dragStart: dragStart,
        parent: buildParent(ancestor),
      );

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final tolerance = toleranceFor(position);
    final layout = readLayout();
    final stops = layout.stops;
    var index = layout.nearestStop(position.pixels);
    final start = _dragStartIndex;
    if (start != null) {
      final movement = position.pixels - stops[start];
      final threshold = layout.widths[start] / 4;
      final direction = movement.abs() > threshold
          ? movement.sign
          : velocity.abs() > tolerance.velocity
          ? velocity.sign
          : 0.0;
      index = (start + direction.toInt()).clamp(0, stops.length - 1);
    }
    final target = stops[index];
    if ((target - position.pixels).abs() <= tolerance.distance) return null;
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      target,
      0,
      tolerance: tolerance,
    );
  }
}
