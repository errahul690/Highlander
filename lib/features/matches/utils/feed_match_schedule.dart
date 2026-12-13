import 'package:Highlanders/shared/models/club_content.dart';

enum FeedMatchPhase { upcoming, preview, live, report }

class FeedMatchSelection {
  const FeedMatchSelection(this.fixture, this.phase);
  final Fixture fixture;
  final FeedMatchPhase phase;
}

DateTime indiaDate(DateTime now) {
  final india = now.toUtc().add(const Duration(hours: 5, minutes: 30));
  return DateTime.utc(india.year, india.month, india.day);
}

int? matchKickoffMinutes(String time) {
  final match = RegExp(
    r'^(\d{1,2}):(\d{2})(?:\s*(AM|PM))?(?:\s*IST)?$',
    caseSensitive: false,
  ).firstMatch(time.trim());
  if (match == null) return null;
  final hour = int.parse(match[1]!);
  final minute = int.parse(match[2]!);
  final meridiem = match[3]?.toUpperCase();
  if (minute > 59 || (meridiem == null ? hour > 23 : hour < 1 || hour > 12)) {
    return null;
  }
  final hour24 = meridiem == null
      ? hour
      : hour % 12 + (meridiem == 'PM' ? 12 : 0);
  return hour24 * 60 + minute;
}

DateTime? parseFixtureDate(String str) {
  final trimmed = str.trim();
  if (trimmed.isEmpty) return null;

  if (RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(trimmed)) {
    final iso = trimmed.substring(0, 10);
    final date = DateTime.tryParse('${iso}T00:00:00Z');
    return date?.toIso8601String().substring(0, 10) == iso ? date : null;
  }

  const monthMap = {
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'aug': 8,
    'sep': 9,
    'oct': 10,
    'nov': 11,
    'dec': 12,
  };

  final match = RegExp(r'(\d{1,2})\s+([a-zA-Z]{3})\s+(\d{4})')
      .firstMatch(trimmed);
  if (match != null) {
    final day = int.tryParse(match.group(1)!) ?? 1;
    final mon = monthMap[match.group(2)!.toLowerCase()];
    if (mon == null) return null;
    final yr = int.parse(match.group(3)!);
    final date = DateTime.utc(yr, mon, day);
    return date.month == mon && date.day == day ? date : null;
  }
  return null;
}

int compareLatestFixtures(Fixture a, Fixture b) {
  final first = parseFixtureDate(a.date);
  final second = parseFixtureDate(b.date);
  if (first == null) return second == null ? 0 : 1;
  if (second == null) return -1;
  final byDate = second.compareTo(first);
  if (byDate != 0) return byDate;
  return (matchKickoffMinutes(b.time) ?? -1)
      .compareTo(matchKickoffMinutes(a.time) ?? -1);
}

FeedMatchSelection? selectFeedMatch(
  List<Fixture> fixtures,
  DateTime now, {
  bool liveOnly = false,
}) {
  final today = indiaDate(now);
  final choices = <(int, Fixture, FeedMatchPhase)>[];
  for (final fixture in fixtures) {
    if ([
      'cancelled',
      'postponed',
    ].contains(fixture.matchStatus.trim().toLowerCase())) {
      continue;
    }
    // Home stories are published by admin, independently of kickoff or stage.
    final status = fixture.matchStatus.trim().toLowerCase();
    final stage = fixture.journeyStage.trim().toLowerCase();
    final section = fixture.section.trim().toLowerCase();
    final completed =
        stage == 'report' ||
        section == 'completed' ||
        [
          'completed',
          'finished',
          'full time',
          'full-time',
          'ft',
        ].contains(status);
    if (fixture.showReport) {
      choices.add((2, fixture, FeedMatchPhase.report));
      continue;
    }
    if (!completed &&
        (stage == 'live' || section == 'live' || status == 'live')) {
      choices.add((0, fixture, FeedMatchPhase.live));
      continue;
    }
    if (fixture.showPreview) {
      choices.add((1, fixture, FeedMatchPhase.preview));
      continue;
    }
    if (completed) continue;
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(fixture.date)) continue;
    final date = DateTime.tryParse('${fixture.date}T00:00:00Z');
    if (date == null ||
        date.toIso8601String().substring(0, 10) != fixture.date) {
      continue;
    }
    final day = date.difference(today).inDays;
    final validTime = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$')
        .hasMatch(fixture.time);
    final kickoff = validTime
        ? DateTime.tryParse('${fixture.date}T${fixture.time}:00+05:30')
        : null;
    if (kickoff == null) {
      if (day >= 0) {
        choices.add((3, fixture, FeedMatchPhase.upcoming));
      }
      continue;
    }
    final remaining = kickoff.difference(now);
    if (remaining > Duration.zero) {
      choices.add((3, fixture, FeedMatchPhase.upcoming));
    } else if (remaining > const Duration(hours: -6)) {
      // A source-confirmed final result, rather than the clock, ends the live stage.
      choices.add((0, fixture, FeedMatchPhase.live));
    }
  }
  if (liveOnly) {
    choices.removeWhere((choice) => choice.$3 != FeedMatchPhase.live);
  }
  choices.sort((a, b) {
    final rank = a.$1.compareTo(b.$1);
    if (rank != 0) return rank;
    final chronological = '${a.$2.date} ${a.$2.time} ${a.$2.home} ${a.$2.away}'
        .compareTo('${b.$2.date} ${b.$2.time} ${b.$2.home} ${b.$2.away}');
    return a.$3 == FeedMatchPhase.report ? -chronological : chronological;
  });
  return choices.isEmpty
      ? null
      : FeedMatchSelection(choices.first.$2, choices.first.$3);
}

FeedMatchPhase fixturePhase(Fixture fixture, DateTime now) {
  final manual = {
    'upcoming': FeedMatchPhase.upcoming,
    'preview': FeedMatchPhase.preview,
    'live': FeedMatchPhase.live,
    'report': FeedMatchPhase.report,
  }[fixture.journeyStage];
  if (manual != null) return manual;
  if (fixture.section == 'completed' || fixture.played) {
    return FeedMatchPhase.report;
  }
  if (fixture.section.toLowerCase() == 'live' ||
      fixture.matchStatus.trim().toLowerCase() == 'live') {
    return FeedMatchPhase.live;
  }
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(fixture.date)) {
    return FeedMatchPhase.upcoming;
  }
  final validTime = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(fixture.time);
  final kickoff = validTime
      ? DateTime.tryParse('${fixture.date}T${fixture.time}:00+05:30')
      : null;
  if (kickoff == null) return FeedMatchPhase.upcoming;
  final remaining = kickoff.difference(now);
  if (remaining > Duration.zero) return FeedMatchPhase.upcoming;
  if (remaining > const Duration(hours: -6)) return FeedMatchPhase.live;
  return FeedMatchPhase.upcoming;
}

String feedMatchThumbnail(
  Fixture fixture,
  FeedMatchPhase phase,
  String defaultThumbnail,
) {
  final specific = switch (phase) {
    FeedMatchPhase.upcoming => fixture.feedThumbnail,
    FeedMatchPhase.preview => fixture.previewThumbnail,
    FeedMatchPhase.report => fixture.reportThumbnail,
    FeedMatchPhase.live =>
      fixture.liveThumbnail.isNotEmpty
          ? fixture.liveThumbnail
          : 'assets/images/matchday_live_default.png',
  };
  return specific.isNotEmpty ? specific : defaultThumbnail;
}
