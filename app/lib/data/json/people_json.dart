import 'package:ajdabiya_play/core/net/json.dart';
import 'package:ajdabiya_play/core/util/bi.dart';
import 'package:ajdabiya_play/data/geo.dart';
import 'package:ajdabiya_play/data/models/media_file.dart';
import 'package:ajdabiya_play/data/models/misc_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';

MediaFile? mediaFromJson(Json? j) => j == null
    ? null
    : MediaFile(
        id: j.text('id'),
        url: j.text('url'),
        thumb: j.text('thumb'),
        isVideo: j.text('kind') == 'video',
        width: j.whole('width'),
        height: j.whole('height'),
        seconds: j.whole('seconds'),
      );

City cityFromJson(Json j) => City(j.text('id'), Bi(j.text('ar'), j.text('en')), <Place>[
  for (final Json d in j.objects('districts')) Place(d.text('id'), Bi(d.text('ar'), d.text('en'))),
]);

UserProfile userFromJson(Json j) => UserProfile(
  id: j.text('id'),
  name: j.text('name'),
  nameEn: j.text('name_en'),
  username: j.text('username'),
  bio: j.text('bio'),
  city: j.bi('city'),
  district: j.bi('district'),
  cityId: j.object('city')?.text('id') ?? '',
  districtId: j.object('district')?.text('id') ?? '',
  position: j.named('position', PlayPosition.values, PlayPosition.mid),
  foot: j.named('foot', PreferredFoot.values, PreferredFoot.right),
  level: j.named('level', PlayerLevel.values, PlayerLevel.intermediate),
  role: j.named('role', AccountRole.values, AccountRole.player),
  number: j.whole('number'),
  verified: j.flag('verified'),
  lookingForTeam: j.flag('looking_for_team'),
  teamId: j.textOrNull('team_id'),
  avatar: mediaFromJson(j.object('avatar')),
  followers: j.whole('followers'),
  following: j.whole('following'),
  postsCount: j.whole('posts'),
  joined: j.time('joined'),
  isPrivate: j.flag('private'),
  gone: j.flag('gone'),
  online: j.flag('online'),
  stats: _stats(j.object('stats')),
  statsHidden: j.object('stats') == null,
  follow: j.named('i_follow', FollowState.values, FollowState.none),
  followsMe: j.flag('follows_me'),
  blocked: j.flag('blocked'),
);

PlayerStats _stats(Json? j) => j == null
    ? const PlayerStats()
    : PlayerStats(
        matches: j.whole('matches'),
        goals: j.whole('goals'),
        assists: j.whole('assists'),
        mvp: j.whole('mvp'),
        wins: j.whole('wins'),
        draws: j.whole('draws'),
        losses: j.whole('losses'),
        cleanSheets: j.whole('clean_sheets'),
        rating: j.real('rating'),
        pace: j.whole('pace'),
        shooting: j.whole('shooting'),
        passing: j.whole('passing'),
        dribbling: j.whole('dribbling'),
        defending: j.whole('defending'),
        physical: j.whole('physical'),
        form: j.texts('form'),
        goalsByMonth: j.wholes('goals_by_month'),
      );

OwnAccount accountFromJson(Json j) {
  final Json s = j.object('settings') ?? const <String, dynamic>{};
  return OwnAccount(
    id: j.text('id'),
    phone: j.text('phone'),
    email: j.text('email'),
    profileDone: j.flag('profile_done'),
    settings: AccountSettings(
      privateAccount: s.flag('private_account'),
      showOnline: s.flag('show_online'),
      showStats: s.flag('show_stats'),
      messagePolicy: s.named('message_policy', MessagePolicy.values, MessagePolicy.everyone),
      pushLikes: s.flag('push_likes'),
      pushComments: s.flag('push_comments'),
      pushMatches: s.flag('push_matches'),
      pushBookings: s.flag('push_bookings'),
      pushNews: s.flag('push_news'),
    ),
  );
}

AuthSession sessionFromJson(Json j) => AuthSession(
  id: j.text('id'),
  device: j.text('device'),
  platform: j.text('platform'),
  ip: j.text('ip'),
  lastActive: j.time('last_active'),
  current: j.flag('current'),
);
