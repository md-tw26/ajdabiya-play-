import 'package:ajdabiya_play/core/util/bi.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';

// Everything a profile derives from a player's numbers, with no widgets in it
// so it can be tested on its own.

// ---------------------------------------------------------------- badges ----

/// What a player can earn by playing.
enum ProfileBadge { firstMatch, veteran, topScorer, playmaker, mvp, wall, hotStreak, popular }

/// How far a player is toward one badge.
class BadgeProgress {
  const BadgeProgress(this.badge, this.have, this.need);

  final ProfileBadge badge;
  final int have;
  final int need;

  bool get earned => have >= need;

  /// 0 to 1.
  double get fraction => need <= 0 ? 1 : (have / need).clamp(0.0, 1.0);
}

/// Wins in a row at the end of [form] (newest last): `['L','W','W']` is 2.
int winStreak(List<String> form) {
  int run = 0;
  for (int i = form.length - 1; i >= 0; i--) {
    if (form[i].toUpperCase() != 'W') {
      break;
    }
    run++;
  }
  return run;
}

/// Every badge with the player's progress, earned ones first, then the
/// nearest to being earned.
List<BadgeProgress> badgeProgress(UserProfile user) {
  final PlayerStats s = user.stats;
  final List<BadgeProgress> all = <BadgeProgress>[
    BadgeProgress(ProfileBadge.firstMatch, s.matches, 1),
    BadgeProgress(ProfileBadge.veteran, s.matches, 50),
    BadgeProgress(ProfileBadge.topScorer, s.goals, 20),
    BadgeProgress(ProfileBadge.playmaker, s.assists, 10),
    BadgeProgress(ProfileBadge.mvp, s.mvp, 3),
    BadgeProgress(ProfileBadge.wall, s.cleanSheets, 5),
    BadgeProgress(ProfileBadge.hotStreak, winStreak(s.form), 3),
    BadgeProgress(ProfileBadge.popular, user.followers, 100),
  ];
  all.sort((BadgeProgress a, BadgeProgress b) {
    if (a.earned != b.earned) {
      return a.earned ? -1 : 1;
    }
    final int byFraction = b.fraction.compareTo(a.fraction);
    return byFraction != 0 ? byFraction : a.badge.index.compareTo(b.badge.index);
  });
  return all;
}

// ---------------------------------------------------------- completeness ----

/// Things that make a profile worth opening.
enum ProfileTodo { bio, nameEn, team, firstPost, followPlayers }

/// How much of the profile is filled in, and what is left.
class Completeness {
  const Completeness({required this.done, required this.missing});

  final List<ProfileTodo> done;
  final List<ProfileTodo> missing;

  /// The name and username always exist, so a profile starts above zero.
  static const int _base = 2;

  int get percent => (((_base + done.length) / (_base + done.length + missing.length)) * 100).round();

  bool get complete => missing.isEmpty;

  /// What to suggest next, or null when everything is done.
  ProfileTodo? get next => missing.isEmpty ? null : missing.first;
}

Completeness completenessOf(UserProfile user, {required int posts, required int following}) {
  final Map<ProfileTodo, bool> checks = <ProfileTodo, bool>{
    ProfileTodo.bio: user.bio.trim().isNotEmpty,
    ProfileTodo.nameEn: user.nameEn.trim().isNotEmpty,
    ProfileTodo.team: user.teamId != null || user.lookingForTeam,
    ProfileTodo.firstPost: posts > 0,
    ProfileTodo.followPlayers: following >= 3,
  };
  return Completeness(
    done: <ProfileTodo>[
      for (final MapEntry<ProfileTodo, bool> e in checks.entries)
        if (e.value) e.key,
    ],
    missing: <ProfileTodo>[
      for (final MapEntry<ProfileTodo, bool> e in checks.entries)
        if (!e.value) e.key,
    ],
  );
}

// ---------------------------------------------------------------- levels ----

/// Experience points: every match, goal, assist, win, clean sheet and MVP
/// award counts.
int xpOf(PlayerStats s) =>
    s.matches * 10 + s.goals * 5 + s.assists * 3 + s.wins * 5 + s.cleanSheets * 4 + s.mvp * 25;

/// Points needed to reach [level]: 0, 100, 300, 600, 1000 …
int xpFor(int level) => level <= 1 ? 0 : 50 * level * (level - 1);

const int kMaxLevel = 99;

class XpLevel {
  const XpLevel({required this.level, required this.into, required this.span});

  final int level;

  /// Points gained since this level began.
  final int into;

  /// Points between this level and the next.
  final int span;

  double get fraction => span <= 0 ? 1 : (into / span).clamp(0.0, 1.0);
  int get toNext => (span - into).clamp(0, span);
}

XpLevel levelFor(int xp) {
  final int points = xp < 0 ? 0 : xp;
  int level = 1;
  while (level < kMaxLevel && points >= xpFor(level + 1)) {
    level++;
  }
  return XpLevel(level: level, into: points - xpFor(level), span: xpFor(level + 1) - xpFor(level));
}

/// What a level is called.
Bi levelTitle(int level) {
  if (level >= 20) {
    return const Bi('أسطورة', 'Legend');
  }
  if (level >= 10) {
    return const Bi('نجم', 'Star');
  }
  if (level >= 6) {
    return const Bi('لاعب نادي', 'Club player');
  }
  if (level >= 3) {
    return const Bi('هاوٍ', 'Amateur');
  }
  return const Bi('مبتدئ', 'Rookie');
}

// ------------------------------------------------------------- card tiers ----

/// The finish of the player card, from the overall rating.
enum CardTier { bronze, silver, gold, icon }

CardTier tierOf(int overall) {
  if (overall >= 90) {
    return CardTier.icon;
  }
  if (overall >= 80) {
    return CardTier.gold;
  }
  if (overall >= 65) {
    return CardTier.silver;
  }
  return CardTier.bronze;
}

// ----------------------------------------------------------------- stats ----

/// Goals per match, or 0 before the first match.
double goalsPerMatch(PlayerStats s) => s.matches == 0 ? 0 : s.goals / s.matches;

/// Goals and assists together, per match.
double contributionsPerMatch(PlayerStats s) => s.matches == 0 ? 0 : (s.goals + s.assists) / s.matches;

/// The best of the six attributes: its index into
/// `[pace, shooting, passing, dribbling, defending, physical]`.
int bestAttribute(PlayerStats s) {
  final List<int> v = <int>[s.pace, s.shooting, s.passing, s.dribbling, s.defending, s.physical];
  int best = 0;
  for (int i = 1; i < v.length; i++) {
    if (v[i] > v[best]) {
      best = i;
    }
  }
  return best;
}
