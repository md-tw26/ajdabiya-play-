import 'package:ajdabiya_play/core/net/json.dart';
import 'package:ajdabiya_play/core/util/bi.dart';
import 'package:ajdabiya_play/data/geo.dart';
import 'package:ajdabiya_play/data/json/people_json.dart';
import 'package:ajdabiya_play/data/json/play_json.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:flutter/foundation.dart';

/// Every person, team and pitch the app has heard of. Each answer of the
/// server brings the ones it mentions, so a post can name its author by id and
/// a new photo or name shows everywhere at once.
class Directory extends ChangeNotifier {
  final Map<String, UserProfile> _users = <String, UserProfile>{};
  final Map<String, Venue> _venues = <String, Venue>{};
  final Map<String, Team> _teams = <String, Team>{};

  /// The cities the app is open in, from the server.
  List<City> cities = const <City>[];

  /// Adds what came along with an answer.
  void absorb(Json? included) {
    if (included == null || included.isEmpty) {
      return;
    }
    for (final Json j in included.objects('users')) {
      final UserProfile u = userFromJson(j);
      _users[u.id] = u;
    }
    for (final Json j in included.objects('teams')) {
      _teams[j.text('id')] = teamFromJson(j);
    }
    for (final Json j in included.objects('venues')) {
      _venues[j.text('id')] = venueFromJson(j);
    }
    notifyListeners();
  }

  /// Signing out: nothing of one person's view stays for the next.
  void clear() {
    _users.clear();
    _venues.clear();
    _teams.clear();
    notifyListeners();
  }

  // ---------------------------------------------------------------- people --

  UserProfile? find(String id) => _users[id];

  /// A person, or a blank one while their profile is on its way.
  UserProfile user(String id) => _users[id] ?? _blank(id);

  UserProfile? byUsername(String handle) {
    final String name = handle.replaceFirst('@', '').toLowerCase();
    for (final UserProfile u in _users.values) {
      if (u.username.toLowerCase() == name) {
        return u;
      }
    }
    return null;
  }

  void update(String id, UserProfile Function(UserProfile) change) {
    final UserProfile? u = _users[id];
    if (u != null) {
      _users[id] = change(u);
      notifyListeners();
    }
  }

  static UserProfile _blank(String id) => UserProfile(
    id: id,
    name: '…',
    nameEn: '…',
    username: '',
    city: const Bi('', ''),
    district: const Bi('', ''),
    position: PlayPosition.mid,
    joined: DateTime(2000),
    gone: true,
  );

  // ---------------------------------------------------------------- pitches --

  Venue? venue(String? id) => id == null ? null : _venues[id];

  /// The pitches people can book, the nearest first.
  List<Venue> get venues =>
      _venues.values.where((Venue v) => v.state == VenueState.active).toList()
        ..sort((Venue a, Venue b) => a.distanceKm.compareTo(b.distanceKm));

  void putVenue(Venue v) {
    _venues[v.id] = v;
    notifyListeners();
  }

  // ----------------------------------------------------------------- teams --

  Team? team(String? id) => id == null ? null : _teams[id];

  void putTeam(Team t) {
    _teams[t.id] = t;
    notifyListeners();
  }
}
