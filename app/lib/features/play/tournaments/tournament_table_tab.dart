import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/play/teams/team_widgets.dart';

const double _kRankWidth = 24;
const double _kNumberWidth = 24;
const double _kDiffWidth = 34;
const double _kPointsWidth = 36;

/// The league table, built from the fixtures that have been played.
class TournamentTableTab extends StatelessWidget {
  const TournamentTableTab({super.key, required this.tournament});

  final Tournament tournament;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final Tournament t = tournament;
    final List<StandingRow> rows = t.standings();
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 24),
        child: UiEmpty(
          icon: Icons.leaderboard_rounded,
          title: context.t('لا ترتيب بعد', 'No table yet'),
          description: context.t(
            'يظهر الجدول عندما تسجّل الفرق.',
            'The table shows up once teams have signed up.',
          ),
        ),
      );
    }
    final String? myTeamId = app.auth.isGuest ? null : app.teams.myTeam?.id;
    final bool started = t.fixtures.any((Fixture f) => f.played);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        UiCard(
          padding: const EdgeInsets.fromLTRB(10, 12, 10, 8),
          child: Column(
            children: <Widget>[
              const _TableHeader(),
              const SizedBox(height: 6),
              Divider(height: 1, color: p.border),
              for (int i = 0; i < rows.length; i++)
                _TableRow(
                  rank: i + 1,
                  row: rows[i],
                  team: app.teams.byId(rows[i].teamId),
                  mine: rows[i].teamId == myTeamId,
                  leader: started && i == 0,
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          context.t(
            'ل لعب · ف فوز · ت تعادل · خ خسارة · فرق: فارق الأهداف',
            'P played · W won · D drawn · L lost · GD goal difference',
          ),
          style: context.tMutedSm,
        ),
        if (!started) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            context.t('يبدأ الترتيب بعد أول مباراة.', 'The order starts after the first match.'),
            style: context.tMutedSm,
          ),
        ],
      ],
    );
  }
}

class _TableHeader extends StatelessWidget {
  const _TableHeader();

  @override
  Widget build(BuildContext context) {
    final TextStyle style = context.tMutedSm.copyWith(fontWeight: FontWeight.w700);
    Widget cell(String text, double width) => SizedBox(
      width: width,
      child: Text(text, style: style, textAlign: TextAlign.center, maxLines: 1),
    );
    return Row(
      children: <Widget>[
        const SizedBox(width: _kRankWidth),
        Expanded(child: Text(context.t('الفريق', 'Team'), style: style)),
        cell(context.t('ل', 'P'), _kNumberWidth),
        cell(context.t('ف', 'W'), _kNumberWidth),
        cell(context.t('ت', 'D'), _kNumberWidth),
        cell(context.t('خ', 'L'), _kNumberWidth),
        cell(context.t('فرق', 'GD'), _kDiffWidth),
        cell(context.t('نقاط', 'Pts'), _kPointsWidth),
      ],
    );
  }
}

class _TableRow extends StatelessWidget {
  const _TableRow({
    required this.rank,
    required this.row,
    required this.team,
    required this.mine,
    required this.leader,
  });

  final int rank;
  final StandingRow row;
  final Team? team;
  final bool mine;
  final bool leader;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final Team? t = team;
    final String name = t == null ? '—' : context.bi(t.name);
    final TextStyle number = context.tBody;
    Widget cell(String text, double width, {TextStyle? style}) => SizedBox(
      width: width,
      child: Text(text, style: style ?? number, textAlign: TextAlign.center, maxLines: 1),
    );
    final int diff = row.goalDiff;
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(color: mine ? p.muted : null, borderRadius: UiRadius.rMd),
      child: Row(
        children: <Widget>[
          cell(
            '$rank',
            _kRankWidth,
            style: context.tLabel.copyWith(color: leader ? p.primaryInk : p.foreground),
          ),
          Expanded(
            child: UiPressable(
              onTap: t == null ? null : () => openTeam(context, t.id),
              semanticLabel: name,
              builder: (BuildContext context, Set<WidgetState> states) => Row(
                children: <Widget>[
                  if (t != null) TeamCrestOf(t, size: 26) else const SizedBox(width: 26),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      name,
                      style: context.tLabel.copyWith(fontWeight: mine ? FontWeight.w800 : FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
          cell('${row.played}', _kNumberWidth),
          cell('${row.won}', _kNumberWidth),
          cell('${row.drawn}', _kNumberWidth),
          cell('${row.lost}', _kNumberWidth),
          cell(ltr(diff > 0 ? '+$diff' : '$diff'), _kDiffWidth),
          cell('${row.points}', _kPointsWidth, style: context.tLabel.copyWith(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

/// The ten players who scored most, with their team and goals.
class TournamentScorersTab extends StatelessWidget {
  const TournamentScorersTab({super.key, required this.tournament});

  final Tournament tournament;

  @override
  Widget build(BuildContext context) {
    final List<Scorer> scorers = tournament.scorers.take(10).toList();
    if (scorers.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 24),
        child: UiEmpty(
          icon: Icons.sports_soccer_rounded,
          title: context.t('لا أهداف بعد', 'No goals yet'),
          description: context.t(
            'يظهر الهدّافون بعد أول مباراة.',
            'The top scorers show up after the first match.',
          ),
        ),
      );
    }
    return UiGroup(
      children: <Widget>[
        for (int i = 0; i < scorers.length; i++) _ScorerTile(rank: i + 1, scorer: scorers[i]),
      ],
    );
  }
}

class _ScorerTile extends StatelessWidget {
  const _ScorerTile({required this.rank, required this.scorer});

  final int rank;
  final Scorer scorer;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final UserProfile u = app.directory.user(scorer.userId);
    final Team? team = app.teams.byId(scorer.teamId);
    final String name = u.displayName(arabic: context.isArabic);
    return UiItem(
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            width: 22,
            child: Text(
              '$rank',
              textAlign: TextAlign.center,
              style: context.tLabel.copyWith(color: rank == 1 ? p.primaryInk : p.mutedForeground),
            ),
          ),
          const SizedBox(width: 8),
          UiAvatar(name: name, photo: u.photo, seed: u.id, size: 40),
        ],
      ),
      title: name,
      subtitle: team == null ? null : context.bi(team.name),
      trailing: UiBadge(
        context.countOf(scorer.goals, ar: ('هدف', 'هدفان', 'أهداف', 'هدفاً'), en: ('goal', 'goals')),
        variant: UiBadgeVariant.brand,
        icon: Icons.sports_soccer_rounded,
      ),
      onTap: () => openProfile(context, u.id),
    );
  }
}
