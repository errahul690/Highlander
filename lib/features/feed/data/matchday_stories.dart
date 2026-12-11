import 'package:Highlanders/features/matches/utils/feed_match_schedule.dart';
import 'package:Highlanders/shared/models/club_content.dart';

List<MatchdayStory> buildMatchdayStories(Iterable<Fixture> fixtures) {
  final stories = <MatchdayStory>[];
  final unavailable = RegExp(r'cancel|postpon', caseSensitive: false);
  for (final fixture in fixtures) {
    final date = parseFixtureDate(fixture.date);
    if (date == null || unavailable.hasMatch(fixture.matchStatus)) continue;
    if (fixture.showPreview) stories.add(MatchdayStory(fixture, date, false));
    if (fixture.showReport) stories.add(MatchdayStory(fixture, date, true));
  }
  return stories..sort((a, b) {
    final order = b.date.compareTo(a.date);
    return order == 0 ? compareLatestFixtures(a.fixture, b.fixture) : order;
  });
}

class MatchdayStory {
  const MatchdayStory(this.fixture, this.kickoffDate, this.report);

  final Fixture fixture;
  final DateTime kickoffDate;
  final bool report;

  DateTime get date => kickoffDate.add(Duration(days: report ? 1 : -1));

  String get title {
    final headline = (report ? fixture.reportTitle : fixture.previewTitle)
        .trim();
    if (headline.isNotEmpty) return headline;
    final versus = report && fixture.played ? fixture.score : 'vs';
    return '${fixture.home} $versus ${fixture.away}';
  }

  String get photoUrl {
    final candidates = report
        ? [
            fixture.homeReportThumbnail,
            fixture.reportThumbnail,
            fixture.featuredImage,
            fixture.images.firstOrNull ?? '',
          ]
        : [
            fixture.previewThumbnail,
            fixture.feedThumbnail,
            fixture.previewPhotos.firstOrNull?.url ?? '',
            fixture.featuredImage,
          ];
    return candidates
            .map((url) => url.trim())
            .where((url) => url.isNotEmpty)
            .firstOrNull ??
        '';
  }
}
