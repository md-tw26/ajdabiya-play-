import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/state/match_controller.dart' show ScoreLine;

/// Who scored and who set the goals up. Players are added one by one, so a
/// match with twenty of them stays short to fill in.
class GoalsEditor extends StatelessWidget {
  const GoalsEditor({
    super.key,
    required this.players,
    required this.lines,
    required this.onChanged,
    this.assists = true,
  });

  final List<UserProfile> players;
  final List<ScoreLine> lines;
  final ValueChanged<List<ScoreLine>> onChanged;

  /// Tournaments count goals only.
  final bool assists;

  void _set(ScoreLine line) =>
      onChanged(<ScoreLine>[for (final ScoreLine l in lines) l.userId == line.userId ? line : l]);

  Widget _count(BuildContext context, String label, int value, ValueChanged<int> set) => Expanded(
    child: Row(
      children: <Widget>[
        Expanded(
          child: Text(label, style: context.tMutedSm, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        UiStepper(
          value: value,
          max: 30,
          onChanged: set,
          decrementLabel: context.t('أنقص', 'Less'),
          incrementLabel: context.t('أزد', 'More'),
        ),
      ],
    ),
  );

  Widget _line(BuildContext context, ScoreLine l, UserProfile u) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: UiCard(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 10),
        child: Column(
          children: <Widget>[
            Row(
              children: <Widget>[
                UiAvatar(
                  name: u.displayName(arabic: context.isArabic),
                  photo: u.photo,
                  seed: u.id,
                  size: 30,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    u.displayName(arabic: context.isArabic),
                    style: context.tLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                UiIconButton(
                  icon: Icons.close_rounded,
                  tooltip: context.t('إزالة', 'Remove'),
                  size: UiButtonSize.sm,
                  onPressed: () => onChanged(<ScoreLine>[
                    for (final ScoreLine x in lines)
                      if (x.userId != l.userId) x,
                  ]),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                _count(
                  context,
                  context.t('أهداف', 'Goals'),
                  l.goals,
                  (int v) => _set(ScoreLine(l.userId, goals: v, assists: l.assists)),
                ),
                if (assists) ...<Widget>[
                  const SizedBox(width: 12),
                  _count(
                    context,
                    context.t('صناعة', 'Assists'),
                    l.assists,
                    (int v) => _set(ScoreLine(l.userId, goals: l.goals, assists: v)),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Set<String> used = <String>{for (final ScoreLine l in lines) l.userId};
    final List<UserProfile> left = players.where((UserProfile u) => !used.contains(u.id)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final ScoreLine l in lines)
          if (players.where((UserProfile u) => u.id == l.userId).firstOrNull case final UserProfile u)
            _line(context, l, u),
        if (left.isNotEmpty)
          UiSelect<String>(
            value: null,
            leadingIcon: Icons.person_add_alt_1_outlined,
            hint: lines.isEmpty
                ? context.t('أضف من سجّل (اختياري)', 'Add who scored (optional)')
                : context.t('أضف لاعباً آخر', 'Add another player'),
            sheetTitle: context.t('من سجّل؟', 'Who scored?'),
            searchHint: left.length > 8 ? context.t('ابحث عن لاعب', 'Search players') : null,
            options: <UiSelectOption<String>>[
              for (final UserProfile u in left)
                UiSelectOption<String>(
                  value: u.id,
                  label: u.displayName(arabic: context.isArabic),
                  subtitle: '#${u.number} · ${context.bi(u.position.label)}',
                ),
            ],
            onChanged: (String id) => onChanged(<ScoreLine>[...lines, ScoreLine(id, goals: 1)]),
          ),
      ],
    );
  }
}
