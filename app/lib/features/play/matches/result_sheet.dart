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
import 'package:ajdabiya_play/state/match_controller.dart' show ScoreLine;
import 'package:ajdabiya_play/state/outcome.dart';

/// Enter the score of a match. The other side confirms it before it counts.
Future<void> showMatchResultSheet(BuildContext context, MatchGame match) {
  final AppState app = context.app;
  final Team? a = app.teams.byId(match.teamAId);
  final Team? b = app.teams.byId(match.teamBId);
  final bool teams = a != null && b != null;
  return showUiSheet<void>(
    context,
    title: context.t('نتيجة المباراة', 'Match result'),
    description: context.t(
      'يؤكدها الطرف الآخر لتُحتسب. إن لم يعترض أحد خلال 24 ساعة تُعتمد وحدها.',
      'The other side confirms it. Without an objection it counts after 24 hours.',
    ),
    builder: (BuildContext ctx) => _ResultForm(
      match: match,
      nameA: teams ? ctx.bi(a.name) : ctx.t('الفريق الأول', 'Team 1'),
      nameB: teams ? ctx.bi(b.name) : ctx.t('الفريق الثاني', 'Team 2'),
    ),
  );
}

class _ResultForm extends StatefulWidget {
  const _ResultForm({required this.match, required this.nameA, required this.nameB});

  final MatchGame match;
  final String nameA;
  final String nameB;

  @override
  State<_ResultForm> createState() => _ResultFormState();
}

class _ResultFormState extends State<_ResultForm> {
  late int _a = widget.match.scoreA ?? 0;
  late int _b = widget.match.scoreB ?? 0;
  late List<ScoreLine> _lines = <ScoreLine>[
    for (final MatchPlayer p in widget.match.players)
      if (p.goals > 0 || p.assists > 0) ScoreLine(p.userId, goals: p.goals, assists: p.assists),
  ];
  late String? _mvp = widget.match.mvpId;
  bool _busy = false;

  Future<void> _save() async {
    if (!validScore(_a, _b)) {
      return;
    }
    final String done = context.t('أُرسلت النتيجة للتأكيد', 'Result sent for confirmation');
    final String note = context.t(
      'تُحتسب في السجلّ بعد أن يؤكدها الطرف الآخر.',
      'It counts once the other side confirms it.',
    );
    setState(() => _busy = true);
    final Outcome<MatchGame> r = await context.app.matches.recordResult(
      widget.match.id,
      _a,
      _b,
      lines: _lines,
      mvpId: _mvp,
    );
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (!showFailure(context, r)) {
      Navigator.of(context).pop();
      UiToast.success(done, description: note);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final List<UserProfile> players = <UserProfile>[
      for (final String id in widget.match.playerIds) app.directory.user(id),
    ];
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
        Text(context.t('الأهداف والصناعة', 'Goals and assists'), style: context.tLabel),
        const SizedBox(height: 8),
        GoalsEditor(
          players: players,
          lines: _lines,
          onChanged: (List<ScoreLine> next) => setState(() => _lines = next),
        ),
        const SizedBox(height: 14),
        UiSelect<String>(
          label: context.t('نجم المباراة (اختياري)', 'Player of the match (optional)'),
          leadingIcon: Icons.star_outline_rounded,
          sheetTitle: context.t('نجم المباراة', 'Player of the match'),
          hint: context.t('بدون', 'None'),
          value: _mvp,
          options: <UiSelectOption<String>>[
            UiSelectOption<String>(value: '', label: context.t('بدون', 'None')),
            for (final UserProfile u in players)
              UiSelectOption<String>(
                value: u.id,
                label: u.displayName(arabic: context.isArabic),
              ),
          ],
          onChanged: (String id) => setState(() => _mvp = id.isEmpty ? null : id),
        ),
        const SizedBox(height: 18),
        UiButton(
          label: context.t('إرسال النتيجة', 'Send result'),
          size: UiButtonSize.lg,
          expand: true,
          loading: _busy,
          onPressed: _save,
        ),
      ],
    );
  }
}
