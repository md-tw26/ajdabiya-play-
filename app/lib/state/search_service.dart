import 'dart:async';

import 'package:ajdabiya_play/core/net/json.dart';
import 'package:ajdabiya_play/data/json/play_json.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/social_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/state/app_core.dart';
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:ajdabiya_play/state/social_controller.dart';
import 'package:ajdabiya_play/state/tournament_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum SearchScope { all, players, teams, venues, posts, tournaments }

/// Narrowing on top of the words: a position, "looking for a team", a pitch
/// size or a price ceiling.
class SearchFilters {
  const SearchFilters({this.position, this.lookingForTeam = false, this.venueType, this.maxPrice});

  final PlayPosition? position;
  final bool lookingForTeam;
  final VenueType? venueType;
  final int? maxPrice;

  bool get active => position != null || lookingForTeam || venueType != null || maxPrice != null;

  SearchFilters copyWith({
    PlayPosition? position,
    bool clearPosition = false,
    bool? lookingForTeam,
    VenueType? venueType,
    bool clearVenueType = false,
    int? maxPrice,
    bool clearMaxPrice = false,
  }) => SearchFilters(
    position: clearPosition ? null : (position ?? this.position),
    lookingForTeam: lookingForTeam ?? this.lookingForTeam,
    venueType: clearVenueType ? null : (venueType ?? this.venueType),
    maxPrice: clearMaxPrice ? null : (maxPrice ?? this.maxPrice),
  );
}

class SearchResults {
  const SearchResults({
    this.players = const <UserProfile>[],
    this.teams = const <Team>[],
    this.venues = const <Venue>[],
    this.posts = const <Post>[],
    this.tournaments = const <Tournament>[],
    this.tags = const <TrendingTag>[],
  });

  final List<UserProfile> players;
  final List<Team> teams;
  final List<Venue> venues;
  final List<Post> posts;
  final List<Tournament> tournaments;
  final List<TrendingTag> tags;

  int get total =>
      players.length + teams.length + venues.length + posts.length + tournaments.length + tags.length;

  bool get isEmpty => total == 0;
}

/// Search across people, teams, pitches, posts and tournaments. The server
/// searches (it folds Arabic spelling, so "احمد" finds "أحمد"); this keeps the
/// recent words on the phone and ignores answers that arrive too late.
class SearchService extends ChangeNotifier {
  SearchService(this._core, this._social, this._tournaments);

  static const String _saved = 'recent_searches';

  final AppCore _core;
  final SocialController _social;
  final TournamentController _tournaments;
  SharedPreferences? _store;
  int _asked = 0;

  List<String> _recents = <String>[];

  List<String> get recents => List<String>.unmodifiable(_recents);

  void load(SharedPreferences store) {
    _store = store;
    _recents = store.getStringList(_saved) ?? <String>[];
  }

  void _keep() {
    unawaited(_store?.setStringList(_saved, _recents));
    notifyListeners();
  }

  void remember(String query) {
    final String q = query.trim();
    if (q.length < 2) {
      return;
    }
    _recents = <String>[q, ..._recents.where((String r) => r != q)].take(8).toList();
    _keep();
  }

  void forget(String query) {
    _recents = _recents.where((String r) => r != query).toList();
    _keep();
  }

  void clearRecents() {
    _recents = <String>[];
    _keep();
  }

  /// Players only, for the "pick a person" sheets.
  Future<Outcome<List<UserProfile>>> people(String query) => attempt(() async {
    final Json answer = await _core.get('/search/', <String, Object?>{'q': query.trim(), 'scope': 'players'});
    return answer.texts('players').map(_core.directory.find).nonNulls.toList();
  });

  /// Null when a newer search started before this one was answered.
  Future<Outcome<SearchResults>?> run(
    String query, {
    SearchScope scope = SearchScope.all,
    SearchFilters filters = const SearchFilters(),
  }) async {
    final int turn = ++_asked;
    if (query.trim().isEmpty && !filters.active) {
      return const Outcome<SearchResults>.ok(SearchResults());
    }
    final Outcome<SearchResults> r = await attempt(() async {
      final Json answer = await _core.get('/search/', <String, Object?>{
        'q': query.trim(),
        'scope': scope.name,
        'position': filters.position?.name,
        if (filters.lookingForTeam) 'looking': 'true',
        'venue_type': filters.venueType?.name,
        'max_price': filters.maxPrice,
      });
      final List<Team> teams = answer.objects('teams').map(teamFromJson).toList()
        ..forEach(_core.directory.putTeam);
      final List<Venue> venues = answer.objects('venues').map(venueFromJson).toList()
        ..forEach(_core.directory.putVenue);
      return SearchResults(
        players: answer.texts('players').map(_core.directory.find).nonNulls.toList(),
        teams: teams,
        venues: venues,
        posts: _social.adopt(answer),
        tournaments: _tournaments.adopt(answer),
        tags: SocialController.tagsFromJson(answer),
      );
    });
    return turn == _asked ? r : null;
  }
}
