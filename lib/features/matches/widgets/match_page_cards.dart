import 'package:Highlanders/core/theme/brand_colors.dart';

import 'package:flutter/material.dart';

import 'package:Highlanders/shared/branding/club_identity.dart';
import 'package:Highlanders/features/matches/utils/match_competition.dart';
import 'package:Highlanders/features/matches/utils/feed_match_schedule.dart';
import 'package:Highlanders/shared/models/club_content.dart';
import 'package:Highlanders/features/matches/widgets/match_team_crest.dart';
import 'package:Highlanders/features/matches/widgets/hero_latest_result_card.dart'
    as result;

const matchPageRed = brandAccent;
const matchPageInk = Color(0xFF11132D);
const _muted = Color(0xFF747588);

String matchPageDate(Fixture fixture) => _formatMatchDate(fixture.date);

String _formatMatchDate(String value) {
  final date = DateTime.tryParse(value);
  if (date == null) {
    return value.isEmpty ? 'Date to be confirmed' : value;
  }
  const months = [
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
  return '${date.day} ${months[date.month - 1]}';
}

String matchPageTime(Fixture fixture) => _formatMatchTime(fixture.time);

String _formatMatchTime(String time) {
  final minutes = matchKickoffMinutes(time);
  if (minutes == null) return '';
  final hour = (minutes ~/ 60).toString().padLeft(2, '0');
  final minute = (minutes % 60).toString().padLeft(2, '0');
  return '$hour:$minute IST';
}

String _matchDateTime(Fixture fixture) => [
  matchPageDate(fixture),
  matchPageTime(fixture),
].where((value) => value.isNotEmpty).join(' \u00B7 ');

String _competition(Fixture fixture) {
  final value = matchCompetition(fixture);
  return value == 'Competition not available' ? '' : value;
}

Widget _fixtureCrest(Fixture fixture, bool home, double size) => MatchTeamCrest(
  key: ValueKey('match-page-team-logo-${home ? fixture.home : fixture.away}'),
  team: home ? fixture.home : fixture.away,
  logo: home ? fixture.homeLogo : fixture.awayLogo,
  size: size,
);

Widget _heroFixtureCrest(Fixture fixture, bool home, double width, double height) {
  // Inner bounds of the gold frames in the 1486 x 910 template.
  final centerX = home ? 332 : 1154;
  const diameter = 296;
  final team = home ? fixture.home : fixture.away;
  return Positioned(
    left: width * (centerX - diameter / 2) / 1486,
    top: height * (381 - diameter / 2) / 910,
    width: width * diameter / 1486,
    height: height * diameter / 910,
    child: ClipOval(
      child: isNorthEastClub(team)
          // The template contains a full-colour NEUFC crest in its right badge.
          // Sample the same native-resolution region on either side.
          ? FittedBox(
              fit: BoxFit.fill,
              child: SizedBox(
                width: 296,
                height: 296,
                child: Stack(
                  children: [
                    Positioned(
                      left: -1006,
                      top: -233,
                      width: 1486,
                      height: 910,
                      child: Image.asset(
                        'assets/images/match_hero_editable_artwork.webp',
                        fit: BoxFit.fill,
                        filterQuality: FilterQuality.medium,
                        semanticLabel: team,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ColoredBox(
        color: Colors.white,
        child: Center(
          child: MatchTeamCrest(
            team: team,
            logo: home ? fixture.homeLogo : fixture.awayLogo,
            size: width * 210 / 1486,
            showDisc: false,
          ),
        ),
      ),
    ),
  );
}

class MatchPageHero extends StatelessWidget {
  const MatchPageHero({
    super.key,
    required this.fixture,
    required this.onOpen,
    this.onHighlights,
    this.onWatchLive,
    this.live = false,
    this.resultLabel,
    this.showNavigationAction = true,
    this.minHeight = 0,
  });

  final Fixture fixture;
  final VoidCallback onOpen;
  final VoidCallback? onHighlights;
  final VoidCallback? onWatchLive;
  final bool live;
  final String? resultLabel;
  final bool showNavigationAction;
  final double minHeight;

  bool get _played => (resultLabel != null || fixture.played) && !live;

  Widget _label({
    required double cardWidth,
    required double cardHeight,
    required double left,
    required double top,
    required double width,
    required double height,
    required String text,
    required double fontSize,
    FontWeight fontWeight = FontWeight.w700,
    bool italic = false,
    int maxLines = 1,
    Color color = Colors.white,
  }) => Positioned(
    left: cardWidth * left,
    top: cardHeight * top,
    width: cardWidth * width,
    height: cardHeight * height,
    child: Center(
      child: Text(
        text,
        textAlign: TextAlign.center,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: fontWeight,
          fontStyle: italic ? FontStyle.italic : FontStyle.normal,
          height: .99,
          letterSpacing: fontSize * -.018,
          shadows: const [Shadow(color: Color(0xAA250511), blurRadius: 2)],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final played = _played;
    final competition = _competition(fixture);
    final venue = fixture.venue.trim().isEmpty
        ? 'Venue to be confirmed'
        : fixture.venue.trim();
    final highlights = played ? onHighlights : null;
    final watchLive = live ? onWatchLive : null;
    final showDetails = showNavigationAction && watchLive == null;
    final actionLabel = watchLive != null
        ? 'Watch Live'
        : highlights != null
        ? 'Highlights'
        : played
        ? 'Match Report'
        : 'Match Details';
    final actionCallback = watchLive ?? highlights ?? onOpen;

    return Material(
      key: ValueKey(played ? 'last-match-hero' : 'next-match-hero'),
      color: const Color(0xFF200B18),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(19)),
      child: Semantics(
        label:
            '${fixture.home} versus ${fixture.away}, ${matchPageDate(fixture)}, ${matchPageTime(fixture)}, $venue',
        button: true,
        child: InkWell(
          onTap: onOpen,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final aspectHeight = width * 910 / 1486;
              final height = minHeight > aspectHeight
                  ? minHeight
                  : aspectHeight;
              final fontUnit = width / 100;
              final buttonEnabled =
                  showDetails || watchLive != null || highlights != null;

              return SizedBox(
                width: width,
                height: height,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      'assets/images/match_hero_editable_artwork.webp',
                      fit: BoxFit.fill,
                      excludeFromSemantics: true,
                    ),
                    _heroFixtureCrest(fixture, true, width, height),
                    _heroFixtureCrest(fixture, false, width, height),
                    _label(
                      cardWidth: width,
                      cardHeight: height,
                      left: .1191117,
                      top: .0615385,
                      width: .1884253,
                      height: .0505495,
                      text: live
                          ? 'LIVE MATCH'
                          : played
                          ? (resultLabel ?? 'MATCH RESULT').toUpperCase()
                          : 'NEXT MATCH',
                      fontSize: fontUnit * 2.52,
                      fontWeight: FontWeight.w800,
                      italic: true,
                    ),
                    if (competition.isNotEmpty)
                      // The ball and divider are printed on the stadium image.
                      // Move this strip together, using the original artwork scale.
                      Positioned(
                        left: width * 1110 / 1486,
                        top: height * 20 / 910,
                        width: width * 230 / 1486,
                        height: height * 115 / 910,
                        child: Stack(
                          clipBehavior: Clip.hardEdge,
                          children: [
                            Positioned(
                              left: -width * 1180 / 1486,
                              top: -height * 20 / 910,
                              width: width,
                              height: height,
                              child: Image.asset(
                                'assets/images/match_hero_editable_artwork.webp',
                                fit: BoxFit.fill,
                                excludeFromSemantics: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (competition.isNotEmpty)
                      Positioned(
                        left: width * 1250 / 1486,
                        right: width * 12 / 1486,
                        top: height * 36 / 910,
                        height: height * 80 / 910,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: SizedBox(
                            width: width * 224 / 1486,
                            child: Text(
                              competition,
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: fontUnit * 3.1,
                                height: 1.05,
                              ),
                            ),
                          ),
                        ),
                      ),
                    _label(
                      cardWidth: width,
                      cardHeight: height,
                      left: .4623149,
                      top: .2615385,
                      width: .1372813,
                      height: .0747253,
                      text: matchPageDate(fixture),
                      fontSize: fontUnit * 4.01,
                      fontWeight: FontWeight.w700,
                    ),
                    _label(
                      cardWidth: width,
                      cardHeight: height,
                      left: .4017497,
                      top: .3604396,
                      width: .1965007,
                      height: .1164835,
                      text: played
                          ? fixture.score
                          : (matchPageTime(fixture)
                                    .replaceAll(' IST', '')
                                    .isEmpty
                                ? 'TBC'
                                : matchPageTime(fixture)
                                      .replaceAll(' IST', '')),
                      fontSize: fontUnit * 7.1,
                      fontWeight: FontWeight.w900,
                      italic: true,
                    ),
                    _label(
                      cardWidth: width,
                      cardHeight: height,
                      left: .451,
                      top: .4857143,
                      width: .092,
                      height: .0505495,
                      text: played ? 'FULL TIME' : 'IST',
                      fontSize: fontUnit * (played ? 1.83 : 2.47),
                      fontWeight: FontWeight.w800,
                      italic: true,
                    ),
                    _label(
                      cardWidth: width,
                      cardHeight: height,
                      left: .116,
                      top: .604,
                      width: .212,
                      height: .106,
                      text: fixture.home,
                      fontSize: fontUnit * 3.05,
                      fontWeight: FontWeight.w800,
                      italic: true,
                      maxLines: 2,
                    ),
                    _label(
                      cardWidth: width,
                      cardHeight: height,
                      left: .672,
                      top: .604,
                      width: .212,
                      height: .106,
                      text: fixture.away,
                      fontSize: fontUnit * 3.05,
                      fontWeight: FontWeight.w800,
                      italic: true,
                      maxLines: 2,
                    ),
                    _label(
                      cardWidth: width,
                      cardHeight: height,
                      left: .4676985,
                      top: .6549451,
                      width: .0672948,
                      height: .0835165,
                      text: 'VS',
                      fontSize: fontUnit * 4.07,
                      fontWeight: FontWeight.w900,
                      italic: true,
                      color: const Color(0xFF60031C),
                    ),
                    if (played && !buttonEnabled)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: height * .235,
                        child: ClipPath(
                          clipper: const _ReportVenueCurve(),
                          child: DecoratedBox(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFF680B2A), Color(0xFF320C1B)],
                              ),
                            ),
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(16, height * .058, 16, 0),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.location_on_outlined,
                                      size: 16, color: Colors.white),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(venue,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(color: Colors.white,
                                            fontSize: 12, height: 1.2,
                                            fontWeight: FontWeight.w500)),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (!played && !buttonEnabled)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: height * .19,
                        child: const ColoredBox(color: Color(0xFF390917)),
                      ),
                    if (!played && !buttonEnabled)
                      Positioned(
                        left: width * .07,
                        top: height * .86,
                        child: Icon(Icons.location_on_outlined,
                            color: Colors.white, size: width * .05),
                      ),
                    if (!played || buttonEnabled)
                    Positioned(
                      left: width * .1514132,
                      top: height * .8483516,
                      width: width * (buttonEnabled ? .405 : .80),
                      height: height * .0879121,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          venue,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: fontUnit * 2.65,
                            fontWeight: FontWeight.w600,
                            height: 1.12,
                            letterSpacing: fontUnit * -.035,
                            shadows: const [
                              Shadow(color: Color(0xAA250511), blurRadius: 2),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (buttonEnabled) Positioned(
                      left: width * .6386272,
                      top: height * .8417582,
                      width: width * .3055182,
                      height: height * .1076923,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: actionCallback,
                          borderRadius: BorderRadius.circular(999),
                          splashColor: matchPageRed.withValues(alpha: .14),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Padding(
                              padding: EdgeInsets.only(left: width * .0355),
                              child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        actionLabel,
                                        maxLines: 1,
                                        style: TextStyle(
                                          color: const Color(0xFF66031D),
                                          fontSize: fontUnit * 3.02,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: fontUnit * -.07,
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ReportVenueCurve extends CustomClipper<Path> {
  const _ReportVenueCurve();

  @override
  Path getClip(Size size) => Path()
    ..moveTo(0, 0)
    ..quadraticBezierTo(size.width * .5, size.height * .54, size.width, 0)
    ..lineTo(size.width, size.height)
    ..lineTo(0, size.height)
    ..close();

  @override
  bool shouldReclip(_ReportVenueCurve oldClipper) => false;
}

class MatchPageSurface extends StatelessWidget {
  const MatchPageSurface({super.key, required this.child, this.strip});
  final Widget child;
  final Color? strip;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFE9E3E8)),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        children: [
          if (strip != null)
            Positioned(
              top: 0,
              bottom: 0,
              left: 0,
              width: 3,
              child: ColoredBox(color: strip!),
            ),
          Material(type: MaterialType.transparency, child: child),
        ],
      ),
    ),
  );
}

Widget _pill(String text) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
  decoration: BoxDecoration(
    color: const Color(0xFFF9E2ED),
    borderRadius: BorderRadius.circular(20),
  ),
  child: Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: const TextStyle(
      color: matchPageRed,
      fontSize: 11,
      fontWeight: FontWeight.w600,
    ),
  ),
);

class MatchPageFixtureCard extends StatelessWidget {
  const MatchPageFixtureCard({
    super.key,
    required this.fixture,
    required this.onTap,
    this.live = false,
  });

  final Fixture fixture;
  final VoidCallback onTap;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final venue = fixture.venue.trim();
    return MatchPageSurface(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final textScale = MediaQuery.textScalerOf(context).scale(15);
                  final stackKickoff =
                      constraints.maxWidth < 280 || textScale > 18;
                  if (stackKickoff) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _kickoffPanel(stacked: true),
                        const SizedBox(height: 12),
                        _teams(),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: _teams()),
                      const SizedBox(width: 12),
                      SizedBox(width: 96, child: _kickoffPanel(stacked: false)),
                    ],
                  );
                },
              ),
              const Padding(
                padding: EdgeInsets.only(top: 12, bottom: 8),
                child: Divider(height: 1, color: Color(0xFFEFE8ED)),
              ),
              Row(
                children: [
                  const Icon(Icons.place_outlined, size: 16, color: _muted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      venue.isEmpty ? 'Venue to be confirmed' : venue,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (live) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: matchPageRed,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.circle, size: 6, color: Colors.white),
                          SizedBox(width: 4),
                          Text(
                            'LIVE',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  const ExcludeSemantics(
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      size: 17,
                      color: matchPageRed,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _teams() {
    final competition = _competition(fixture);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (competition.isNotEmpty) ...[
          Text(
            competition,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: matchPageRed,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.25,
            ),
          ),
          const SizedBox(height: 8),
        ],
        _fixtureTeam(home: true),
        const SizedBox(height: 8),
        _fixtureTeam(home: false),
      ],
    );
  }

  Widget _kickoffPanel({required bool stacked}) {
    final time = matchPageTime(fixture);
    final date = Text(
      matchPageDate(fixture),
      textAlign: stacked ? TextAlign.start : TextAlign.center,
      style: TextStyle(
        color: matchPageRed,
        fontSize: stacked ? 15 : 18,
        height: 1.15,
        fontWeight: FontWeight.w700,
      ),
    );
    final kickoffTime = Text(
      time,
      textAlign: stacked ? TextAlign.end : TextAlign.center,
      style: const TextStyle(
        color: matchPageInk,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    );
    return Ink(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8EDF1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Flex(
        direction: stacked ? Axis.horizontal : Axis.vertical,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Icon(
            Icons.calendar_today_outlined,
            color: matchPageRed,
            size: 14,
          ),
          SizedBox(width: stacked ? 8 : 0, height: stacked ? 0 : 6),
          if (stacked) Expanded(flex: 2, child: date) else date,
          if (time.isNotEmpty) ...[
            SizedBox(width: stacked ? 8 : 0, height: stacked ? 0 : 3),
            if (stacked) Flexible(child: kickoffTime) else kickoffTime,
          ],
        ],
      ),
    );
  }

  Widget _fixtureTeam({required bool home}) => Row(
    children: [
      _fixtureCrest(fixture, home, 26),
      const SizedBox(width: 9),
      Expanded(
        child: Text(
          home ? fixture.home : fixture.away,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: matchPageInk,
            fontSize: 15,
            fontWeight: FontWeight.w600,
            height: 1.2,
          ),
        ),
      ),
    ],
  );
}

class MatchPageResultCard extends StatelessWidget {
  const MatchPageResultCard({
    super.key,
    required this.fixture,
    required this.onTap,
  });
  final Fixture fixture;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final style = result.getOutcomeStyle(result.getMatchOutcome(fixture));
    final competition = _competition(fixture);
    final strip = style.label == 'LOST'
        ? const Color(0xFFE60046)
        : style.accentStrip;
    return MatchPageSurface(
      strip: strip,
      child: InkWell(
        onTap: onTap,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(child: _pill(_matchDateTime(fixture))),
                      const SizedBox(width: 8),
                      if (competition.isNotEmpty ||
                          fixture.homeAwayLabel.isNotEmpty)
                        Flexible(
                          child: _pill(
                            [
                              competition,
                              fixture.homeAwayLabel,
                            ].where((value) => value.isNotEmpty).join(' Ã‚Â· '),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _teamRow(fixture, true),
                  const SizedBox(height: 5),
                  _teamRow(fixture, false),
                  const SizedBox(height: 5),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const ImageIcon(
                        AssetImage('assets/icons/match-location.png'),
                        size: 17,
                        color: matchPageRed,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          fixture.venue.isEmpty
                              ? 'Venue not available'
                              : fixture.venue,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: _muted, fontSize: 13),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 17,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: style.bg,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          style.label,
                          style: TextStyle(
                            color: style.text,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: Divider(height: 1, color: Color(0xFFE2DEEA)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 9),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  const Text(
                    'Match Report',
                    style: TextStyle(
                      color: matchPageRed,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.arrow_forward,
                    color: matchPageRed,
                    size: 16,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _teamRow(Fixture fixture, bool home) => Row(
    children: [
      _fixtureCrest(fixture, home, 28),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          home ? fixture.home : fixture.away,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 15,
            height: 1.2,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      const SizedBox(width: 8),
      SizedBox(
        width: 46,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerEnd,
          child: Text(
            home ? fixture.homeScoreDisplay : fixture.awayScoreDisplay,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    ],
  );
}

class MatchPageRecentForm extends StatelessWidget {
  const MatchPageRecentForm({
    super.key,
    required this.fixtures,
    required this.onOpen,
  });

  final List<Fixture> fixtures;
  final ValueChanged<Fixture> onOpen;

  @override
  Widget build(BuildContext context) {
    final completed = fixtures
        .where(
          (fixture) =>
              (isNorthEastClub(fixture.home) ||
                  isNorthEastClub(fixture.away)) &&
              result.getMatchOutcome(fixture) !=
                  result.MatchOutcome.unavailable,
        )
        .toList()..sort(compareLatestFixtures);
    final recent = completed.take(5).toList();
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE9E3E8)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.trending_up, color: matchPageRed, size: 16),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Recent Form',
                  style: TextStyle(
                    color: matchPageInk,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (recent.isEmpty)
            const Text(
              'No recent results yet',
              style: TextStyle(color: _muted, fontSize: 12),
            )
          else
            Row(
              children: [
                for (var index = 0; index < recent.length; index++) ...[
                  if (index > 0) const SizedBox(width: 6),
                  Expanded(
                    child: _chip(
                      recent[index],
                      latest: index == 0,
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _chip(Fixture fixture, {required bool latest}) {
    final outcome = result.getMatchOutcome(fixture);
    final style = result.getOutcomeStyle(outcome);
    final letter = switch (outcome) {
      result.MatchOutcome.won => 'W',
      result.MatchOutcome.lost => 'L',
      _ => 'D',
    };
    return Tooltip(
      message:
          '${latest ? 'Latest: ' : ''}${style.label} Ãƒâ€šÃ‚Â· ${fixture.home} ${fixture.score} ${fixture.away}',
      excludeFromSemantics: false,
      child: Material(
        color: style.bg,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: () => onOpen(fixture),
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    letter,
                    style: TextStyle(
                      color: style.text,
                      fontSize: 15,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (latest)
                    Text(
                      'Latest',
                      style: TextStyle(
                        color: style.text,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
