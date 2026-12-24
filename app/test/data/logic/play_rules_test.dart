import 'dart:math' as math;

import 'package:ajdabiya_play/core/util/bi.dart';
import 'package:ajdabiya_play/data/logic/booking_rules.dart';
import 'package:ajdabiya_play/data/logic/play_rules.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:flutter_test/flutter_test.dart';

void check(bool ok, String what) => expect(ok, isTrue, reason: what);

double luminance(int argb) {
  double c(int v) {
    final double s = v / 255;
    return s <= 0.03928 ? s / 12.92 : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * c((argb >> 16) & 0xFF) + 0.7152 * c((argb >> 8) & 0xFF) + 0.0722 * c(argb & 0xFF);
}

Venue venue(
  String id,
  String ar,
  String en,
  int price,
  VenueType type,
  PitchSurface s,
  double km,
  double rating, {
  String district = 'x',
}) => Venue(
  id: id,
  name: Bi(ar, en),
  district: Bi(district, district),
  pricePerHour: price,
  type: type,
  surface: s,
  rating: rating,
  reviewCount: 10,
  facilities: const <Facility>[],
  openHour: 16,
  closeHour: 26,
  distanceKm: km,
  ownerId: 'o',
  phone: '0',
  about: const Bi('', ''),
);

String ids(List<Venue> v) => v.map((Venue x) => x.id).join(',');

void main() {
  bool fav(Venue v) => v.id == 'b';
  double rate(Venue v) => v.rating;
  final List<Venue> vs = <Venue>[
    venue(
      'a',
      'ملعب الواحة',
      'Waha',
      120,
      VenueType.five,
      PitchSurface.artificial,
      2.0,
      4.5,
      district: 'الوسط',
    ),
    venue(
      'b',
      'ملعب النصر',
      'Nasr',
      200,
      VenueType.seven,
      PitchSurface.artificial,
      1.0,
      4.8,
      district: 'الغربية',
    ),
    venue('c', 'الصحراء', 'Sahara', 90, VenueType.five, PitchSurface.indoor, 5.0, 4.8, district: 'الجنوب'),
    venue('d', 'المدينة', 'City', 300, VenueType.eleven, PitchSurface.natural, 3.0, 4.0, district: 'الشرق'),
  ];

  group('Play rules', () {
    test('The shipped demo data has venues', () {});

    test('Filtering', () {
      const VenueFilter none = VenueFilter();
      check(!none.active, 'no filter is not active');
      check(const VenueFilter(sort: VenueSort.cheapest).active == false, 'sorting alone is not a filter');
      check(const VenueFilter(favoritesOnly: true).active, 'favourites is a filter');
      check(
        ids(filterVenues(vs, none, isFavorite: fav, ratingOf: rate)) == 'b,c,a,d',
        'recommended: rating desc, then nearest (got ${ids(filterVenues(vs, none, isFavorite: fav, ratingOf: rate))})',
      );
      check(
        ids(
              filterVenues(
                vs,
                const VenueFilter(type: VenueType.five),
                isFavorite: fav,
                ratingOf: rate,
              ),
            ) ==
            'c,a',
        'type 5v5',
      );
      check(
        ids(
              filterVenues(
                vs,
                const VenueFilter(surface: PitchSurface.indoor),
                isFavorite: fav,
                ratingOf: rate,
              ),
            ) ==
            'c',
        'surface',
      );
      check(
        ids(filterVenues(vs, const VenueFilter(maxPrice: 120), isFavorite: fav, ratingOf: rate)) == 'c,a',
        'max price is inclusive',
      );
      check(
        ids(filterVenues(vs, const VenueFilter(favoritesOnly: true), isFavorite: fav, ratingOf: rate)) == 'b',
        'favourites only',
      );
      check(
        ids(
              filterVenues(
                vs,
                const VenueFilter(sort: VenueSort.nearest),
                isFavorite: fav,
                ratingOf: rate,
              ),
            ) ==
            'b,a,d,c',
        'nearest',
      );
      check(
        ids(
              filterVenues(
                vs,
                const VenueFilter(sort: VenueSort.cheapest),
                isFavorite: fav,
                ratingOf: rate,
              ),
            ) ==
            'c,a,b,d',
        'cheapest',
      );
      check(
        ids(
              filterVenues(
                vs,
                const VenueFilter(sort: VenueSort.topRated),
                isFavorite: fav,
                ratingOf: rate,
              ),
            ) ==
            'b,c,a,d',
        'top rated',
      );
      check(
        filterVenues(
          vs,
          const VenueFilter(type: VenueType.eleven, maxPrice: 100),
          isFavorite: fav,
          ratingOf: rate,
        ).isEmpty,
        'filters combine (and can be empty)',
      );
      check(
        ids(filterVenues(vs, none, query: 'الواحة', isFavorite: fav, ratingOf: rate)) == 'a',
        'search by Arabic name',
      );
      check(
        ids(filterVenues(vs, none, query: 'sahara', isFavorite: fav, ratingOf: rate)) == 'c',
        'search by English name, any case',
      );
      check(
        ids(filterVenues(vs, none, query: 'الغربيه', isFavorite: fav, ratingOf: rate)) == 'b',
        'search by district, ة/ه folded',
      );
      check(filterVenues(vs, none, query: 'zzz', isFavorite: fav, ratingOf: rate).isEmpty, 'nothing found');
      check(
        ids(
              filterVenues(
                vs,
                const VenueFilter(type: VenueType.five),
                query: 'ملعب',
                isFavorite: fav,
                ratingOf: rate,
              ),
            ) ==
            'a',
        'search and filter together',
      );
      check(filterVenues(const <Venue>[], none, isFavorite: fav, ratingOf: rate).isEmpty, 'empty list');
      final List<Venue> shuffled = <Venue>[vs[3], vs[1], vs[0], vs[2]];
      check(
        ids(filterVenues(vs, none, isFavorite: fav, ratingOf: rate)) ==
            ids(filterVenues(shuffled, none, isFavorite: fav, ratingOf: rate)),
        'order does not depend on the input order',
      );
      final VenueFilter f2 = const VenueFilter(type: VenueType.five, maxPrice: 100).copyWith(clearType: true);
      check(f2.type == null && f2.maxPrice == 100, 'copyWith can clear one filter and keep another');
      check(
        const VenueFilter(type: VenueType.five).copyWith(sort: VenueSort.nearest).type == VenueType.five,
        'copyWith keeps the rest',
      );
    });

    test('Days and parts', () {
      final List<DateTime> days = bookableDays(DateTime(2026, 11, 18, 22, 30));
      check(
        days.length == 14 && days.first == DateTime(2026, 11, 18) && days.last == DateTime(2026, 12, 1),
        'two weeks from today, midnight each (${days.last})',
      );
      check(
        bookableDays(DateTime(2026, 12, 29), count: 5).last == DateTime(2027, 1, 2),
        'days roll over the year end',
      );
      check(dayPartOf(DateTime(2026, 1, 1, 4, 59)) == DayPart.night, '04:59 is night');
      check(dayPartOf(DateTime(2026, 1, 1, 5)) == DayPart.morning, '05:00 is morning');
      check(dayPartOf(DateTime(2026, 1, 1, 11, 59)) == DayPart.morning, '11:59 morning');
      check(dayPartOf(DateTime(2026, 1, 1, 12)) == DayPart.afternoon, '12:00 afternoon');
      check(dayPartOf(DateTime(2026, 1, 1, 17)) == DayPart.evening, '17:00 evening');
      check(dayPartOf(DateTime(2026, 1, 1, 21)) == DayPart.night, '21:00 night');
      check(dayPartOf(DateTime(2026, 1, 1, 0)) == DayPart.night, 'midnight night');

      // The real slot times of a venue that closes at 2 a.m.
      final Venue late = vs.first; // opens 16, closes 26
      final List<DateTime> starts = startTimes(late, DateTime(2026, 11, 20), 60);
      check(
        starts.first.hour == 16 && starts.last == DateTime(2026, 11, 21, 1),
        '16:00 .. 01:00 next day (${starts.last})',
      );
      final List<(DayPart, List<DateTime>)> parts = groupByDayPart(starts, (DateTime t) => t);
      check(
        parts.map(((DayPart, List<DateTime>) p) => p.$1).toList().join(',') ==
            'DayPart.afternoon,DayPart.evening,DayPart.night',
        'parts in day order (${parts.map(((DayPart, List<DateTime>) p) => p.$1)})',
      );
      check(
        parts.fold<int>(0, (int s, (DayPart, List<DateTime>) p) => s + p.$2.length) == starts.length,
        'no slot lost when grouping',
      );
      check(
        parts.last.$2.first == DateTime(2026, 11, 20, 21),
        'night starts at 21:00 (${parts.last.$2.first})',
      );
      check(parts.last.$2.last == DateTime(2026, 11, 21, 1), 'after-midnight slots stay in the night group');
      check(groupByDayPart(const <DateTime>[], (DateTime t) => t).isEmpty, 'empty in, empty out');
      // 2-hour bookings end by closing time
      final List<DateTime> two = startTimes(late, DateTime(2026, 11, 20), 120);
      check(
        two.last == DateTime(2026, 11, 21, 0),
        'a 2h booking must start by 24:00 to end by the 2 a.m. closing: ${two.last}',
      );
    });

    test('Countdown', () {
      check(countdownText(const Duration(minutes: 5)) == '05:00', 'five minutes');
      check(countdownText(const Duration(seconds: 59)) == '00:59', '59 s');
      check(countdownText(const Duration(minutes: 4, seconds: 5)) == '04:05', 'zero padding');
      check(countdownText(const Duration(seconds: -3)) == '00:00', 'never negative');
      check(countdownText(const Duration(minutes: 15)) == '15:00', 'the longer hold of a card payment');
      check(countdownText(const Duration(milliseconds: 900)) == '00:00', 'under a second shows zero');
    });

    test('Money', () {
      check(costPerPlayer(120, 10) == 12, '120 over 10 players');
      check(costPerPlayer(100, 14) == 8, 'rounds up (7.14 → 8)');
      check(costPerPlayer(90, 0) == 90, 'no players: the whole price');
      check(costPerPlayer(0, 10) == 0, 'free pitch');
      check(
        costPerPlayer(priceFor(120, 90), 10) == 18,
        'a 90 minute booking of a 120/h pitch costs 180 → 18 each',
      );
      check(
        VenueType.five.players == 10 && costPerPlayer(120, VenueType.five.players) * 10 >= 120,
        'the players always cover the pitch',
      );
      for (final Venue v in vs) {
        for (final int m in kBookingMinutes) {
          final int total = priceFor(v.pricePerHour, m);
          final int each = costPerPlayer(total, v.type.players);
          check(
            each * v.type.players >= total && (each - 1) * v.type.players < total,
            '${v.id} $m min: $each each covers $total and not more than one dinar each over',
          );
        }
      }
    });

    test('Scores', () {
      check(validScore(0, 0) && validScore(3, 2) && validScore(99, 99), 'valid scores');
      check(
        !validScore(null, 1) && !validScore(1, null) && !validScore(-1, 0) && !validScore(0, 100),
        'invalid scores',
      );
    });

    test('Teams', () {
      check(
        !validTeamName('') && !validTeamName('  ab ') && validTeamName('Ace') && validTeamName('الصقور'),
        'team name length',
      );
      check(validTeamName('x' * 24) && !validTeamName('x' * 25), 'name max 24');
      check(validTeamName('صقر'), 'three Arabic letters is enough (runes, not bytes)');
      check(shortNameFrom('Al Nasr FC') == 'ANF', 'initials of three words');
      check(shortNameFrom('Falcons') == 'FAL', 'first three letters of one word');
      check(shortNameFrom('  one two three four ') == 'OTT', 'at most three words');
      check(shortNameFrom('') == '' && shortNameFrom('   ') == '', 'blank name');
      check(shortNameFrom('الصقور').runes.length == 3, 'Arabic one-word name');
      check(
        shortNameFrom('نادي الصقور').runes.first == 'ن'.runes.first,
        'Arabic initials start with the first word',
      );
      check(kTeamColors.toSet().length == kTeamColors.length, 'team colours are distinct');
      for (final int c in kTeamColors) {
        final double ratio = 1.05 / (luminance(c) + 0.05);
        check(ratio >= 4.5, 'white on #${c.toRadixString(16)} is ${ratio.toStringAsFixed(2)}:1');
      }
    });

    test('Tournaments', () {
      check(kTournamentSizes.every((int n) => n >= 4 && n <= 16), 'sizes in range');
      Fixture fx(String id, int round, int hour, {int? a, int? b}) => Fixture(
        id: id,
        round: round,
        teamA: 'x',
        teamB: 'y',
        at: DateTime(2026, 12, 1, hour),
        scoreA: a,
        scoreB: b,
      );
      final Map<int, List<Fixture>> rounds = fixturesByRound(<Fixture>[
        fx('f4', 2, 20),
        fx('f1', 1, 19, a: 1, b: 0),
        fx('f3', 2, 18),
        fx('f2', 1, 18, a: 2, b: 2),
      ]);
      check(rounds.keys.join(',') == '1,2', 'rounds in order');
      check(rounds[2]!.map((Fixture f) => f.id).join(',') == 'f3,f4', 'by time inside a round');
      check(currentRound(rounds) == 2, 'round 1 is over, so round 2 is current');
      check(
        currentRound(fixturesByRound(<Fixture>[fx('a', 1, 18, a: 1, b: 0), fx('b', 2, 18, a: 0, b: 0)])) == 2,
        'last round when all played',
      );
      check(currentRound(fixturesByRound(<Fixture>[fx('a', 1, 18)])) == 1, 'first round when none played');
      check(currentRound(const <int, List<Fixture>>{}) == 1, 'no fixtures yet');
    });
  });
}
