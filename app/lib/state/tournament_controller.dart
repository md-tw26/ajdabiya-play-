import 'dart:async';

import 'package:ajdabiya_play/core/net/json.dart';
import 'package:ajdabiya_play/core/net/live_connection.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/data/json/play_json.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/state/app_core.dart';
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:flutter/foundation.dart';

/// Tournaments: signing teams up, the fixtures that follow, and their results.
/// The server draws the fixtures, keeps the money and pays the prize.
class TournamentController extends ChangeNotifier {
  TournamentController(this._core) {
    _hearing = _core.live.events.listen((LiveEvent event) {
      if (event.topic == 'tournaments' && (byId(event.id) != null || listLoad.ready)) {
        unawaited(loadOne(event.id));
      } else if (event.type == 'back' && listLoad.ready) {
        unawaited(loadAll());
      }
    });
  }

  final AppCore _core;
  late final StreamSubscription<LiveEvent> _hearing;

  final Load listLoad = Load();
  final Map<String, Tournament> _all = <String, Tournament>{};

  @override
  void dispose() {
    unawaited(_hearing.cancel());
    super.dispose();
  }

  void reset() {
    _all.clear();
    listLoad.reset();
    notifyListeners();
  }

  Future<void> loadAll() => listLoad.run(() async {
    final Json answer = await _core.get('/tournaments/');
    _all.clear();
    for (final Json j in answer.objects('tournaments')) {
      _all[j.text('id')] = tournamentFromJson(j);
    }
  }, notifyListeners);

  Future<Outcome<Tournament>> loadOne(String id) =>
      attempt(() async => _keep(await _core.get('/tournaments/$id/')));

  Tournament _keep(Json answer) {
    final Tournament t = tournamentFromJson(answer.object('tournament') ?? const <String, dynamic>{});
    _all[t.id] = t;
    notifyListeners();
    return t;
  }

  /// Tournaments found by the search.
  List<Tournament> adopt(Json answer) => <Tournament>[
    for (final Json j in answer.objects('tournaments')) _all[j.text('id')] = tournamentFromJson(j),
  ];

  /// Open for sign-up first, then running, then finished.
  List<Tournament> get all => _all.values.toList()
    ..sort((Tournament a, Tournament b) {
      final int byState = a.status.index.compareTo(b.status.index);
      return byState != 0 ? byState : a.start.compareTo(b.start);
    });

  Tournament? byId(String id) => _all[id];

  bool isRegistered(Tournament t, String? teamId) => teamId != null && t.teamIds.contains(teamId);

  /// Its organiser enters the results.
  bool canManage(Tournament t) => _core.myId.isNotEmpty && t.organizerId == _core.myId;

  List<Tournament> get organizedByMe => all.where(canManage).toList();

  List<Tournament> forTeam(String teamId) => all.where((Tournament t) => t.teamIds.contains(teamId)).toList();

  // ---------------------------------------------------------------- teams --

  /// Signs my team up and takes the fee from my wallet.
  Future<Outcome<Tournament>> register(Tournament t) =>
      attempt(() async => _keep(await _core.put('/tournaments/${t.id}/entry/')));

  /// Takes my team out before it starts; the fee comes back.
  Future<Outcome<Tournament>> withdraw(Tournament t) =>
      attempt(() async => _keep(await _core.delete('/tournaments/${t.id}/entry/')));

  // ----------------------------------------------------------- organising --

  Future<Outcome<Tournament>> create({
    required String name,
    required int maxTeams,
    required int fee,
    required int prize,
    required DateTime start,
    required String about,
    String? venueId,
  }) => attempt(
    () async => _keep(
      await _core.post('/tournaments/', <String, Object?>{
        'name': name.trim(),
        'max_teams': maxTeams,
        'fee': fee,
        'prize': prize,
        'first_day': toServerDay(start),
        'about': about.trim(),
        'venue_id': venueId,
      }),
    ),
  );

  /// Closes the sign-up and draws the fixtures.
  Future<Outcome<Tournament>> startNow(Tournament t) =>
      attempt(() async => _keep(await _core.post('/tournaments/${t.id}/start/')));

  /// Calls it off; every fee and the organiser's deposit go back.
  Future<Outcome<Tournament>> callOff(Tournament t) =>
      attempt(() async => _keep(await _core.delete('/tournaments/${t.id}/')));

  Future<Outcome<Tournament>> recordResult(
    Tournament t,
    Fixture f,
    int scoreA,
    int scoreB, {
    List<FixtureGoal> goals = const <FixtureGoal>[],
  }) => attempt(
    () async => _keep(
      await _core.put('/tournaments/${t.id}/fixtures/${f.id}/', <String, Object>{
        'score_a': scoreA,
        'score_b': scoreB,
        'scorers': <Map<String, Object>>[
          for (final FixtureGoal g in goals)
            if (g.count > 0) <String, Object>{'player_id': g.userId, 'count': g.count},
        ],
      }),
    ),
  );
}
