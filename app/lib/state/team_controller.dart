import 'dart:async';

import 'package:ajdabiya_play/core/net/api_failure.dart';
import 'package:ajdabiya_play/core/net/json.dart';
import 'package:ajdabiya_play/core/net/live_connection.dart';
import 'package:ajdabiya_play/data/json/play_json.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/state/app_core.dart';
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:flutter/foundation.dart';

/// Teams, their members and the requests to join them.
class TeamController extends ChangeNotifier {
  TeamController(this._core) {
    _hearing = _core.live.events.listen(_hear);
    // A team that came along with another answer shows here too.
    _core.directory.addListener(notifyListeners);
  }

  final AppCore _core;
  late final StreamSubscription<LiveEvent> _hearing;
  late final Refresher _again = Refresher(loadRequests);

  @override
  void dispose() {
    unawaited(_hearing.cancel());
    _again.dispose();
    _core.directory.removeListener(notifyListeners);
    super.dispose();
  }

  void reset() {
    _ids.clear();
    _requests = const <JoinRequest>[];
    listLoad.reset();
    _squads.clear();
    notifyListeners();
  }

  void _hear(LiveEvent event) {
    if (event.topic == 'teams' && (byId(event.id) != null || listLoad.ready)) {
      unawaited(attempt(() => _read(event.id)));
    } else if (event.topic == 'teamRequests' || event.type == 'back') {
      _again.poke();
    }
  }

  // --------------------------------------------------------------- reading --

  final Load listLoad = Load();
  final Set<String> _ids = <String>{};
  final Map<String, Load> _squads = <String, Load>{};

  Future<void> loadTeams() => listLoad.run(() async {
    final Json answer = await _core.get('/teams/');
    final List<Team> all = answer.objects('teams').map(teamFromJson).toList();
    _ids
      ..clear()
      ..addAll(all.map((Team t) => t.id));
    all.forEach(_core.directory.putTeam);
  }, notifyListeners);

  /// One team with the profiles of its whole squad.
  Load squadLoad(String teamId) => _squads.putIfAbsent(teamId, Load.new);

  Future<void> loadTeam(String teamId) => squadLoad(teamId).run(() => _read(teamId), notifyListeners);

  /// The same, saying whether it worked.
  Future<Outcome<void>> refresh(String teamId) async {
    await loadTeam(teamId);
    final ApiFailure? failure = squadLoad(teamId).failure;
    return failure == null ? const Outcome<void>.ok(null) : Outcome<void>.fail(failure);
  }

  Future<void> _read(String teamId) async {
    final Json answer = await _core.get('/teams/$teamId/');
    _keep(answer);
  }

  Team? _keep(Json answer) {
    final Json? j = answer.object('team');
    if (j == null) {
      return null;
    }
    final Team t = teamFromJson(j);
    _ids.add(t.id);
    _core.directory.putTeam(t);
    return t;
  }

  /// Best record first.
  List<Team> get teams =>
      _ids.map(_core.directory.team).nonNulls.where((Team t) => !t.closed).toList()..sort((Team a, Team b) {
        final int byWins = b.wins.compareTo(a.wins);
        return byWins != 0 ? byWins : a.name.ar.compareTo(b.name.ar);
      });

  Team? byId(String? id) => _core.directory.team(id);

  Team? get myTeam {
    final Team? t = byId(_core.directory.find(_core.myId)?.teamId);
    return t == null || t.closed ? null : t;
  }

  TeamRole? myRole(Team t) => t.roleOf(_core.myId);

  /// Captain and vice captain.
  bool canManage(Team t) {
    final TeamRole? r = myRole(t);
    return r == TeamRole.captain || r == TeamRole.vice;
  }

  bool isCaptain(Team t) => myRole(t) == TeamRole.captain;

  /// Teams looking for players, optionally for one position.
  List<Team> recruiting({PlayPosition? position}) => teams
      .where(
        (Team t) => t.recruiting && !t.has(_core.myId) && (position == null || t.needs.contains(position)),
      )
      .toList();

  // -------------------------------------------------------------- creating --

  Future<Outcome<Team>> create({
    required String name,
    required String shortName,
    required int colorValue,
    required String bio,
    bool recruiting = false,
    List<PlayPosition> needs = const <PlayPosition>[],
    OutgoingFile? crest,
  }) => attempt(() async {
    final String? crestId = crest == null ? null : await _core.upload(crest);
    final Json answer = await _core.post('/teams/', <String, Object?>{
      ..._form(name, shortName, colorValue, bio, recruiting, needs),
      'crest_id': ?crestId,
    });
    final Team t = _keep(answer)!;
    await _me();
    return t;
  });

  Future<Outcome<Team>> update(
    Team t, {
    required String name,
    required String shortName,
    required int colorValue,
    required String bio,
    required bool recruiting,
    required List<PlayPosition> needs,
    OutgoingFile? crest,
    bool removeCrest = false,
  }) => attempt(() async {
    final String? crestId = crest == null ? null : await _core.upload(crest);
    final Json answer = await _core.patch('/teams/${t.id}/', <String, Object?>{
      ..._form(name, shortName, colorValue, bio, recruiting, needs),
      if (crestId != null || removeCrest) 'crest_id': crestId,
    });
    return _keep(answer)!;
  });

  static Map<String, Object> _form(
    String name,
    String shortName,
    int color,
    String bio,
    bool recruiting,
    List<PlayPosition> needs,
  ) => <String, Object>{
    'name': name.trim(),
    'short_name': shortName.trim(),
    'color': color,
    'bio': bio.trim(),
    'recruiting': recruiting,
    'needs': <String>[for (final PlayPosition p in needs) p.name],
  };

  /// My role or team changed: read my own profile again.
  Future<void> _me() => attempt(() => _core.get('/people/${_core.myId}/'));

  // -------------------------------------------------------------- requests --

  /// Open requests to my team, mine to other teams, and invitations to me.
  List<JoinRequest> _requests = const <JoinRequest>[];

  Future<void> loadRequests() async {
    if (_core.myId.isEmpty) {
      return;
    }
    final Outcome<Json> r = await attempt(() => _core.get('/teams/requests/'));
    if (r.ok) {
      _requests = r.value!.objects('requests').map(requestFromJson).toList();
      notifyListeners();
    }
  }

  List<JoinRequest> pendingFor(String teamId) =>
      _requests.where((JoinRequest r) => r.teamId == teamId && !r.isInvite).toList();

  JoinRequest? requestById(String id) => _requests.where((JoinRequest r) => r.id == id).firstOrNull;

  JoinRequest? myRequestTo(String teamId) => _requests
      .where((JoinRequest r) => r.teamId == teamId && r.userId == _core.myId && !r.isInvite)
      .firstOrNull;

  /// Teams that want me.
  List<JoinRequest> get invitations =>
      _requests.where((JoinRequest r) => r.isInvite && r.userId == _core.myId).toList();

  JoinRequest? invitationFrom(String teamId) =>
      invitations.where((JoinRequest r) => r.teamId == teamId).firstOrNull;

  bool isInvited(String teamId, String userId) =>
      _requests.any((JoinRequest r) => r.isInvite && r.teamId == teamId && r.userId == userId);

  Future<Outcome<void>> requestJoin(String teamId, String message) => attempt(() async {
    await _core.post('/teams/$teamId/ask/', <String, String>{'message': message.trim()});
    await loadRequests();
  });

  Future<Outcome<void>> withdrawRequest(String teamId) => attempt(() async {
    await _core.delete('/teams/$teamId/ask/');
    await loadRequests();
  });

  Future<Outcome<void>> invite(String teamId, String userId) => attempt(() async {
    await _core.post('/teams/$teamId/invite/', <String, String>{'user_id': userId});
    await loadRequests();
  });

  /// Answers a request to my team, or an invitation to me.
  Future<Outcome<void>> respond(String requestId, {required bool accept}) => attempt(() async {
    _keep(await _core.post('/teams/requests/$requestId/', <String, bool>{'accept': accept}));
    await Future.wait(<Future<void>>[loadRequests(), _me()]);
  });

  // --------------------------------------------------------------- members --

  Future<Outcome<void>> leave(String teamId) => attempt(() async {
    await _core.post('/teams/$teamId/leave/');
    await _me();
    await attempt(() => _read(teamId));
    notifyListeners();
  });

  Future<Outcome<void>> removeMember(String teamId, String userId) =>
      attempt(() async => _keep(await _core.delete('/teams/$teamId/players/$userId/')));

  Future<Outcome<void>> setRole(String teamId, String userId, TeamRole role) => attempt(() async {
    _keep(await _core.patch('/teams/$teamId/players/$userId/', <String, String>{'role': role.name}));
    if (role == TeamRole.captain) {
      await _me();
    }
  });
}
