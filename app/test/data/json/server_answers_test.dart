// The app reads what the server really sends.
//
// `test/fixtures/server_answers.json` holds answers taken from the running
// server. Each reader is given them inside a [Watched] map, which notes every
// key the reader asks for and the server did not send: a field renamed on one
// side only fails here, not on someone's phone.

import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:ajdabiya_play/core/net/json.dart';
import 'package:ajdabiya_play/core/util/bi.dart';
import 'package:ajdabiya_play/data/geo.dart';
import 'package:ajdabiya_play/data/json/chat_json.dart';
import 'package:ajdabiya_play/data/json/misc_json.dart';
import 'package:ajdabiya_play/data/json/people_json.dart';
import 'package:ajdabiya_play/data/json/play_json.dart';
import 'package:ajdabiya_play/data/json/social_json.dart';
import 'package:ajdabiya_play/data/models/chat_models.dart';
import 'package:ajdabiya_play/data/models/misc_models.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/social_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:flutter_test/flutter_test.dart';

class Watched extends MapBase<String, dynamic> {
  Watched(this._map, this._missing, this._path);

  final Map<String, dynamic> _map;
  final Set<String> _missing;
  final String _path;

  Object? _wrap(Object? v, String path) => switch (v) {
    final Map<dynamic, dynamic> m => Watched(m.cast<String, dynamic>(), _missing, path),
    final List<dynamic> l => <Object?>[for (final Object? row in l) _wrap(row, path)],
    _ => v,
  };

  @override
  dynamic operator [](Object? key) {
    if (!_map.containsKey(key)) {
      _missing.add('$_path.$key');
    }
    return _wrap(_map[key], '$_path.$key');
  }

  @override
  Iterable<String> get keys => _map.keys;

  @override
  void operator []=(String key, dynamic value) => throw UnsupportedError('read only');

  @override
  void clear() => throw UnsupportedError('read only');

  @override
  Object? remove(Object? key) => throw UnsupportedError('read only');
}

void main() {
  final Json file = asJson(jsonDecode(File('test/fixtures/server_answers.json').readAsStringSync()))!;
  final Set<String> missing = <String>{};
  Json answer(String name) => Watched(file.object(name)!, missing, name);

  void bothLanguages(Bi text, String what) {
    expect(text.ar, isNotEmpty, reason: '$what in Arabic');
    expect(text.en, isNotEmpty, reason: '$what in English');
  }

  void recent(DateTime at, String what) => expect(at.year, greaterThanOrEqualTo(2024), reason: what);

  // Sent only where they apply: a poll on a poll, a guest's phone to the staff.
  const Set<String> onlySometimes = <String>{
    'posts.posts.poll',
    'posts.posts.recruit',
    'posts.posts.result',
    'bookings.bookings.guest_name',
    'bookings.bookings.guest_phone',
    'bookings.bookings.note',
  };

  setUp(missing.clear);
  tearDown(
    () => expect(
      missing.difference(onlySometimes),
      isEmpty,
      reason: 'keys the app reads and the server does not send',
    ),
  );

  test('signing in: my account and my profile', () {
    final Json a = answer('sign_in');
    final OwnAccount me = accountFromJson(a.object('me')!);
    expect(me.phone, startsWith('+2189'));
    expect(me.profileDone, isTrue);
    final UserProfile mine = a
        .object('included')!
        .objects('users')
        .map(userFromJson)
        .firstWhere((UserProfile u) => u.id == me.id);
    expect(mine.username, 'youssef.mb');
    expect(mine.role, AccountRole.captain);
    expect(mine.stats.matches, greaterThan(0));
  });

  test('cities and districts', () {
    final List<City> cities = answer('setup').objects('cities').map(cityFromJson).toList();
    expect(cities.first.name.ar, 'أجدابيا');
    expect(cities.first.districts, isNotEmpty);
  });

  test('posts of every kind', () {
    final List<Post> posts = answer('posts').objects('posts').map(postFromJson).toList();
    expect(posts.map((Post p) => p.kind).toSet(), hasLength(posts.length), reason: 'one of each kind');
    for (final Post p in posts) {
      expect(p.authorId, isNotEmpty);
      recent(p.createdAt, 'post time');
      if (p.kind == PostKind.poll) {
        expect(p.options.length, greaterThanOrEqualTo(2));
      }
      if (p.kind == PostKind.recruit) {
        expect(p.recruit!.spots, greaterThan(0));
      }
      if (p.kind == PostKind.result) {
        expect(p.result!.teamA, isNotEmpty);
      }
    }
  });

  test('comments and stories', () {
    final List<Comment> comments = answer('comments').objects('comments').map(commentFromJson).toList();
    expect(comments, isNotEmpty);
    expect(comments.first.text, isNotEmpty);
    // Stories are only alive for a day, so the sample may hold groups only.
    for (final StoryGroup g in answer('stories').objects('groups').map(storyGroupFromJson)) {
      expect(g.items, isNotEmpty);
      recent(g.items.first.at, 'story time');
    }
  });

  test('pitches and their reviews', () {
    for (final Venue v in answer('venues').objects('venues').map(venueFromJson)) {
      bothLanguages(v.name, 'pitch name');
      expect(v.pricePerHour, greaterThan(0));
      expect(v.closeHour, greaterThan(v.openHour));
      expect(v.state, VenueState.active);
    }
    for (final VenueReview r in answer('reviews').objects('reviews').map(reviewFromJson)) {
      expect(r.stars, inInclusiveRange(1, 5));
    }
  });

  test('bookings', () {
    final List<Booking> rows = answer('bookings').objects('bookings').map(bookingFromJson).toList();
    expect(rows, isNotEmpty);
    for (final Booking b in rows) {
      expect(b.code, startsWith('AJP-'));
      expect(kBookingLengths, contains(b.minutes));
      expect(b.total, greaterThan(0));
    }
  });

  test('teams, matches, challenges, tournaments', () {
    for (final Team t in answer('teams').objects('teams').map(teamFromJson)) {
      bothLanguages(t.name, 'team name');
      expect(t.captain, isNotNull);
      expect(t.members, isNotEmpty);
    }
    for (final MatchGame m in answer('matches').objects('matches').map(matchFromJson)) {
      expect(m.playersNeeded, greaterThan(1));
      recent(m.start, 'kick-off');
    }
    for (final Challenge c in answer('challenges').objects('challenges').map(challengeFromJson)) {
      expect(c.fromTeamId, isNot(c.toTeamId));
    }
    for (final Tournament t in answer('tournaments').objects('tournaments').map(tournamentFromJson)) {
      bothLanguages(t.name, 'tournament name');
      expect(t.maxTeams, greaterThanOrEqualTo(3));
    }
  });

  test('wallet, notifications, sessions', () {
    final Json wallet = answer('wallet');
    expect(wallet.whole('balance'), greaterThanOrEqualTo(0));
    for (final WalletTx t in wallet.objects('entries').map(entryFromJson)) {
      expect(t.amount, isNot(0));
      bothLanguages(t.title, 'entry title');
    }
    for (final AppNotification n in answer(
      'notifications',
    ).objects('notifications').map(notificationFromJson)) {
      bothLanguages(n.text, 'notification');
      recent(n.at, 'notification time');
    }
    final List<AuthSession> open = answer('sessions').objects('sessions').map(sessionFromJson).toList();
    expect(open.where((AuthSession s) => s.current), hasLength(1));
  });

  test('conversations', () {
    for (final ChatThread t in answer('threads').objects('threads').map(threadFromJson)) {
      expect(t.participants, isNotEmpty);
    }
    for (final ChatMessage m in answer('messages').objects('messages').map(messageFromJson)) {
      expect(m.id, isNotEmpty);
      recent(m.at, 'message time');
    }
  });
}

const List<int> kBookingLengths = <int>[60, 90, 120];
