import 'package:ajdabiya_play/core/net/json.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/data/json/people_json.dart';
import 'package:ajdabiya_play/data/models/media_file.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';

List<T> _all<T extends Enum>(Json j, String key, List<T> values) => <T>[
  for (final T value in values)
    if (j.texts(key).contains(value.name)) value,
];

Venue venueFromJson(Json j) => Venue(
  id: j.text('id'),
  name: j.bi('name'),
  city: j.bi('city'),
  district: j.bi('district'),
  cityId: j.object('city')?.text('id') ?? '',
  districtId: j.object('district')?.text('id') ?? '',
  type: j.named('type', VenueType.values, VenueType.five),
  surface: j.named('surface', PitchSurface.values, PitchSurface.artificial),
  pricePerHour: j.whole('price_per_hour'),
  rating: j.real('rating'),
  reviewCount: j.whole('reviews'),
  facilities: _all(j, 'facilities', Facility.values),
  openHour: j.whole('open_hour'),
  closeHour: j.whole('close_hour'),
  distanceKm: j.real('distance_km'),
  latitude: j.realOrNull('latitude'),
  longitude: j.realOrNull('longitude'),
  ownerId: j.text('owner_id'),
  phone: j.text('phone'),
  about: j.bi('about'),
  imageVariant: j.whole('art'),
  photos: <MediaFile>[for (final Json p in j.objects('photos')) ?mediaFromJson(p)],
  state: j.named('state', VenueState.values, VenueState.active),
  favorite: j.flag('favorite'),
);

VenueReview reviewFromJson(Json j) =>
    VenueReview(userId: j.text('user_id'), stars: j.whole('stars'), text: j.text('text'), at: j.time('at'));

Booking bookingFromJson(Json j) {
  final DateTime start = j.time('start');
  final int minutes = j.whole('minutes');
  final bool over = !start.add(Duration(minutes: minutes)).isAfter(clockNow());
  return Booking(
    id: j.text('id'),
    venueId: j.text('venue_id'),
    userId: j.text('user_id'),
    start: start,
    minutes: minutes,
    total: j.whole('total'),
    method: j.named('method', PayMethod.values, PayMethod.cash),
    code: j.text('code'),
    createdAt: j.time('at'),
    status: switch (j.text('state')) {
      'held' => BookingStatus.pending,
      'confirmed' => over ? BookingStatus.completed : BookingStatus.confirmed,
      'noShow' => BookingStatus.noShow,
      'blocked' => BookingStatus.blocked,
      _ => BookingStatus.cancelled,
    },
    paid: j.flag('paid'),
    matchId: j.textOrNull('match_id'),
    holdUntil: j.timeOrNull('hold_until'),
    refunded: j.whole('refunded'),
    guestName: j.text('guest_name'),
    guestPhone: j.text('guest_phone'),
    note: j.text('note'),
  );
}

Team teamFromJson(Json j) => Team(
  id: j.text('id'),
  name: j.bi('name'),
  shortName: j.text('short_name'),
  colorValue: j.whole('color'),
  crest: mediaFromJson(j.object('crest')),
  bio: j.text('bio'),
  city: j.bi('city'),
  recruiting: j.flag('recruiting'),
  needs: _all(j, 'needs', PlayPosition.values),
  founded: j.time('founded'),
  wins: j.whole('wins'),
  draws: j.whole('draws'),
  losses: j.whole('losses'),
  goalsFor: j.whole('goals_for'),
  goalsAgainst: j.whole('goals_against'),
  closed: j.flag('closed'),
  members: <TeamMember>[
    for (final Json m in j.objects('members'))
      TeamMember(
        userId: m.text('user_id'),
        role: m.named('role', TeamRole.values, TeamRole.player),
        number: m.whole('number'),
      ),
  ],
);

JoinRequest requestFromJson(Json j) => JoinRequest(
  id: j.text('id'),
  teamId: j.text('team_id'),
  userId: j.text('user_id'),
  message: j.text('message'),
  at: j.time('at'),
  isInvite: j.flag('invite'),
);

MatchGame matchFromJson(Json j) => MatchGame(
  id: j.text('id'),
  kind: j.named('kind', MatchKind.values, MatchKind.open),
  start: j.time('start'),
  minutes: j.whole('minutes'),
  venueId: j.text('venue_id'),
  createdBy: j.text('created_by'),
  playersNeeded: j.whole('players_needed'),
  costPerPlayer: j.whole('cost_per_player'),
  level: j.named('level', PlayerLevel.values, PlayerLevel.intermediate),
  note: j.text('note'),
  teamAId: j.textOrNull('team_a_id'),
  teamBId: j.textOrNull('team_b_id'),
  status: j.named('state', MatchStatus.values, MatchStatus.open),
  scoreA: j.wholeOrNull('score_a'),
  scoreB: j.wholeOrNull('score_b'),
  mvpId: j.textOrNull('mvp_id'),
  resultBy: j.textOrNull('result_by'),
  resultConfirmed: j.flag('result_confirmed'),
  canConfirm: j.flag('can_confirm'),
  bookingId: j.textOrNull('booking_id'),
  players: <MatchPlayer>[
    for (final Json p in j.objects('players'))
      MatchPlayer(
        userId: p.text('user_id'),
        side: p.text('side'),
        goals: p.whole('goals'),
        assists: p.whole('assists'),
      ),
  ],
);

Challenge challengeFromJson(Json j) => Challenge(
  id: j.text('id'),
  fromTeamId: j.text('from_team_id'),
  toTeamId: j.text('to_team_id'),
  proposedAt: j.time('at'),
  venueId: j.textOrNull('venue_id'),
  message: j.text('message'),
  status: j.named('state', ChallengeStatus.values, ChallengeStatus.pending),
  createdAt: j.time('sent_at'),
  matchId: j.textOrNull('match_id'),
);

Tournament tournamentFromJson(Json j) => Tournament(
  id: j.text('id'),
  name: j.bi('name'),
  organizerId: j.text('organizer_id'),
  status: j.named('state', TournamentStatus.values, TournamentStatus.registration),
  start: DateTime.tryParse(j.text('first_day')) ?? DateTime(2000),
  end: DateTime.tryParse(j.text('last_day')) ?? DateTime(2000),
  maxTeams: j.whole('max_teams'),
  teamIds: j.texts('team_ids'),
  fee: j.whole('fee'),
  prize: j.whole('prize'),
  about: j.bi('about'),
  venueId: j.textOrNull('venue_id'),
  championId: j.textOrNull('champion_id'),
  fixtures: <Fixture>[
    for (final Json f in j.objects('fixtures'))
      Fixture(
        id: f.text('id'),
        round: f.whole('round'),
        teamA: f.text('team_a'),
        teamB: f.text('team_b'),
        at: f.time('at'),
        venueId: f.textOrNull('venue_id'),
        scoreA: f.wholeOrNull('score_a'),
        scoreB: f.wholeOrNull('score_b'),
        goals: <FixtureGoal>[
          for (final Json g in f.objects('scorers')) FixtureGoal(g.text('player_id'), g.whole('count')),
        ],
      ),
  ],
  scorers: <Scorer>[
    for (final Json s in j.objects('scorers'))
      Scorer(userId: s.text('user_id'), teamId: s.text('team_id'), goals: s.whole('goals')),
  ],
);
