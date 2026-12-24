import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/logic/play_rules.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/play/goals_editor.dart';
import 'package:ajdabiya_play/features/play/score_editor.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/state/match_controller.dart' show ScoreLine;
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:ajdabiya_play/state/team_controller.dart';

/// The organiser enters (or corrects) the score of one fixture. The table and
/// the top scorers follow, and the last result closes the tournament.
Future<void> showFixtureResultSheet(BuildContext context, Tournament tournament, Fixture fixture) {
  final AppState app = context.app;
  final Team? a = app.teams.byId(fixture.teamA);
  final Team? b = app.teams.byId(fixture.teamB);
  return showUiSheet<void>(
    context,
    title: fixture.played
        ? context.t('تعديل النتيجة', 'Correct the result')
        : context.t('نتيجة المباراة', 'Match result'),
    description: context.t(
      'الجولة ${fixture.round}. يُحدَّث الترتيب والهدّافون فور الحفظ.',
      'Round ${fixture.round}. The table and top scorers update as soon as you save.',
    ),
    builder: (BuildContext ctx) => _FixtureForm(
      tournament: tournament,
      fixture: fixture,
      nameA: a == null ? ctx.t('الفريق الأول', 'Team 1') : ctx.bi(a.name),
      nameB: b == null ? ctx.t('الفريق الثاني', 'Team 2') : ctx.bi(b.name),
    ),
  );
}

class _FixtureForm extends StatefulWidget {
  const _FixtureForm({
    required this.tournament,
    required this.fixture,
    required this.nameA,
    required this.nameB,
  });

  final Tournament tournament;
  final Fixture fixture;
  final String nameA;
  final String nameB;

  @override
  State<_FixtureForm> createState() => _FixtureFormState();
}

class _FixtureFormState extends State<_FixtureForm> {
  late int _a = widget.fixture.scoreA ?? 0;
  late int _b = widget.fixture.scoreB ?? 0;
  late List<ScoreLine> _lines = <ScoreLine>[
    for (final FixtureGoal g in widget.fixture.goals) ScoreLine(g.userId, goals: g.count),
  ];
  bool _busy = false;

  /// The list of tournaments does not carry the squads.
  Future<void> _squads() async {
    final TeamController teams = context.app.teams;
    await Future.wait(<Future<void>>[
      teams.loadTeam(widget.fixture.teamA),
      teams.loadTeam(widget.fixture.teamB),
    ]);
  }

  Future<void> _save() async {
    if (!validScore(_a, _b)) {
      return;
    }
    final AppState app = context.app;
    setState(() => _busy = true);
    final Outcome<Tournament> r = await app.tournaments.recordResult(
      widget.tournament,
      widget.fixture,
      _a,
      _b,
      goals: <FixtureGoal>[for (final ScoreLine l in _lines) FixtureGoal(l.userId, l.goals)],
    );
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (showFailure(context, r)) {
      return;
    }
    final Tournament t = r.value!;
    final bool over = t.status == TournamentStatus.finished;
    final String champion = context.bi(app.teams.byId(t.championId)?.name ?? t.name);
    final String done = context.t('حُفظت النتيجة', 'Result saved');
    final String overNote = context.t(
      'انتهت البطولة وتوّج بها $champion',
      'The tournament is over: $champion are champions',
    );
    Navigator.of(context).pop();
    UiToast.success(done, description: over ? overNote : null);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ScoreEditor(
          nameA: widget.nameA,
          nameB: widget.nameB,
          scoreA: _a,
          scoreB: _b,
          onChangedA: (int v) => setState(() => _a = v),
          onChangedB: (int v) => setState(() => _b = v),
        ),
        const SizedBox(height: 18),
        Text(context.t('الهدّافون', 'Scorers'), style: context.tLabel),
        const SizedBox(height: 8),
        LoadOnce(
          load: _squads,
          child: Watch(
            on: <Listenable>[context.app.teams],
            builder: (BuildContext context) => GoalsEditor(
              players: <UserProfile>[
                for (final String id in <String>[widget.fixture.teamA, widget.fixture.teamB])
                  for (final TeamMember m in context.app.teams.byId(id)?.members ?? const <TeamMember>[])
                    context.app.directory.user(m.userId),
              ],
              lines: _lines,
              assists: false,
              onChanged: (List<ScoreLine> next) => setState(() => _lines = next),
            ),
          ),
        ),
        const SizedBox(height: 18),
        UiButton(
          label: context.t('احفظ النتيجة', 'Save result'),
          size: UiButtonSize.lg,
          expand: true,
          loading: _busy,
          onPressed: _save,
        ),
      ],
    );
  }
}
