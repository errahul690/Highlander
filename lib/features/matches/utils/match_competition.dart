import 'package:Highlanders/shared/models/club_content.dart';

String upcomingFixtureTag(Fixture fixture) {
  final competition = matchCompetition(fixture);
  return [
    if (competition != 'Competition not available' && competition.isNotEmpty)
      competition,
    fixture.homeAwayLabel,
  ].where((part) => part.isNotEmpty).join(' · ');
}

String matchCompetition(Fixture fixture) {
  final competition = fixture.competition.trim();
  if (competition.isNotEmpty) return competition;

  final heading = fixture.heading.trim();
  final lowerHeading = heading.toLowerCase();
  if ([
    fixture.previewTitle,
    fixture.reportTitle,
  ].any((title) => title.trim().toLowerCase() == lowerHeading)) {
    return 'Competition not available';
  }
  // Older records sometimes store the fixture title in the competition field.
  // Do not repeat the teams above the same teams, or guess a league for them.
  if (heading.isEmpty ||
      RegExp(
        r'\bvs?\.?\s|\bversus\b|\bagainst\b',
        caseSensitive: false,
      ).hasMatch(heading)) {
    return 'Competition not available';
  }
  return heading;
}
