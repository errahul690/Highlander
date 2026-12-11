import 'package:flutter/material.dart';

import 'package:Highlanders/core/theme/brand_colors.dart';
import 'package:Highlanders/shared/widgets/club_header.dart';
import 'package:Highlanders/shared/widgets/club_page_body.dart';

import 'package:Highlanders/shared/models/club_content.dart';
import 'package:Highlanders/features/matches/utils/match_competition.dart';

import 'package:Highlanders/features/matches/widgets/match_page_cards.dart';
import 'package:Highlanders/features/matches/widgets/match_photo_gallery.dart';
import 'package:Highlanders/features/matches/widgets/match_insights.dart';
import 'package:Highlanders/features/matches/widgets/match_highlights_player.dart';
import 'package:Highlanders/features/matches/widgets/match_highlights_source.dart';
import 'package:Highlanders/shared/widgets/story_html.dart';

class MatchReportScreen extends StatefulWidget {
  const MatchReportScreen({
    super.key,
    required this.fixture,
    this.lineups,
    this.playHighlights = false,
  });
  final Fixture fixture;
  final Widget? lineups;
  final bool playHighlights;
  @override
  State<MatchReportScreen> createState() => _MatchReportScreenState();
}

enum _ReportTab {
  report('Overview', Icons.article_outlined),
  stats('Stats', Icons.bar_chart_rounded),
  lineups('Line-ups', Icons.groups_outlined),
  timeline('Key Moments', Icons.timeline_rounded),
  photos('Photos', Icons.photo_library_outlined);

  const _ReportTab(this.label, this.icon);
  final String label;
  final IconData icon;
}

class _MatchReportScreenState extends State<MatchReportScreen> {
  late bool _playing;
  _ReportTab _selected = _ReportTab.report;
  final _scrollController = ScrollController();
  final _overviewKey = GlobalKey();
  Fixture get f => widget.fixture;

  @override
  void initState() {
    super.initState();
    final source = matchHighlightsSource(f);
    _playing = widget.playHighlights && source.isNotEmpty;
  }

  void _playHighlights() {
    setState(() => _playing = true);
    if (_scrollController.hasClients) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _scrollController.jumpTo(0);
      } else {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant MatchReportScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (matchHighlightsSource(oldWidget.fixture) != matchHighlightsSource(f)) {
      _playing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final source = matchHighlightsSource(f);
    final tabs = [
      _ReportTab.report,
      if (f.details.stats.isNotEmpty) _ReportTab.stats,
      if (widget.lineups != null &&
          (f.details.homeLineup.isNotEmpty || f.details.awayLineup.isNotEmpty))
        _ReportTab.lineups,
      if (f.details.events.isNotEmpty) _ReportTab.timeline,
      if (MatchPhotoGallery.displayImages(f.images).isNotEmpty)
        _ReportTab.photos,
    ];
    final selected = tabs.contains(_selected) ? _selected : _ReportTab.report;
    return ClubScaffold(
      scrollBehindHeader: false,
      backgroundColor: const Color(0xFFFAF9F6),
      appBar: const ClubHeader(
        title: 'Match Report',
        showBack: true,
        uppercaseTitle: false,
        showSearch: false,
        showSupport: false,
      ),
      body: DefaultTabController(
        key: ValueKey(tabs.map((tab) => tab.name).join(',')),
        length: tabs.length,
        initialIndex: tabs.indexOf(selected),
        child: CustomScrollView(
          controller: _scrollController,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              sliver: SliverToBoxAdapter(
                child: Container(
                  key: const ValueKey('match-report-card'),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: const Color(0xFF162B3D),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: _playing && source.isNotEmpty
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              constraints: const BoxConstraints(minHeight: 48),
                              padding: const EdgeInsets.only(
                                left: 12,
                                right: 4,
                              ),
                              decoration: const BoxDecoration(
                                color: Color(0xFF0C1722),
                                border: Border(
                                  bottom: BorderSide(
                                    color: Color(0xFF243442),
                                    width: .5,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.play_circle_outline_rounded,
                                    color: Color(0xFFEC424B),
                                    size: 16,
                                  ),
                                  const SizedBox(width: 7),
                                  const Expanded(
                                    child: Text(
                                      'Highlights',
                                      style: TextStyle(
                                        color: Color(0xFFF1F4F7),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    key: const ValueKey(
                                      'close-match-highlights',
                                    ),
                                    tooltip: 'Close highlights',
                                    constraints: const BoxConstraints.tightFor(
                                      width: 48,
                                      height: 48,
                                    ),
                                    padding: EdgeInsets.zero,
                                    style: IconButton.styleFrom(
                                      backgroundColor: const Color(0xFF25313D),
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    color: Colors.white,
                                    onPressed: () =>
                                        setState(() => _playing = false),
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 16,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            MatchHighlightsPlayer(
                              key: ValueKey(source),
                              source: source,
                            ),
                          ],
                        )
                      : Builder(builder: _hero),
                ),
              ),
            ),
            PinnedHeaderSliver(child: _tabBar(tabs, selected)),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              sliver: SliverToBoxAdapter(child: _tabContent(selected)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _overview() {
    final summary = f.summary.trim();
    final title = f.reportTitle.trim();
    final competition = matchCompetition(f);
    final showCompetition = competition != 'Competition not available';
    final report = f.report.trim();
    final showReport =
        storyHasText(report) && report != summary && report != title;
    if (!showCompetition && title.isEmpty && summary.isEmpty && !showReport) {
      return const Center(child: Text('Match report not available yet.'));
    }

    return Container(
      key: const ValueKey('match-report-overview'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE7E2DC)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showCompetition)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                competition,
                style: const TextStyle(
                  color: brandAccent,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          Semantics(
            header: true,
            child: Text(
              title.isEmpty ? 'Match overview' : title,
              style: const TextStyle(
                fontSize: 21,
                height: 1.24,
                fontWeight: FontWeight.w700,
                letterSpacing: -.2,
                color: Color(0xFF172433),
              ),
            ),
          ),
          if (summary.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 9, 12, 3),
              decoration: BoxDecoration(
                color: const Color(0xFFFAF7F6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFF0E5E7)),
              ),
              child: StoryHtml(
                html: summary,
                paragraphSpacing: 6,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.5,
                  fontWeight: FontWeight.w400,
                  color: Color(0xFF2C3848),
                ),
              ),
            ),
          ],
          if (showReport) ...[
            const SizedBox(height: 16),
            _sectionHeading('Full Report'),
            const SizedBox(height: 8),
            StoryHtml(
              html: report,
              omitLeadingHeading: title,
              paragraphSpacing: 10,
              style: const TextStyle(
                fontSize: 15.5,
                height: 1.48,
                color: Color(0xFF293340),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sectionHeading(String title) => Semantics(
    header: true,
    child: Text(
      title,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: Color(0xFF172433),
      ),
    ),
  );

  Widget _tabBar(List<_ReportTab> tabs, _ReportTab selected) => ColoredBox(
    color: const Color(0xFFFAF9F6),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFE9E0E5)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(3, 2, 3, 0),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final textScaler = MediaQuery.textScalerOf(context);
              const labelSize = 12.0;
              const labelStyle = TextStyle(
                fontSize: labelSize,
                fontWeight: FontWeight.w700,
              );
              final measure = TextPainter(
                textDirection: Directionality.of(context),
                textScaler: textScaler,
                maxLines: 1,
              );
              var itemWidth = 48.0;
              for (final tab in tabs) {
                measure.text = TextSpan(
                  text: tab.label,
                  style: DefaultTextStyle.of(context).style.merge(labelStyle),
                );
                measure.layout();
                itemWidth = (measure.width + 12)
                    .clamp(itemWidth, double.infinity)
                    .toDouble();
              }
              measure.dispose();
              final scrollable = constraints.maxWidth < tabs.length * itemWidth;
              return TabBar(
                isScrollable: scrollable,
                tabAlignment: scrollable
                    ? TabAlignment.start
                    : TabAlignment.fill,
                labelPadding: EdgeInsets.symmetric(
                  horizontal: scrollable ? 12 : 5,
                ),
                labelColor: const Color(0xFF780022),
                unselectedLabelColor: const Color(0xFF586675),
                labelStyle: labelStyle,
                unselectedLabelStyle: const TextStyle(
                  fontSize: labelSize,
                  fontWeight: FontWeight.w600,
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                indicatorPadding: const EdgeInsets.symmetric(horizontal: 12),
                indicator: const UnderlineTabIndicator(
                  borderSide: BorderSide(color: brandAccent, width: 2.5),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(3)),
                ),
                dividerHeight: 0,
                onTap: (index) => setState(() => _selected = tabs[index]),
                tabs: [
                  for (final tab in tabs)
                    Tab(
                      key: ValueKey('match-report-tab-${tab.name}'),
                      height: 46 + textScaler.scale(labelSize) * 1.2,
                      iconMargin: const EdgeInsets.only(bottom: 1),
                      icon: Container(
                        width: 32,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: tab == selected
                              ? const Color(0xFFF8EAF0)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(tab.icon, size: 18),
                      ),
                      text: tab.label,
                    ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
  Widget _tabContent(_ReportTab selected) => switch (selected) {
    _ReportTab.report => KeyedSubtree(key: _overviewKey, child: _overview()),
    _ReportTab.stats => _tabCard(
      'Match stats',
      Column(
        children: [
          for (final stat in f.details.stats)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: MatchStatComparison(stat: stat),
            ),
        ],
      ),
    ),
    _ReportTab.lineups => _tabCard('Line-ups', widget.lineups!),
    _ReportTab.timeline => _tabCard(
      'Key Moments',
      MatchTimeline(fixture: f),
    ),
    _ReportTab.photos => _tabCard(null, MatchPhotoGallery(images: f.images)),
  };

  Widget _tabCard(String? title, Widget child) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFE7E2DC)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null) ...[
          _sectionHeading(title),
          const SizedBox(height: 12),
        ],
        child,
      ],
    ),
  );

  void _showReport(BuildContext tabContext) {
    if (_selected != _ReportTab.report) {
      setState(() => _selected = _ReportTab.report);
      DefaultTabController.of(tabContext).animateTo(0);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final section = _overviewKey.currentContext;
      if (!mounted || section == null) return;
      Scrollable.ensureVisible(
        section,
        alignment: .12,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  Widget _hero(BuildContext tabContext) => MatchPageHero(
    key: const ValueKey('match-report-hero'),
    fixture: f,
    resultLabel: 'Result',
    onOpen: () => _showReport(tabContext),
    showNavigationAction: false,
    minHeight: 210,
    onHighlights:
        matchHighlightsSource(f).isNotEmpty
        ? _playHighlights
        : null,
  );
}
