import 'package:ajdabiya_play/core/util/bi.dart';
import 'package:ajdabiya_play/data/models/media_file.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';

// ----------------------------------------------------------------- Venue ----

enum VenueType { five, seven, eleven }

extension VenueTypeText on VenueType {
  String get code => switch (this) {
    VenueType.five => '5v5',
    VenueType.seven => '7v7',
    VenueType.eleven => '11v11',
  };

  int get players => switch (this) {
    VenueType.five => 10,
    VenueType.seven => 14,
    VenueType.eleven => 22,
  };
}

enum PitchSurface { artificial, natural, indoor }

extension PitchSurfaceText on PitchSurface {
  Bi get label => switch (this) {
    PitchSurface.artificial => const Bi('عشب صناعي', 'Artificial turf'),
    PitchSurface.natural => const Bi('عشب طبيعي', 'Natural grass'),
    PitchSurface.indoor => const Bi('مغطى', 'Indoor'),
  };
}

enum Facility { lighting, parking, lockers, cafe, water, firstAid, seating, wifi }

extension FacilityText on Facility {
  Bi get label => switch (this) {
    Facility.lighting => const Bi('إضاءة ليلية', 'Floodlights'),
    Facility.parking => const Bi('موقف سيارات', 'Parking'),
    Facility.lockers => const Bi('غرف تبديل', 'Changing rooms'),
    Facility.cafe => const Bi('كافتيريا', 'Café'),
    Facility.water => const Bi('مياه شرب', 'Drinking water'),
    Facility.firstAid => const Bi('إسعافات أولية', 'First aid'),
    Facility.seating => const Bi('مدرجات', 'Seating'),
    Facility.wifi => const Bi('واي فاي', 'Wi-Fi'),
  };
}

class VenueReview {
  const VenueReview({required this.userId, required this.stars, required this.text, required this.at});

  final String userId;
  final int stars;
  final String text;
  final DateTime at;
}

/// A new pitch waits for the team's approval; its owner can pause it.
enum VenueState { pending, active, paused }

class Venue {
  const Venue({
    required this.id,
    required this.name,
    required this.district,
    required this.pricePerHour,
    required this.type,
    required this.surface,
    required this.rating,
    required this.reviewCount,
    required this.facilities,
    required this.openHour,
    required this.closeHour,
    required this.distanceKm,
    required this.ownerId,
    required this.phone,
    required this.about,
    this.city = const Bi('أجدابيا', 'Ajdabiya'),
    this.cityId = '',
    this.districtId = '',
    this.imageVariant = 0,
    this.photos = const <MediaFile>[],
    this.latitude,
    this.longitude,
    this.state = VenueState.active,
    this.favorite = false,
  });

  final String id;
  final Bi name;
  final Bi district;
  final Bi city;
  final int pricePerHour;
  final VenueType type;
  final PitchSurface surface;
  final double rating;
  final int reviewCount;
  final List<Facility> facilities;

  /// Opening and closing hour, 24h. A closing hour of 26 means 2 a.m.
  final int openHour;
  final int closeHour;
  final double distanceKm;
  final String ownerId;
  final String phone;
  final Bi about;
  final String cityId;
  final String districtId;

  /// Which drawn picture stands in until the owner adds photos.
  final int imageVariant;
  final List<MediaFile> photos;
  final double? latitude;
  final double? longitude;
  final VenueState state;

  /// On the signed-in person's list of favourites.
  final bool favorite;

  bool get onMap => latitude != null && longitude != null;
}

// --------------------------------------------------------------- Booking ----

/// [completed] is a confirmed booking whose time has passed; [blocked] is an
/// hour the pitch closed itself.
enum BookingStatus { pending, confirmed, cancelled, completed, noShow, blocked }

enum PayMethod { wallet, card, cash }

extension PayMethodText on PayMethod {
  Bi get label => switch (this) {
    PayMethod.wallet => const Bi('المحفظة', 'Wallet'),
    PayMethod.card => const Bi('بطاقة مصرفية', 'Bank card'),
    PayMethod.cash => const Bi('نقداً في الملعب', 'Cash at the pitch'),
  };
}

class Booking {
  Booking({
    required this.id,
    required this.venueId,
    required this.userId,
    required this.start,
    required this.minutes,
    required this.total,
    required this.method,
    required this.code,
    required this.createdAt,
    this.status = BookingStatus.confirmed,
    this.paid = false,
    this.matchId,
    this.holdUntil,
    this.refunded = 0,
    this.guestName = '',
    this.guestPhone = '',
    this.note = '',
  });

  final String id;
  final String venueId;

  /// Empty for an hour the pitch wrote in itself.
  final String userId;
  final DateTime start;
  final int minutes;
  final int total;
  final PayMethod method;
  final String code;
  final DateTime createdAt;
  final BookingStatus status;
  final bool paid;
  final String? matchId;

  /// While paying: when the hour goes back to everyone.
  final DateTime? holdUntil;

  /// What came back to the wallet after a cancellation.
  final int refunded;

  /// Who is coming. Only the pitch sees this.
  final String guestName;
  final String guestPhone;
  final String note;

  DateTime get end => start.add(Duration(minutes: minutes));

  bool overlaps(DateTime otherStart, int otherMinutes) {
    final DateTime otherEnd = otherStart.add(Duration(minutes: otherMinutes));
    return start.isBefore(otherEnd) && otherStart.isBefore(end);
  }

  bool get active => status == BookingStatus.confirmed || status == BookingStatus.pending;
}

// ---------------------------------------------------------------- Teams ----

enum TeamRole { captain, vice, player }

class TeamMember {
  const TeamMember({required this.userId, required this.role, required this.number});

  final String userId;
  final TeamRole role;
  final int number;

  TeamMember copyWith({TeamRole? role, int? number}) =>
      TeamMember(userId: userId, role: role ?? this.role, number: number ?? this.number);
}

enum RequestStatus { pending, accepted, declined }

class JoinRequest {
  JoinRequest({
    required this.id,
    required this.teamId,
    required this.userId,
    required this.message,
    required this.at,
    this.status = RequestStatus.pending,
    this.isInvite = false,
  });

  final String id;
  final String teamId;
  final String userId;
  final String message;
  final DateTime at;
  RequestStatus status;

  /// `true` when the team asked the player, `false` when the player asked the
  /// team.
  final bool isInvite;
}

class Team {
  const Team({
    required this.id,
    required this.name,
    required this.shortName,
    required this.colorValue,
    required this.members,
    required this.founded,
    this.city = const Bi('أجدابيا', 'Ajdabiya'),
    this.wins = 0,
    this.draws = 0,
    this.losses = 0,
    this.goalsFor = 0,
    this.goalsAgainst = 0,
    this.bio = '',
    this.recruiting = false,
    this.needs = const <PlayPosition>[],
    this.crest,
    this.closed = false,
  });

  final String id;
  final Bi name;
  final String shortName;

  /// The team's own color (ARGB). It stays inside the crest.
  final int colorValue;
  final List<TeamMember> members;
  final DateTime founded;
  final Bi city;
  final int wins;
  final int draws;
  final int losses;
  final int goalsFor;
  final int goalsAgainst;
  final String bio;
  final bool recruiting;
  final List<PlayPosition> needs;

  /// The team's own badge, if it uploaded one.
  final MediaFile? crest;

  /// Its last player left.
  final bool closed;

  int get played => wins + draws + losses;

  TeamMember? get captain {
    for (final TeamMember m in members) {
      if (m.role == TeamRole.captain) {
        return m;
      }
    }
    return null;
  }

  bool has(String userId) => members.any((TeamMember m) => m.userId == userId);

  TeamRole? roleOf(String userId) {
    for (final TeamMember m in members) {
      if (m.userId == userId) {
        return m.role;
      }
    }
    return null;
  }
}

// -------------------------------------------------------------- Matches ----

enum MatchKind { open, friendly, challenge }

enum MatchStatus { open, confirmed, finished, cancelled }

/// Someone in a match, and what they did in it once it was played.
class MatchPlayer {
  const MatchPlayer({required this.userId, this.side = '', this.goals = 0, this.assists = 0});

  final String userId;

  /// "a", "b", or empty while the sides are not decided.
  final String side;
  final int goals;
  final int assists;
}

class MatchGame {
  const MatchGame({
    required this.id,
    required this.kind,
    required this.start,
    required this.minutes,
    required this.venueId,
    required this.createdBy,
    required this.playersNeeded,
    required this.costPerPlayer,
    required this.players,
    this.teamAId,
    this.teamBId,
    this.status = MatchStatus.open,
    this.scoreA,
    this.scoreB,
    this.level = PlayerLevel.intermediate,
    this.note = '',
    this.resultBy,
    this.resultConfirmed = false,
    this.canConfirm = false,
    this.mvpId,
    this.bookingId,
  });

  final String id;
  final MatchKind kind;
  final DateTime start;
  final int minutes;
  final String venueId;
  final String createdBy;

  /// Total players the pitch needs (10 for 5v5).
  final int playersNeeded;
  final int costPerPlayer;
  final List<MatchPlayer> players;
  final String? teamAId;
  final String? teamBId;
  final MatchStatus status;
  final int? scoreA;
  final int? scoreB;
  final PlayerLevel level;
  final String note;

  /// Who entered the result; the other side must confirm it.
  final String? resultBy;
  final bool resultConfirmed;

  /// The result waits for the signed-in person's answer.
  final bool canConfirm;

  /// The player of the match.
  final String? mvpId;
  final String? bookingId;

  DateTime get end => start.add(Duration(minutes: minutes));

  Iterable<String> get playerIds => players.map((MatchPlayer p) => p.userId);

  int get spotsLeft => playersNeeded - players.length;
  bool get full => spotsLeft <= 0;
}

enum ChallengeStatus { pending, accepted, declined, countered }

class Challenge {
  const Challenge({
    required this.id,
    required this.fromTeamId,
    required this.toTeamId,
    required this.proposedAt,
    required this.createdAt,
    this.venueId,
    this.message = '',
    this.status = ChallengeStatus.pending,
    this.matchId,
  });

  final String id;
  final String fromTeamId;
  final String toTeamId;
  final DateTime proposedAt;
  final String? venueId;
  final String message;
  final DateTime createdAt;
  final ChallengeStatus status;

  /// The match it became when it was accepted.
  final String? matchId;
}

// ----------------------------------------------------------- Tournaments ----

enum TournamentStatus { registration, ongoing, finished, cancelled }

/// Who scored in a fixture, and how often.
class FixtureGoal {
  const FixtureGoal(this.userId, this.count);

  final String userId;
  final int count;
}

class Fixture {
  const Fixture({
    required this.id,
    required this.round,
    required this.teamA,
    required this.teamB,
    required this.at,
    this.scoreA,
    this.scoreB,
    this.venueId,
    this.goals = const <FixtureGoal>[],
  });

  final String id;
  final int round;
  final String teamA;
  final String teamB;
  final DateTime at;
  final int? scoreA;
  final int? scoreB;
  final String? venueId;
  final List<FixtureGoal> goals;

  bool get played => scoreA != null && scoreB != null;
}

class Scorer {
  const Scorer({required this.userId, required this.teamId, required this.goals});

  final String userId;
  final String teamId;
  final int goals;
}

class StandingRow {
  StandingRow(this.teamId);

  final String teamId;
  int played = 0;
  int won = 0;
  int drawn = 0;
  int lost = 0;
  int goalsFor = 0;
  int goalsAgainst = 0;

  int get points => won * 3 + drawn;
  int get goalDiff => goalsFor - goalsAgainst;
}

class Tournament {
  const Tournament({
    required this.id,
    required this.name,
    required this.organizerId,
    required this.status,
    required this.start,
    required this.end,
    required this.maxTeams,
    required this.teamIds,
    required this.fee,
    required this.prize,
    required this.fixtures,
    required this.scorers,
    required this.about,
    this.venueId,
    this.championId,
    this.format = const Bi('دوري من دور واحد', 'Single round-robin'),
  });

  final String id;
  final Bi name;
  final String organizerId;
  final TournamentStatus status;
  final DateTime start;
  final DateTime end;
  final int maxTeams;
  final List<String> teamIds;
  final int fee;
  final int prize;
  final List<Fixture> fixtures;
  final List<Scorer> scorers;
  final Bi about;
  final String? venueId;
  final String? championId;
  final Bi format;

  bool get registrationOpen => status == TournamentStatus.registration && teamIds.length < maxTeams;

  /// The league table, computed from the played fixtures.
  List<StandingRow> standings() {
    final Map<String, StandingRow> rows = <String, StandingRow>{
      for (final String id in teamIds) id: StandingRow(id),
    };
    for (final Fixture f in fixtures) {
      if (!f.played) {
        continue;
      }
      final StandingRow a = rows.putIfAbsent(f.teamA, () => StandingRow(f.teamA));
      final StandingRow b = rows.putIfAbsent(f.teamB, () => StandingRow(f.teamB));
      a
        ..played += 1
        ..goalsFor += f.scoreA!
        ..goalsAgainst += f.scoreB!;
      b
        ..played += 1
        ..goalsFor += f.scoreB!
        ..goalsAgainst += f.scoreA!;
      if (f.scoreA! > f.scoreB!) {
        a.won += 1;
        b.lost += 1;
      } else if (f.scoreA! < f.scoreB!) {
        b.won += 1;
        a.lost += 1;
      } else {
        a.drawn += 1;
        b.drawn += 1;
      }
    }
    final List<StandingRow> list = rows.values.toList()
      ..sort((StandingRow x, StandingRow y) {
        final int byPoints = y.points.compareTo(x.points);
        if (byPoints != 0) {
          return byPoints;
        }
        final int byDiff = y.goalDiff.compareTo(x.goalDiff);
        if (byDiff != 0) {
          return byDiff;
        }
        return y.goalsFor.compareTo(x.goalsFor);
      });
    return list;
  }
}
