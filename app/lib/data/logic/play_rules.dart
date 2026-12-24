// The rules of the Play tab as plain Dart: which pitches match a search, how a
// day is split for the slot picker, what a player pays, whether a score is
// valid. No Flutter, so they are tested directly and can move to the server.

import 'package:ajdabiya_play/data/logic/search_rules.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';

// ------------------------------------------------------------------ venues --

enum VenueSort { recommended, nearest, cheapest, topRated }

class VenueFilter {
  const VenueFilter({
    this.type,
    this.surface,
    this.maxPrice,
    this.favoritesOnly = false,
    this.sort = VenueSort.recommended,
  });

  final VenueType? type;
  final PitchSurface? surface;
  final int? maxPrice;
  final bool favoritesOnly;
  final VenueSort sort;

  /// Anything narrowing the list (the sort order does not).
  bool get active => type != null || surface != null || maxPrice != null || favoritesOnly;

  VenueFilter copyWith({
    VenueType? type,
    PitchSurface? surface,
    int? maxPrice,
    bool? favoritesOnly,
    VenueSort? sort,
    bool clearType = false,
    bool clearSurface = false,
    bool clearMaxPrice = false,
  }) => VenueFilter(
    type: clearType ? null : (type ?? this.type),
    surface: clearSurface ? null : (surface ?? this.surface),
    maxPrice: clearMaxPrice ? null : (maxPrice ?? this.maxPrice),
    favoritesOnly: favoritesOnly ?? this.favoritesOnly,
    sort: sort ?? this.sort,
  );
}

/// The pitches that match [query] and [filter], in the order [filter] asks
/// for. A search is by name or neighbourhood in either language.
List<Venue> filterVenues(
  Iterable<Venue> venues,
  VenueFilter filter, {
  String query = '',
  required bool Function(Venue) isFavorite,
  required double Function(Venue) ratingOf,
}) {
  final List<String> tokens = queryTokens(query);
  final List<(Venue, int)> kept = <(Venue, int)>[];
  for (final Venue v in venues) {
    if (filter.type != null && v.type != filter.type) {
      continue;
    }
    if (filter.surface != null && v.surface != filter.surface) {
      continue;
    }
    if (filter.maxPrice != null && v.pricePerHour > filter.maxPrice!) {
      continue;
    }
    if (filter.favoritesOnly && !isFavorite(v)) {
      continue;
    }
    int score = 1;
    if (tokens.isNotEmpty) {
      score = matchScore(tokens, <String>[v.name.ar, v.name.en, v.district.ar, v.district.en]);
      if (score == 0) {
        continue;
      }
    }
    kept.add((v, score));
  }

  int byName(Venue a, Venue b) => a.name.en.compareTo(b.name.en);
  int compare((Venue, int) x, (Venue, int) y) {
    final Venue a = x.$1;
    final Venue b = y.$1;
    // While searching, the best text match leads; the chosen sort breaks ties.
    if (tokens.isNotEmpty && x.$2 != y.$2) {
      return y.$2.compareTo(x.$2);
    }
    final int primary = switch (filter.sort) {
      VenueSort.recommended => ratingOf(b).compareTo(ratingOf(a)),
      VenueSort.nearest => a.distanceKm.compareTo(b.distanceKm),
      VenueSort.cheapest => a.pricePerHour.compareTo(b.pricePerHour),
      VenueSort.topRated => ratingOf(b).compareTo(ratingOf(a)),
    };
    if (primary != 0) {
      return primary;
    }
    final int byDistance = a.distanceKm.compareTo(b.distanceKm);
    return byDistance != 0 ? byDistance : byName(a, b);
  }

  kept.sort(compare);
  return <Venue>[for (final (Venue, int) k in kept) k.$1];
}

// ------------------------------------------------------------------- slots --

/// The days a pitch can be booked, starting today (midnight each).
List<DateTime> bookableDays(DateTime now, {int count = 14}) => <DateTime>[
  for (int i = 0; i < count; i++) DateTime(now.year, now.month, now.day + i),
];

enum DayPart { morning, afternoon, evening, night }

/// Morning 5–12, afternoon 12–17, evening 17–21, night 21–5.
DayPart dayPartOf(DateTime t) {
  final int h = t.hour;
  if (h >= 5 && h < 12) {
    return DayPart.morning;
  }
  if (h >= 12 && h < 17) {
    return DayPart.afternoon;
  }
  if (h >= 17 && h < 21) {
    return DayPart.evening;
  }
  return DayPart.night;
}

/// [items] split by part of the day, in the order of the day, without empty
/// parts. Inside a part the original order is kept.
List<(DayPart, List<T>)> groupByDayPart<T>(Iterable<T> items, DateTime Function(T) timeOf) {
  final Map<DayPart, List<T>> parts = <DayPart, List<T>>{};
  for (final T item in items) {
    parts.putIfAbsent(dayPartOf(timeOf(item)), () => <T>[]).add(item);
  }
  return <(DayPart, List<T>)>[
    for (final DayPart p in DayPart.values)
      if (parts[p] != null) (p, parts[p]!),
  ];
}

/// "04:59": what is left of a hold, never below zero.
String countdownText(Duration left) {
  final int total = left.isNegative ? 0 : left.inSeconds;
  final String m = (total ~/ 60).toString().padLeft(2, '0');
  final String s = (total % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

// ----------------------------------------------------------------- matches --

/// What each player pays so the pitch is covered: the total split between the
/// players the pitch needs, rounded up to a whole dinar.
int costPerPlayer(int total, int players) => players <= 0 ? total : (total / players).ceil();

const int kMaxScore = 99;

bool validScore(int? a, int? b) =>
    a != null && b != null && a >= 0 && b >= 0 && a <= kMaxScore && b <= kMaxScore;

// ------------------------------------------------------------------- teams --

const int kTeamNameMin = 3;
const int kTeamNameMax = 24;

bool validTeamName(String name) {
  final int n = name.trim().runes.length;
  return n >= kTeamNameMin && n <= kTeamNameMax;
}

/// A short tag for a crest: the first letter of up to three words, or the
/// first three letters of a single word.
String shortNameFrom(String name) {
  final List<String> words = name.trim().split(RegExp(r'\s+')).where((String w) => w.isNotEmpty).toList();
  if (words.isEmpty) {
    return '';
  }
  final List<int> runes = words.length == 1
      ? words.first.runes.take(3).toList()
      : words.take(3).map((String w) => w.runes.first).toList();
  return String.fromCharCodes(runes).toUpperCase();
}

/// The colours a team can pick for its crest. White lettering holds at least
/// 4.5:1 on every one of them.
const List<int> kTeamColors = <int>[
  0xFF1565C0,
  0xFFC62828,
  0xFF2E7D32,
  0xFF6A1B9A,
  0xFF00796B,
  0xFFB45309,
  0xFFAD1457,
  0xFF37474F,
  0xFF0F172A,
  0xFF4527A0,
];

// ------------------------------------------------------------- tournaments --

/// How many teams an organiser can ask for.
const List<int> kTournamentSizes = <int>[4, 6, 8, 10, 12, 16];

/// The fixtures grouped by round, rounds in order, each round by time.
Map<int, List<Fixture>> fixturesByRound(Iterable<Fixture> fixtures) {
  final Map<int, List<Fixture>> rounds = <int, List<Fixture>>{};
  for (final Fixture f in fixtures) {
    rounds.putIfAbsent(f.round, () => <Fixture>[]).add(f);
  }
  final List<int> order = rounds.keys.toList()..sort();
  return <int, List<Fixture>>{
    for (final int r in order) r: (rounds[r]!..sort((Fixture a, Fixture b) => a.at.compareTo(b.at))),
  };
}

/// The round to show first: the first one with a match still to play, or the
/// last one when everything has been played.
int currentRound(Map<int, List<Fixture>> rounds) {
  for (final MapEntry<int, List<Fixture>> e in rounds.entries) {
    if (e.value.any((Fixture f) => !f.played)) {
      return e.key;
    }
  }
  return rounds.isEmpty ? 1 : rounds.keys.last;
}
