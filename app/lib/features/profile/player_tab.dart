import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/time_format.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/profile/player_card.dart';
import 'package:ajdabiya_play/features/profile/profile_badges.dart';
import 'package:ajdabiya_play/features/profile/stat_widgets.dart';

/// The "Player" tab: card, level, career numbers, attributes, badges and the
/// plain facts (position, foot, number, team, area).
class PlayerTab extends StatelessWidget {
  const PlayerTab({super.key, required this.user, required this.isMe});

  final UserProfile user;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final PlayerStats s = user.stats;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (user.statsHidden && !isMe)
            UiAlert(
              icon: Icons.visibility_off_outlined,
              title: context.t('الإحصائيات مخفية', 'Stats are hidden'),
              description: context.t(
                'اختار هذا اللاعب ألا يعرض أرقامه.',
                'This player chose not to show their numbers.',
              ),
            )
          else ...<Widget>[
            Center(child: PlayerCard(user: user)),
            const SizedBox(height: 16),
            LevelCard(stats: s),
            UiSectionHeader(
              title: isMe ? context.t('مسيرتك', 'Your career') : context.t('المسيرة', 'Career'),
              padding: const EdgeInsets.fromLTRB(0, 24, 0, 10),
            ),
            if (s.matches == 0)
              _NoMatches(isMe: isMe)
            else ...<Widget>[
              CareerGrid(stats: s),
              if (s.goalsByMonth.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                MonthlyGoals(goals: s.goalsByMonth),
              ],
            ],
            UiSectionHeader(
              title: context.t('المهارات', 'Attributes'),
              padding: const EdgeInsets.fromLTRB(0, 24, 0, 10),
            ),
            AttributeBars(stats: s),
            UiSectionHeader(
              title: context.t('الشارات', 'Badges'),
              subtitle: context.t('تُكتسب باللعب والتفاعل', 'Earned by playing and taking part'),
              padding: const EdgeInsets.fromLTRB(0, 24, 0, 10),
            ),
            BadgeGrid(user: user),
          ],
          UiSectionHeader(
            title: context.t('معلومات اللاعب', 'Player info'),
            padding: const EdgeInsets.fromLTRB(0, 24, 0, 10),
          ),
          _InfoGroup(user: user),
        ],
      ),
    );
  }
}

class _NoMatches extends StatelessWidget {
  const _NoMatches({required this.isMe});

  final bool isMe;

  @override
  Widget build(BuildContext context) {
    return UiCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: <Widget>[
          UiIconBox(Icons.sports_soccer_rounded, size: 48),
          const SizedBox(height: 12),
          Text(
            isMe
                ? context.t('لم تلعب أي مباراة بعد', 'No matches played yet')
                : context.t('لم يلعب أي مباراة بعد', 'No matches played yet'),
            style: context.tTitle,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            isMe
                ? context.t(
                    'انضم إلى مباراة لتبدأ أرقامك وبطاقتك بالتطور.',
                    'Join a match and your numbers and card start to grow.',
                  )
                : context.t(
                    'ستظهر الأرقام هنا بعد أول مباراة.',
                    'The numbers show up after the first match.',
                  ),
            style: context.tMuted,
            textAlign: TextAlign.center,
          ),
          if (isMe) ...<Widget>[
            const SizedBox(height: 16),
            UiButton(
              label: context.t('ابحث عن مباراة', 'Find a match'),
              icon: Icons.search_rounded,
              onPressed: () {
                Navigator.of(context).popUntil((Route<dynamic> r) => r.isFirst);
                context.app.playSection.value = PlaySection.matches;
                context.app.tab.value = AppTab.play;
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoGroup extends StatelessWidget {
  const _InfoGroup({required this.user});

  final UserProfile user;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final Team? team = context.app.teams.byId(user.teamId);
    Widget icon(IconData data) => Icon(data, size: 20, color: p.mutedForeground);
    Widget value(String text) => ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 190),
      child: Text(
        text,
        style: context.tLabel.copyWith(color: p.mutedForeground),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.end,
      ),
    );
    final String joined = '${monthName(user.joined.month, arabic: context.isArabic)} ${user.joined.year}';
    return UiGroup(
      children: <Widget>[
        UiItem(
          leading: icon(Icons.sports_soccer_rounded),
          title: context.t('المركز', 'Position'),
          trailing: value(context.bi(user.position.label)),
        ),
        UiItem(
          leading: icon(Icons.directions_run_rounded),
          title: context.t('القدم المفضلة', 'Preferred foot'),
          trailing: value(context.bi(user.foot.label)),
        ),
        UiItem(
          leading: icon(Icons.insights_rounded),
          title: context.t('المستوى', 'Skill level'),
          trailing: value(context.bi(user.level.label)),
        ),
        UiItem(
          leading: icon(Icons.tag_rounded),
          title: context.t('رقم القميص', 'Shirt number'),
          trailing: value('#${user.number}'),
        ),
        UiItem(
          leading: icon(Icons.shield_outlined),
          title: context.t('الفريق', 'Team'),
          trailing: value(
            team != null
                ? context.bi(team.name)
                : (user.lookingForTeam
                      ? context.t('يبحث عن فريق', 'Looking for a team')
                      : context.t('بلا فريق', 'No team')),
          ),
          showChevron: team != null,
          onTap: team == null ? null : () => openTeam(context, team.id),
        ),
        UiItem(
          leading: icon(Icons.place_outlined),
          title: context.t('المنطقة', 'Area'),
          trailing: value('${context.bi(user.district)}${context.t('، ', ', ')}${context.bi(user.city)}'),
        ),
        UiItem(
          leading: icon(Icons.calendar_today_outlined),
          title: context.t('انضم في', 'Joined'),
          trailing: value(joined),
        ),
      ],
    );
  }
}
