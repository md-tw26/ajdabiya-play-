import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/logic/play_rules.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/features/play/teams/team_widgets.dart';
import 'package:ajdabiya_play/features/play/tournaments/fixture_result_sheet.dart';

/// The fixtures round by round. The organiser enters the scores here while the
/// tournament is running.
class TournamentFixturesTab extends StatefulWidget {
  const TournamentFixturesTab({super.key, required this.tournament});

  final Tournament tournament;

  @override
  State<TournamentFixturesTab> createState() => _TournamentFixturesTabState();
}

class _TournamentFixturesTabState extends State<TournamentFixturesTab> {
  int? _round;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final Tournament t = widget.tournament;
    if (t.fixtures.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 24),
        child: UiEmpty(
          icon: Icons.event_busy_outlined,
          title: t.status == TournamentStatus.registration
              ? context.t('لم تُسحب المباريات بعد', 'The fixtures are not drawn yet')
              : context.t('لا مباريات', 'No fixtures'),
          description: t.status == TournamentStatus.registration
              ? context.t(
                  'تُسحب المباريات تلقائياً عندما يكتمل عدد الفرق.',
                  'They are drawn automatically once all the teams have signed up.',
                )
              : null,
        ),
      );
    }
    final Map<int, List<Fixture>> rounds = fixturesByRound(t.fixtures);
    final List<int> order = rounds.keys.toList();
    final int round = _round != null && rounds.containsKey(_round) ? _round! : currentRound(rounds);
    final bool guest = app.auth.isGuest;
    final String? myTeamId = guest ? null : app.teams.myTeam?.id;
    final bool canEnter = !guest && app.tournaments.canManage(t) && t.status == TournamentStatus.ongoing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _RoundPager(round: round, rounds: order, onChanged: (int r) => setState(() => _round = r)),
        const SizedBox(height: 12),
        for (final Fixture f in rounds[round] ?? const <Fixture>[])
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _FixtureCard(
              tournament: t,
              fixture: f,
              canEnter: canEnter,
              mine: myTeamId != null && (f.teamA == myTeamId || f.teamB == myTeamId),
            ),
          ),
      ],
    );
  }
}

class _RoundPager extends StatelessWidget {
  const _RoundPager({required this.round, required this.rounds, required this.onChanged});

  final int round;
  final List<int> rounds;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final int i = rounds.indexOf(round);
    final bool hasPrevious = i > 0;
    final bool hasNext = i >= 0 && i < rounds.length - 1;
    return UiCard(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Row(
        children: <Widget>[
          UiIconButton(
            icon: Icons.chevron_left_rounded,
            tooltip: context.t('الجولة السابقة', 'Previous round'),
            onPressed: hasPrevious ? () => onChanged(rounds[i - 1]) : null,
          ),
          Expanded(
            child: Text(
              context.t('الجولة $round من ${rounds.length}', 'Round $round of ${rounds.length}'),
              textAlign: TextAlign.center,
              style: context.tLabel,
            ),
          ),
          UiIconButton(
            icon: Icons.chevron_right_rounded,
            tooltip: context.t('الجولة التالية', 'Next round'),
            onPressed: hasNext ? () => onChanged(rounds[i + 1]) : null,
          ),
        ],
      ),
    );
  }
}

class _FixtureCard extends StatelessWidget {
  const _FixtureCard({
    required this.tournament,
    required this.fixture,
    required this.canEnter,
    required this.mine,
  });

  final Tournament tournament;
  final Fixture fixture;
  final bool canEnter;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final Fixture f = fixture;
    final Venue? venue = f.venueId == null ? null : app.directory.venue(f.venueId!);
    final String when = '${context.fmtDay(f.at)} · ${context.fmtClock(f.at)}';
    return UiCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.event_rounded, size: 16, color: p.mutedForeground),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  venue == null ? when : '$when · ${context.bi(venue.name)}',
                  style: context.tMutedSm,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (mine) ...<Widget>[
                const SizedBox(width: 8),
                UiBadge(context.t('فريقك', 'Your team'), variant: UiBadgeVariant.brand, dense: true),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: _TeamCell(team: app.teams.byId(f.teamA))),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: _ScoreBox(fixture: f),
              ),
              Expanded(child: _TeamCell(team: app.teams.byId(f.teamB))),
            ],
          ),
          if (f.goals.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              <String>[
                for (final FixtureGoal g in f.goals)
                  '${app.directory.user(g.userId).displayName(arabic: context.isArabic)}${g.count > 1 ? ' (${g.count})' : ''}',
              ].join(context.t('، ', ', ')),
              style: context.tMutedSm,
              textAlign: TextAlign.center,
            ),
          ],
          if (canEnter) ...<Widget>[
            const SizedBox(height: 12),
            UiButton(
              label: f.played
                  ? context.t('عدّل النتيجة', 'Correct the result')
                  : context.t('أدخل النتيجة', 'Enter the result'),
              icon: f.played ? Icons.edit_outlined : Icons.sports_score_rounded,
              variant: f.played ? UiButtonVariant.ghost : UiButtonVariant.outline,
              size: UiButtonSize.sm,
              expand: true,
              onPressed: () => showFixtureResultSheet(context, tournament, f),
            ),
          ],
        ],
      ),
    );
  }
}

class _TeamCell extends StatelessWidget {
  const _TeamCell({required this.team});

  final Team? team;

  @override
  Widget build(BuildContext context) {
    final Team? t = team;
    final String name = t == null ? '—' : context.bi(t.name);
    return UiPressable(
      onTap: t == null ? null : () => openTeam(context, t.id),
      semanticLabel: name,
      builder: (BuildContext context, Set<WidgetState> states) => Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (t != null) TeamCrestOf(t, size: 44) else const SizedBox(width: 44, height: 44),
          const SizedBox(height: 6),
          Text(
            name,
            style: context.tLabel,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// "2 – 1" once played, "ضد / vs" before. The score is built from separate
/// pieces so the first team's goals sit on the first team's side in both
/// directions.
class _ScoreBox extends StatelessWidget {
  const _ScoreBox({required this.fixture});

  final Fixture fixture;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final TextStyle big = context.tH3.copyWith(fontWeight: FontWeight.w800, height: 1.1);
    return Container(
      constraints: const BoxConstraints(minWidth: 76, minHeight: 44),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: p.muted, borderRadius: UiRadius.rLg),
      child: fixture.played
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text('${fixture.scoreA}', style: big),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text('–', style: big),
                ),
                Text('${fixture.scoreB}', style: big),
              ],
            )
          : Text(context.t('ضد', 'vs'), style: context.tMuted),
    );
  }
}
