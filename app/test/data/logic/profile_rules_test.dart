import 'package:ajdabiya_play/core/util/bi.dart';
import 'package:ajdabiya_play/data/logic/profile_rules.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:flutter_test/flutter_test.dart';

void check(String name, bool ok) => expect(ok, isTrue, reason: name);

UserProfile user({
  PlayerStats stats = const PlayerStats(),
  String bio = '',
  String nameEn = '',
  String? teamId,
  bool looking = false,
  int followers = 0,
}) => UserProfile(
  id: 'u',
  name: 'أحمد',
  nameEn: nameEn,
  username: 'ahmed',
  city: const Bi('أجدابيا', 'Ajdabiya'),
  district: const Bi('الحي', 'District'),
  position: PlayPosition.mid,
  joined: DateTime(2026),
  bio: bio,
  teamId: teamId,
  lookingForTeam: looking,
  followers: followers,
  stats: stats,
);

void main() {
  group('Profile rules', () {
    test('WinStreak', () {
      check('streak empty', winStreak(const <String>[]) == 0);
      check('streak 2', winStreak(const <String>['L', 'W', 'W']) == 2);
      check('streak broken', winStreak(const <String>['W', 'W', 'D']) == 0);
      check('streak lower', winStreak(const <String>['d', 'w', 'w', 'W']) == 3);
    });

    test('Badges', () {
      final List<BadgeProgress> none = badgeProgress(user());
      check('8 badges', none.length == 8);
      check('none earned', none.every((BadgeProgress b) => !b.earned));
      final List<BadgeProgress> pro = badgeProgress(
        user(
          followers: 120,
          stats: const PlayerStats(
            matches: 60,
            goals: 25,
            assists: 4,
            mvp: 3,
            cleanSheets: 1,
            form: <String>['W', 'W', 'W'],
          ),
        ),
      );
      final Set<ProfileBadge> earned = <ProfileBadge>{
        for (final BadgeProgress b in pro)
          if (b.earned) b.badge,
      };
      check(
        'earned set',
        earned.containsAll(<ProfileBadge>{
              ProfileBadge.firstMatch,
              ProfileBadge.veteran,
              ProfileBadge.topScorer,
              ProfileBadge.mvp,
              ProfileBadge.hotStreak,
              ProfileBadge.popular,
            }) &&
            earned.length == 6,
      );
      check('earned first', pro.take(6).every((BadgeProgress b) => b.earned));
      check('locked after', pro.skip(6).every((BadgeProgress b) => !b.earned));
      check('closest first among locked', pro[6].fraction >= pro[7].fraction);
      final BadgeProgress half = BadgeProgress(ProfileBadge.wall, 3, 6);
      check('fraction', half.fraction == 0.5);
      check('fraction clamps', const BadgeProgress(ProfileBadge.wall, 9, 6).fraction == 1);
    });

    test('Completeness', () {
      final Completeness empty = completenessOf(user(), posts: 0, following: 0);
      check('empty missing 5', empty.missing.length == 5 && empty.done.isEmpty);
      check('empty percent', empty.percent == 29);
      check('next is bio', empty.next == ProfileTodo.bio);
      final Completeness full = completenessOf(
        user(bio: 'x', nameEn: 'Ahmed', looking: true),
        posts: 1,
        following: 3,
      );
      check('full complete', full.complete && full.percent == 100 && full.next == null);
      final Completeness some = completenessOf(
        user(bio: '  ', nameEn: 'A', teamId: 't1'),
        posts: 0,
        following: 2,
      );
      check(
        'some',
        some.done.length == 2 &&
            some.missing.contains(ProfileTodo.bio) &&
            some.missing.contains(ProfileTodo.followPlayers),
      );
      check('some percent', some.percent == 57);
    });

    test('Xp / levels', () {
      check('xpFor', xpFor(1) == 0 && xpFor(2) == 100 && xpFor(3) == 300 && xpFor(4) == 600);
      check('level 1 at 0', levelFor(0).level == 1 && levelFor(0).into == 0);
      check('level 1 at 99', levelFor(99).level == 1 && levelFor(99).toNext == 1);
      check('level 2 at 100', levelFor(100).level == 2 && levelFor(100).into == 0);
      check('level 3 at 450', levelFor(450).level == 3 && levelFor(450).into == 150);
      check('span level 3', levelFor(450).span == 300);
      check('fraction', (levelFor(450).fraction - 0.5).abs() < 1e-9);
      check('negative xp', levelFor(-5).level == 1);
      check('cap', levelFor(10000000).level == kMaxLevel);
      check(
        'xpOf',
        xpOf(const PlayerStats(matches: 2, goals: 1, assists: 1, wins: 1, cleanSheets: 1, mvp: 1)) ==
            20 + 5 + 3 + 5 + 4 + 25,
      );
    });

    test('Tiers', () {
      check('tiers', tierOf(40) == CardTier.bronze && tierOf(64) == CardTier.bronze);
      check('silver', tierOf(65) == CardTier.silver && tierOf(79) == CardTier.silver);
      check('gold', tierOf(80) == CardTier.gold && tierOf(89) == CardTier.gold);
      check('icon', tierOf(90) == CardTier.icon && tierOf(99) == CardTier.icon);
    });

    test('Stats', () {
      check('gpm zero', goalsPerMatch(const PlayerStats()) == 0);
      check('gpm', goalsPerMatch(const PlayerStats(matches: 4, goals: 6)) == 1.5);
      check('cpm', contributionsPerMatch(const PlayerStats(matches: 4, goals: 2, assists: 2)) == 1);
      check('best', bestAttribute(const PlayerStats(pace: 70, shooting: 90, passing: 90)) == 1);
      check('best default', bestAttribute(const PlayerStats()) == 0);
    });
  });
}
