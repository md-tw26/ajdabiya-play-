import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/logic/play_rules.dart';

/// Two scores side by side, each with its team name and a stepper. Used by
/// every sheet that records a result (a match, a tournament fixture).
class ScoreEditor extends StatelessWidget {
  const ScoreEditor({
    super.key,
    required this.nameA,
    required this.nameB,
    required this.scoreA,
    required this.scoreB,
    required this.onChangedA,
    required this.onChangedB,
  });

  final String nameA;
  final String nameB;
  final int scoreA;
  final int scoreB;
  final ValueChanged<int> onChangedA;
  final ValueChanged<int> onChangedB;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _ScoreSide(name: nameA, value: scoreA, onChanged: onChangedA),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 56, 10, 0),
          child: Text('–', style: context.tH3),
        ),
        _ScoreSide(name: nameB, value: scoreB, onChanged: onChangedB),
      ],
    );
  }
}

class _ScoreSide extends StatelessWidget {
  const _ScoreSide({required this.name, required this.value, required this.onChanged});

  final String name;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: UiCard(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
        child: Column(
          children: <Widget>[
            Text(
              name,
              style: context.tLabel,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),
            Text(
              '$value',
              style: context.tH3.copyWith(fontSize: 40, height: 1.1, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: UiStepper(
                value: value,
                min: 0,
                max: kMaxScore,
                decrementLabel: context.t('أنقص', 'Less'),
                incrementLabel: context.t('أزد', 'More'),
                format: (int v) => '',
                onChanged: onChanged,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
