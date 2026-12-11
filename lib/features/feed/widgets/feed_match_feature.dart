import 'package:Highlanders/core/theme/brand_colors.dart';
import 'package:Highlanders/shared/widgets/story_html.dart';

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:Highlanders/core/media/media_cache.dart';
import 'package:Highlanders/features/matches/utils/feed_match_schedule.dart';
import 'package:Highlanders/shared/models/club_content.dart';
import 'package:Highlanders/features/matches/screens/match_detail_screen.dart';
import 'package:Highlanders/features/matches/screens/matches_screen.dart';
import 'package:Highlanders/features/matches/screens/match_preview_screen.dart';
import 'package:Highlanders/features/matches/screens/match_report_screen.dart';
import 'package:Highlanders/core/theme/theme.dart';
import 'package:Highlanders/shared/widgets/club_crest.dart';
import 'package:Highlanders/features/feed/widgets/feed_match_report_card.dart';
import 'package:Highlanders/features/matches/widgets/match_page_cards.dart';
import 'package:Highlanders/features/matches/widgets/match_card_veil.dart';
import 'package:Highlanders/features/matches/widgets/watch_live_sheet.dart';

class FeedMatchFeature extends StatefulWidget {
  const FeedMatchFeature({super.key, required this.content, this.now});
  final Future<ClubContent> content;
  final DateTime? now;
  @override
  State<FeedMatchFeature> createState() => _FeedMatchFeatureState();
}

class _FeedMatchFeatureState extends State<FeedMatchFeature> {
  Timer? _dayCheck;
  @override
  void initState() {
    super.initState();
    _dayCheck = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _dayCheck?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<ClubContent>(
    future: widget.content,
    builder: (context, snapshot) {
      final content = snapshot.data;
      if (content == null) return const SizedBox.shrink();
      final selection = selectFeedMatch(
        content.fixtures,
        widget.now ?? DateTime.now(),
      );
      if (selection == null) return const SizedBox.shrink();
      final f = selection.fixture;
      final phase = selection.phase;
      if (phase == FeedMatchPhase.report) {
        return FeedMatchReportCard(
          fixture: f,
          background: MatchStoryThumbnail(
            url: f.reportThumbnail,
            fallback: 'assets/images/match-report-background.png',
          ),
          onReadReport: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => MatchReportScreen(fixture: f)),
          ),
          onViewAll: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const MatchesScreen())),
        );
      }
      final thumbnail = feedMatchThumbnail(
        f,
        phase,
        content.defaultMatchThumbnail,
      );
      final image = MatchStoryThumbnail(
        url: thumbnail,
        fallback: phase == FeedMatchPhase.live
            ? 'assets/images/matchday_live_default.png'
            : content.defaultMatchThumbnail,
      );
      if (phase == FeedMatchPhase.upcoming) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: MatchPageHero(
            fixture: f,
            onOpen: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => MatchDetailScreen(fixture: f)),
            ),
          ),
        );
      }
      if (phase == FeedMatchPhase.preview) {
        return _BeforeKickoffCard(
          fixture: f,
          image: MatchStoryThumbnail(
            url: f.previewThumbnail.isNotEmpty
                ? f.previewThumbnail
                : 'assets/images/before_kickoff_default.png',
            fallback: 'assets/images/before_kickoff_default.png',
          ),
          onOpen: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => f.previewContent.trim().isEmpty
                  ? MatchDetailScreen(fixture: f)
                  : MatchPreviewScreen(fixture: f),
            ),
          ),
        );
      }
      return Padding(
        key: const ValueKey('feed-match-live'),
        padding: const EdgeInsets.only(bottom: 6),
        child: Column(
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Matchday LIVE',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF191B24),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const MatchesScreen()),
                  ),
                  child: const Text(
                    'View all →',
                    style: TextStyle(color: brandAccent),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: Material(
                color: const Color(0xFF25392F),
                child: InkWell(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => MatchDetailScreen(fixture: f),
                    ),
                  ),
                  child: AspectRatio(
                    aspectRatio: 1.61,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        image,
                        MatchCardVeil(
                          opacityOverride: f.liveOverlay == null
                              ? null
                              : f.liveOverlay! / 100,
                        ),
                        Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEF232B),
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    child: const Row(
                                      children: [
                                        Icon(
                                          Icons.circle,
                                          color: Colors.white,
                                          size: 7,
                                        ),
                                        SizedBox(width: 5),
                                        Text(
                                          'Live',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  // const SizedBox(width: 8),
                                  // Expanded(
                                  //   child: Text(
                                  //     [
                                  //       f.heading,
                                  //       f.venue,
                                  //     ].where((s) => s.isNotEmpty).join(' · '),
                                  //     maxLines: 1,
                                  //     overflow: TextOverflow.ellipsis,
                                  //     textAlign: TextAlign.right,
                                  //     style: const TextStyle(
                                  //       color: Colors.white,
                                  //       fontSize: 11,
                                  //     ),
                                  //   ),
                                  // ),
                                ],
                              ),
                              const Spacer(),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: _LiveTeam(
                                      name: f.home,
                                      logo: f.homeLogo,
                                      background: logoDisc(
                                        f.homeLogoBackground,
                                        home: true,
                                      ),
                                    ),
                                  ),
                                  const Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    child: SizedBox(
                                      height: 54,
                                      child: Center(
                                        child: Text(
                                          'VS',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 25,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: _LiveTeam(
                                      name: f.away,
                                      logo: f.awayLogo,
                                      background: logoDisc(
                                        f.awayLogoBackground,
                                        home: false,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const Spacer(),
                              _LiveAction(
                                watch: f.liveUrl.isNotEmpty,
                                onTap: () => f.liveUrl.isEmpty
                                    ? Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              MatchDetailScreen(fixture: f),
                                        ),
                                      )
                                    : showWatchLiveSheet(context, f),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _BeforeKickoffCard extends StatelessWidget {
  const _BeforeKickoffCard({
    required this.fixture,
    required this.image,
    required this.onOpen,
  });
  final Fixture fixture;
  final Widget image;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final title = fixture.previewTitle.trim().isEmpty
        ? '${fixture.home} vs ${fixture.away}'
        : fixture.previewTitle.trim();
    final when = [
      fixture.date,
      if (fixture.time.trim().isNotEmpty) '${fixture.time} IST',
    ].where((item) => item.trim().isNotEmpty).join(' · ');
    final venue = fixture.venue.trim();
    return Container(
      key: const ValueKey('feed-match-preview'),
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFE5F4FD),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Before Kick-Off',
            style: TextStyle(
              fontFamily: clubFontFamily,
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Color(0xFF15263C),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 2, bottom: 12),
            child: Text(
              'The build-up to matchday',
              style: TextStyle(
                fontFamily: clubFontFamily,
                color: Color(0xFF748397),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(width: 124, child: image),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'MATCH PREVIEW',
                                style: TextStyle(
                                  fontFamily: clubFontFamily,
                                  fontSize: 10,
                                  letterSpacing: 0.3,
                                  color: brandAccent,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: clubFontFamily,
                                  fontSize: 14,
                                  height: 1.25,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF14253D),
                                ),
                              ),
                              if (fixture.previewDescription
                                  .trim()
                                  .isNotEmpty) ...[
                                const SizedBox(height: 4),
                                StoryHtml(
                                  html: fixture.previewDescription.trim(),
                                  maxLines: 2,
                                  style: const TextStyle(
                                    fontFamily: clubFontFamily,
                                    fontSize: 12,
                                    height: 1.35,
                                    fontWeight: FontWeight.w500,
                                    color: Color(0xFF748397),
                                  ),
                                ),
                              ],
                              if (when.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                _PreviewMeta(
                                  icon: Icons.schedule_outlined,
                                  text: when,
                                ),
                              ],
                              if (venue.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                _PreviewMeta(
                                  icon: Icons.location_on_outlined,
                                  text: venue,
                                ),
                              ],
                              const SizedBox(height: 8),
                              const Text(
                                'Read Preview →',
                                style: TextStyle(
                                  fontFamily: clubFontFamily,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: brandAccent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewMeta extends StatelessWidget {
  const _PreviewMeta({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 13, color: const Color(0xFF8B93A2)),
      const SizedBox(width: 4),
      Expanded(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: clubFontFamily,
            fontSize: 12,
            height: 1.2,
            fontWeight: FontWeight.w500,
            color: Color(0xFF5C6B7E),
          ),
        ),
      ),
    ],
  );
}

class _LiveAction extends StatelessWidget {
  const _LiveAction({required this.watch, required this.onTap});
  final bool watch;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          height: 36,
          padding: const EdgeInsets.fromLTRB(5, 0, 14, 0),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            boxShadow: const [
              BoxShadow(
                color: Color(0x40000000),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: brandAccent,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  watch ? Icons.play_arrow_rounded : Icons.sensors,
                  color: Colors.white,
                  size: watch ? 18 : 15,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                watch ? 'Watch Live' : 'Follow match',
                style: const TextStyle(
                  color: Color(0xFF191B24),
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LiveTeam extends StatelessWidget {
  const _LiveTeam({
    required this.name,
    required this.logo,
    this.background = ClubCrest.homeBackground,
  });
  final String name, logo;
  final Color background;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(
        height: 54,
        child:
            name
                .toLowerCase()
                .replaceAll(RegExp(r'[^a-z0-9]'), '')
                .contains('keralablasters')
            ? Container(
                width: 42,
                color: const Color(0xFF103573),
                child: ColorFiltered(
                  colorFilter: const ColorFilter.mode(
                    Color(0xFFFFE21D),
                    BlendMode.srcIn,
                  ),
                  child: Image.asset(
                    'assets/images/kerala-blasters-logo.png',
                    fit: BoxFit.contain,
                  ),
                ),
              )
            : ClubCrest(
                team: name,
                logo: logo,
                size: 52,
                background: background,
              ),
      ),
      const SizedBox(height: 6),
      Text(
        RegExp(
              r'north\s*east|neufc|highlander',
              caseSensitive: false,
            ).hasMatch(name)
            ? 'NorthEast\nUnited FC'
            : name.toLowerCase().contains('kerala')
            ? 'Kerala\nBlasters'
            : name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 15,
          height: 1.2,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );
}

class MatchStoryThumbnail extends StatefulWidget {
  const MatchStoryThumbnail({
    super.key,
    required this.url,
    required this.fallback,
    this.cache,
  });

  final String url, fallback;
  final MediaCache? cache;

  @override
  State<MatchStoryThumbnail> createState() => _MatchStoryThumbnailState();
}

class _MatchStoryThumbnailState extends State<MatchStoryThumbnail> {
  MediaCache get _cache => widget.cache ?? MediaCache.instance;
  Future<Uint8List?>? _photo;
  static const _empty = ColoredBox(color: Color(0xFF33483F));

  @override
  void initState() {
    super.initState();
    _cache.generation.addListener(_reload);
    _load();
  }

  @override
  void didUpdateWidget(covariant MatchStoryThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cache != widget.cache) {
      (oldWidget.cache ?? MediaCache.instance).generation.removeListener(
        _reload,
      );
      _cache.generation.addListener(_reload);
    }
    if (oldWidget.url != widget.url || oldWidget.cache != widget.cache) {
      _load();
    }
  }

  @override
  void dispose() {
    _cache.generation.removeListener(_reload);
    super.dispose();
  }

  void _reload() => setState(_load);

  void _load() {
    final url = widget.url;
    _photo = url.isEmpty || url.startsWith('assets/')
        ? null
        : _cache.ensure(url);
  }

  Widget _asset(String path, Widget fallback) => Image.asset(
    path,
    fit: BoxFit.cover,
    errorBuilder: (_, error, stack) => fallback,
  );

  Widget _placeholder() => widget.fallback.startsWith('assets/')
      ? _asset(widget.fallback, _empty)
      : _empty;

  Widget _fallback() {
    if (widget.fallback.isEmpty || widget.fallback == widget.url) return _empty;
    if (widget.fallback.startsWith('assets/')) return _placeholder();
    return MatchStoryThumbnail(
      url: widget.fallback,
      fallback: '',
      cache: _cache,
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = widget.url;
    if (url.isEmpty) return _fallback();
    if (url.startsWith('assets/')) return _asset(url, _fallback());
    return FutureBuilder<Uint8List?>(
      key: ValueKey((url, _cache, _cache.generation.value)),
      future: _photo,
      initialData: _cache.bytesFor(url),
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null) {
          return snapshot.connectionState == ConnectionState.done
              ? _fallback()
              : _placeholder();
        }
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          frameBuilder: (_, child, frame, synchronouslyLoaded) =>
              synchronouslyLoaded || frame != null ? child : _placeholder(),
          errorBuilder: (_, error, stack) => _fallback(),
        );
      },
    );
  }
}
