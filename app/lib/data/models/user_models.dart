import 'package:ajdabiya_play/core/util/bi.dart';
import 'package:ajdabiya_play/data/models/media_file.dart';

/// The account types of the master brief. Employees and admins are created by
/// owners and the system; the register form offers the other four.
enum AccountRole { player, captain, venueOwner, organizer, venueEmployee, admin }

extension AccountRoleText on AccountRole {
  Bi get label => switch (this) {
    AccountRole.player => const Bi('لاعب', 'Player'),
    AccountRole.captain => const Bi('قائد فريق', 'Team captain'),
    AccountRole.venueOwner => const Bi('صاحب ملعب', 'Venue owner'),
    AccountRole.organizer => const Bi('منظم بطولات', 'Tournament organizer'),
    AccountRole.venueEmployee => const Bi('موظف ملعب', 'Venue staff'),
    AccountRole.admin => const Bi('مدير النظام', 'Admin'),
  };

  Bi get blurb => switch (this) {
    AccountRole.player => const Bi('ألعب وأنضم للمباريات والفرق', 'Play, join matches and teams'),
    AccountRole.captain => const Bi('أدير فريقي وأتحدى الفرق الأخرى', 'Run my team and challenge others'),
    AccountRole.venueOwner => const Bi('أعرض ملعبي وأستقبل الحجوزات', 'List my pitch and take bookings'),
    AccountRole.organizer => const Bi('أنظم بطولات وأسجل الفرق', 'Organise tournaments and sign up teams'),
    AccountRole.venueEmployee => const Bi('أدير حجوزات الملعب', 'Manage pitch bookings'),
    AccountRole.admin => const Bi('إدارة المنصة', 'Platform admin'),
  };

  bool get selectableAtSignUp =>
      this == AccountRole.player ||
      this == AccountRole.captain ||
      this == AccountRole.venueOwner ||
      this == AccountRole.organizer;
}

enum PlayPosition { gk, def, mid, fwd }

extension PlayPositionText on PlayPosition {
  Bi get label => switch (this) {
    PlayPosition.gk => const Bi('حارس مرمى', 'Goalkeeper'),
    PlayPosition.def => const Bi('مدافع', 'Defender'),
    PlayPosition.mid => const Bi('لاعب وسط', 'Midfielder'),
    PlayPosition.fwd => const Bi('مهاجم', 'Forward'),
  };

  String get code => switch (this) {
    PlayPosition.gk => 'GK',
    PlayPosition.def => 'DEF',
    PlayPosition.mid => 'MID',
    PlayPosition.fwd => 'FWD',
  };
}

enum PreferredFoot { right, left, both }

extension PreferredFootText on PreferredFoot {
  Bi get label => switch (this) {
    PreferredFoot.right => const Bi('اليمنى', 'Right'),
    PreferredFoot.left => const Bi('اليسرى', 'Left'),
    PreferredFoot.both => const Bi('كلتاهما', 'Both'),
  };
}

enum PlayerLevel { beginner, intermediate, advanced, pro }

extension PlayerLevelText on PlayerLevel {
  Bi get label => switch (this) {
    PlayerLevel.beginner => const Bi('مبتدئ', 'Beginner'),
    PlayerLevel.intermediate => const Bi('متوسط', 'Intermediate'),
    PlayerLevel.advanced => const Bi('متقدم', 'Advanced'),
    PlayerLevel.pro => const Bi('محترف', 'Semi-pro'),
  };
}

/// Career numbers and the six card attributes (0–99).
class PlayerStats {
  const PlayerStats({
    this.matches = 0,
    this.goals = 0,
    this.assists = 0,
    this.mvp = 0,
    this.wins = 0,
    this.draws = 0,
    this.losses = 0,
    this.cleanSheets = 0,
    this.rating = 0,
    this.pace = 50,
    this.shooting = 50,
    this.passing = 50,
    this.dribbling = 50,
    this.defending = 50,
    this.physical = 50,
    this.form = const <String>[],
    this.goalsByMonth = const <int>[],
  });

  final int matches;
  final int goals;
  final int assists;
  final int mvp;
  final int wins;
  final int draws;
  final int losses;
  final int cleanSheets;

  /// Average peer rating, 0–10.
  final double rating;
  final int pace;
  final int shooting;
  final int passing;
  final int dribbling;
  final int defending;
  final int physical;

  /// The last results, newest last: 'W', 'D' or 'L'.
  final List<String> form;

  /// Goals in each of the last six months, oldest first.
  final List<int> goalsByMonth;

  /// The overall rating on the player card.
  int get overall => ((pace + shooting + passing + dribbling + defending + physical) / 6).round();

  double get winRate => matches == 0 ? 0 : wins / matches;
}

/// How one person stands with another. Following a private account waits for
/// an answer.
enum FollowState { none, pending, accepted }

class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.nameEn,
    required this.username,
    required this.city,
    required this.district,
    required this.position,
    required this.joined,
    this.bio = '',
    this.foot = PreferredFoot.right,
    this.level = PlayerLevel.intermediate,
    this.role = AccountRole.player,
    this.teamId,
    this.verified = false,
    this.followers = 0,
    this.following = 0,
    this.postsCount = 0,
    this.number = 10,
    this.lookingForTeam = false,
    this.stats = const PlayerStats(),
    this.statsHidden = false,
    this.cityId = '',
    this.districtId = '',
    this.avatar,
    this.isPrivate = false,
    this.gone = false,
    this.online = false,
    this.follow = FollowState.none,
    this.followsMe = false,
    this.blocked = false,
  });

  final String id;
  final String name;
  final String nameEn;
  final String username;
  final String bio;
  final Bi city;
  final Bi district;
  final PlayPosition position;
  final PreferredFoot foot;
  final PlayerLevel level;
  final AccountRole role;
  final String? teamId;
  final bool verified;
  final int followers;
  final int following;
  final int postsCount;
  final int number;
  final bool lookingForTeam;
  final PlayerStats stats;

  /// The person keeps their statistics to themselves.
  final bool statsHidden;
  final DateTime joined;
  final String cityId;
  final String districtId;
  final MediaFile? avatar;

  /// Only people this account accepted see its posts.
  final bool isPrivate;

  /// The account was closed; only the empty shell is left.
  final bool gone;

  /// Seen by the server a moment ago. Live changes are in the chat controller.
  final bool online;

  /// Whether the signed-in person follows this one.
  final FollowState follow;
  final bool followsMe;
  final bool blocked;

  /// The small picture for avatars, or null.
  String? get photo => avatar?.thumb;

  String displayName({required bool arabic}) => arabic ? name : (nameEn.isEmpty ? name : nameEn);

  UserProfile copyWith({
    String? name,
    String? nameEn,
    String? username,
    String? bio,
    Bi? city,
    Bi? district,
    PlayPosition? position,
    PreferredFoot? foot,
    PlayerLevel? level,
    AccountRole? role,
    String? teamId,
    bool clearTeam = false,
    bool? verified,
    int? followers,
    int? following,
    int? postsCount,
    int? number,
    bool? lookingForTeam,
    PlayerStats? stats,
    bool? online,
    FollowState? follow,
    bool? blocked,
  }) {
    return UserProfile(
      id: id,
      name: name ?? this.name,
      nameEn: nameEn ?? this.nameEn,
      username: username ?? this.username,
      bio: bio ?? this.bio,
      city: city ?? this.city,
      district: district ?? this.district,
      position: position ?? this.position,
      foot: foot ?? this.foot,
      level: level ?? this.level,
      role: role ?? this.role,
      teamId: clearTeam ? null : (teamId ?? this.teamId),
      verified: verified ?? this.verified,
      followers: followers ?? this.followers,
      following: following ?? this.following,
      postsCount: postsCount ?? this.postsCount,
      number: number ?? this.number,
      lookingForTeam: lookingForTeam ?? this.lookingForTeam,
      stats: stats ?? this.stats,
      statsHidden: statsHidden,
      joined: joined,
      cityId: cityId,
      districtId: districtId,
      avatar: avatar,
      isPrivate: isPrivate,
      gone: gone,
      online: online ?? this.online,
      follow: follow ?? this.follow,
      followsMe: followsMe,
      blocked: blocked ?? this.blocked,
    );
  }
}

// --------------------------------------------------------- the own account --

/// Who may start a conversation: anyone, only the people one follows, or nobody.
enum MessagePolicy { everyone, followers, nobody }

/// The privacy and alert switches. They live on the server, so they are the
/// same on every device.
class AccountSettings {
  const AccountSettings({
    this.privateAccount = false,
    this.showOnline = true,
    this.showStats = true,
    this.messagePolicy = MessagePolicy.everyone,
    this.pushLikes = true,
    this.pushComments = true,
    this.pushMatches = true,
    this.pushBookings = true,
    this.pushNews = true,
  });

  final bool privateAccount;
  final bool showOnline;
  final bool showStats;
  final MessagePolicy messagePolicy;
  final bool pushLikes;
  final bool pushComments;
  final bool pushMatches;
  final bool pushBookings;
  final bool pushNews;

  AccountSettings copyWith({
    bool? privateAccount,
    bool? showOnline,
    bool? showStats,
    MessagePolicy? messagePolicy,
    bool? pushLikes,
    bool? pushComments,
    bool? pushMatches,
    bool? pushBookings,
    bool? pushNews,
  }) => AccountSettings(
    privateAccount: privateAccount ?? this.privateAccount,
    showOnline: showOnline ?? this.showOnline,
    showStats: showStats ?? this.showStats,
    messagePolicy: messagePolicy ?? this.messagePolicy,
    pushLikes: pushLikes ?? this.pushLikes,
    pushComments: pushComments ?? this.pushComments,
    pushMatches: pushMatches ?? this.pushMatches,
    pushBookings: pushBookings ?? this.pushBookings,
    pushNews: pushNews ?? this.pushNews,
  );
}

/// What only the person themselves sees of their account.
class OwnAccount {
  const OwnAccount({
    required this.id,
    required this.phone,
    required this.email,
    required this.profileDone,
    required this.settings,
  });

  final String id;
  final String phone;
  final String email;

  /// Whether the one-time football profile was filled in (or skipped).
  final bool profileDone;
  final AccountSettings settings;

  OwnAccount withSettings(AccountSettings changed) =>
      OwnAccount(id: id, phone: phone, email: email, profileDone: profileDone, settings: changed);
}
