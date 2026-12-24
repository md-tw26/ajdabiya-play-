import 'dart:async';

import 'package:ajdabiya_play/core/net/json.dart';
import 'package:ajdabiya_play/core/net/live_connection.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/data/json/play_json.dart';
import 'package:ajdabiya_play/data/models/payment_models.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/state/app_core.dart';
import 'package:ajdabiya_play/state/booking_controller.dart';
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:flutter/foundation.dart';

/// What the creator of a match asks for.
class NewMatch {
  const NewMatch({
    required this.kind,
    required this.venueId,
    required this.start,
    required this.minutes,
    required this.playersNeeded,
    this.level = PlayerLevel.intermediate,
    this.note = '',
    this.bookNow = true,
    this.method = PayMethod.wallet,
    this.card,
    this.existingBookingId,
  });

  final MatchKind kind;
  final String venueId;
  final DateTime start;
  final int minutes;
  final int playersNeeded;
  final PlayerLevel level;
  final String note;

  /// Book the pitch as part of creating the match.
  final bool bookNow;
  final PayMethod method;
  final CardDetails? card;

  /// A booking the person already made. The match is built around it and no
  /// new booking or payment happens.
  final String? existingBookingId;
}

/// What a player did in a match, when its result is entered.
class ScoreLine {
  const ScoreLine(this.userId, {this.goals = 0, this.assists = 0});

  final String userId;
  final int goals;
  final int assists;
}

/// Matches read for one team or one person.
class MatchList extends Load {
  List<String> ids = const <String>[];

  /// The person keeps their statistics to themselves.
  bool hidden = false;
}

/// Open and arranged matches, results and their confirmation, and the
/// challenges teams send each other.
class MatchController extends ChangeNotifier {
  MatchController(this._core, this._booking) {
    _hearing = _core.live.events.listen(_hear);
  }

  final AppCore _core;
  final BookingController _booking;
  late final StreamSubscription<LiveEvent> _hearing;
  late final Refresher _again = Refresher(loadMatches);
  late final Refresher _challengesAgain = Refresher(loadChallenges);

  @override
  void dispose() {
    unawaited(_hearing.cancel());
    _again.dispose();
    _challengesAgain.dispose();
    super.dispose();
  }

  void reset() {
    _matches.clear();
    _lists.clear();
    _challenges = const <Challenge>[];
    listLoad.reset();
    challengesLoad.reset();
    notifyListeners();
  }

  void _hear(LiveEvent event) {
    if (event.topic == 'matches') {
      if (_matches.containsKey(event.id)) {
        unawaited(attempt(() => _read(event.id)));
      } else if (listLoad.ready) {
        _again.poke();
      }
    } else if (event.topic == 'challenges') {
      _challengesAgain.poke();
    } else if (event.type == 'back' && listLoad.ready) {
      _again.poke();
      _challengesAgain.poke();
    }
  }

  // --------------------------------------------------------------- reading --

  final Load listLoad = Load();
  final Map<String, MatchGame> _matches = <String, MatchGame>{};
  final Map<String, MatchList> _lists = <String, MatchList>{};

  List<String> _keepAll(Json answer) => <String>[
    for (final Json j in answer.objects('matches')) _put(matchFromJson(j)).id,
  ];

  MatchGame _put(MatchGame m) => _matches[m.id] = m;

  MatchGame _keep(Json answer) {
    final MatchGame m = _put(matchFromJson(answer.object('match') ?? const <String, dynamic>{}));
    notifyListeners();
    return m;
  }

  /// The coming matches, and all of mine.
  Future<void> loadMatches() => listLoad.run(() async {
    _keepAll(await _core.get('/matches/'));
  }, notifyListeners);

  Future<Outcome<MatchGame>> loadMatch(String id) => attempt(() => _read(id));

  Future<MatchGame> _read(String id) async => _keep(await _core.get('/matches/$id/'));

  MatchList ofTeam(String teamId) => _lists.putIfAbsent('/teams/$teamId/matches/', MatchList.new);

  MatchList ofPerson(String userId) => _lists.putIfAbsent('/people/$userId/matches/', MatchList.new);

  Future<void> loadOfTeam(String teamId) => _loadList('/teams/$teamId/matches/', ofTeam(teamId));

  Future<void> loadOfPerson(String userId) => _loadList('/people/$userId/matches/', ofPerson(userId));

  Future<void> _loadList(String path, MatchList list) => list.run(() async {
    final Json answer = await _core.get(path);
    list
      ..ids = _keepAll(answer)
      ..hidden = answer.flag('hidden');
  }, notifyListeners);

  List<MatchGame> inList(MatchList list) => list.ids.map(byId).nonNulls.toList();

  MatchGame? byId(String? id) => id == null ? null : _matches[id];

  bool isOver(MatchGame m) =>
      m.status == MatchStatus.finished || m.status == MatchStatus.cancelled || !m.end.isAfter(clockNow());

  bool isIn(MatchGame m) => _core.myId.isNotEmpty && m.playerIds.contains(_core.myId);

  /// Matches still to be played, soonest first.
  List<MatchGame> upcoming({
    MatchKind? kind,
    PlayerLevel? level,
    VenueType? type,
    bool needsPlayers = false,
  }) => _matches.values.where((MatchGame m) {
    return !isOver(m) &&
        (kind == null || m.kind == kind) &&
        (level == null || m.level == level) &&
        (type == null || _core.directory.venue(m.venueId)?.type == type) &&
        (!needsPlayers || !m.full);
  }).toList()..sort((MatchGame a, MatchGame b) => a.start.compareTo(b.start));

  bool _mine(MatchGame m) => isIn(m) || (_core.myId.isNotEmpty && m.createdBy == _core.myId);

  /// Matches I play in or created, still to come.
  List<MatchGame> get mineUpcoming => upcoming().where(_mine).toList();

  /// Matches I played in or created that are over, the newest first.
  List<MatchGame> get mineHistory =>
      _matches.values.where((MatchGame m) => _mine(m) && isOver(m)).toList()
        ..sort((MatchGame a, MatchGame b) => b.start.compareTo(a.start));

  /// Every match of a team we know of, newest first.
  List<MatchGame> forTeam(String teamId) =>
      _matches.values.where((MatchGame m) => m.teamAId == teamId || m.teamBId == teamId).toList()
        ..sort((MatchGame a, MatchGame b) => b.start.compareTo(a.start));

  /// Results the other side entered that wait for my answer.
  List<MatchGame> get awaitingMyConfirmation => _matches.values.where((MatchGame m) => m.canConfirm).toList();

  // --------------------------------------------------------------- joining --

  Future<Outcome<MatchGame>> join(String id) =>
      attempt(() async => _keep(await _core.put('/matches/$id/place/')));

  Future<Outcome<MatchGame>> leave(String id) =>
      attempt(() async => _keep(await _core.delete('/matches/$id/place/')));

  // -------------------------------------------------------------- creating --

  /// Books the pitch first when asked to, then creates the match on it. A
  /// booking that worked stays, also when the match itself is refused.
  Future<Outcome<MatchGame>> create(NewMatch n, {required Future<bool> Function(Uri page) openPage}) async {
    String? bookingId = n.existingBookingId;
    if (bookingId == null && n.bookNow) {
      final Outcome<Booking> held = await _booking.startHold(n.venueId, n.start, n.minutes);
      if (!held.ok) {
        return Outcome<MatchGame>.fail(held.failure!);
      }
      final Outcome<Booking> booked = await _booking.confirm(
        method: n.method,
        card: n.card,
        openPage: openPage,
      );
      if (!booked.ok) {
        _booking.releaseHold();
        return Outcome<MatchGame>.fail(booked.failure!);
      }
      bookingId = booked.value!.id;
    }
    return attempt(() async {
      final MatchGame m = _keep(
        await _core.post('/matches/', <String, Object?>{
          'kind': n.kind.name,
          'players_needed': n.playersNeeded,
          'level': n.level.name,
          'note': n.note.trim(),
          if (bookingId != null)
            'booking_id': bookingId
          else ...<String, Object>{
            'venue_id': n.venueId,
            'start': toServerTime(n.start),
            'minutes': n.minutes,
          },
        }),
      );
      unawaited(_booking.loadMine());
      return m;
    });
  }

  Future<Outcome<MatchGame>> cancelMatch(String id) =>
      attempt(() async => _keep(await _core.post('/matches/$id/cancel/')));

  // --------------------------------------------------------------- results --

  /// Enters the score, who scored and the player of the match. The other side
  /// confirms it before it counts.
  Future<Outcome<MatchGame>> recordResult(
    String id,
    int scoreA,
    int scoreB, {
    List<ScoreLine> lines = const <ScoreLine>[],
    String? mvpId,
  }) => attempt(
    () async => _keep(
      await _core.post('/matches/$id/result/', <String, Object?>{
        'score_a': scoreA,
        'score_b': scoreB,
        'mvp_id': mvpId,
        'players': <Map<String, Object>>[
          for (final ScoreLine l in lines)
            if (l.goals > 0 || l.assists > 0)
              <String, Object>{'user_id': l.userId, 'goals': l.goals, 'assists': l.assists},
        ],
      }),
    ),
  );

  Future<Outcome<MatchGame>> confirmResult(String id) => _answer(id, accept: true);

  Future<Outcome<MatchGame>> disputeResult(String id) => _answer(id, accept: false);

  Future<Outcome<MatchGame>> _answer(String id, {required bool accept}) => attempt(
    () async => _keep(await _core.post('/matches/$id/result/answer/', <String, bool>{'accept': accept})),
  );

  /// The marks I gave, 1 to 10, by player.
  Future<Outcome<Map<String, int>>> myMarks(String id) => attempt(() async {
    final Json marks =
        (await _core.get('/matches/$id/ratings/')).object('marks') ?? const <String, dynamic>{};
    return <String, int>{for (final String who in marks.keys) who: marks.whole(who)};
  });

  Future<Outcome<void>> rate(String id, Map<String, int> marks) => attempt(
    () => _core.post('/matches/$id/ratings/', <String, Object>{
      'marks': <Map<String, Object>>[
        for (final MapEntry<String, int> e in marks.entries)
          <String, Object>{'user_id': e.key, 'score': e.value},
      ],
    }),
  );

  // ------------------------------------------------------------ challenges --

  final Load challengesLoad = Load();
  List<Challenge> _challenges = const <Challenge>[];

  Future<void> loadChallenges() async {
    if (_core.myId.isEmpty) {
      return;
    }
    await challengesLoad.run(() async {
      final Json answer = await _core.get('/challenges/');
      _challenges = answer.objects('challenges').map(challengeFromJson).toList();
    }, notifyListeners);
  }

  String? get _myTeamId => _core.directory.find(_core.myId)?.teamId;

  /// The newest first, as the server sends them.
  List<Challenge> get incoming => _challenges
      .where((Challenge c) => c.toTeamId == _myTeamId && c.status == ChallengeStatus.pending)
      .toList();

  List<Challenge> get outgoing => _challenges
      .where((Challenge c) => c.fromTeamId == _myTeamId && c.status == ChallengeStatus.pending)
      .toList();

  List<Challenge> get answered =>
      _challenges.where((Challenge c) => c.status != ChallengeStatus.pending).toList();

  Challenge? challengeById(String id) => _challenges.where((Challenge c) => c.id == id).firstOrNull;

  Challenge _keepChallenge(Json answer) {
    final Challenge c = challengeFromJson(answer.object('challenge') ?? const <String, dynamic>{});
    _challenges = <Challenge>[
      c,
      for (final Challenge x in _challenges)
        if (x.id != c.id) x,
    ];
    notifyListeners();
    return c;
  }

  Future<Outcome<Challenge>> send({
    required String toTeamId,
    required DateTime when,
    String? venueId,
    String message = '',
  }) => attempt(
    () async => _keepChallenge(
      await _core.post('/challenges/', <String, Object?>{
        'to_team_id': toTeamId,
        'at': toServerTime(when),
        'venue_id': venueId,
        'message': message.trim(),
      }),
    ),
  );

  /// Accepting makes the match; it comes back with the answer.
  Future<Outcome<MatchGame?>> respond(String id, {required bool accept}) => attempt(() async {
    final Json answer = await _core.post('/challenges/$id/answer/', <String, bool>{'accept': accept});
    _keepChallenge(answer);
    unawaited(_booking.loadMine());
    return answer.object('match') == null ? null : _keep(answer);
  });

  /// Answers with another time: the challenge closes and a new one goes back.
  Future<Outcome<Challenge>> counter(String id, DateTime newTime) => attempt(() async {
    final Challenge back = _keepChallenge(
      await _core.post('/challenges/$id/counter/', <String, String>{'at': toServerTime(newTime)}),
    );
    unawaited(loadChallenges());
    return back;
  });

  Future<Outcome<void>> withdraw(String id) => attempt(() async {
    await _core.delete('/challenges/$id/');
    await loadChallenges();
  });

  /// The captain of a team, for "message the captain" buttons.
  UserProfile? captainOf(String teamId) =>
      _core.directory.find(_core.directory.team(teamId)?.captain?.userId ?? '');
}
