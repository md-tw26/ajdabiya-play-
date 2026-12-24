import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/app_gradients.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/logic/profile_rules.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/shared/widgets/team_crest.dart';

/// The six numbers on a card, in the order they are shown.
List<(String, String, int)> cardAttributes(BuildContext context, PlayerStats s) => <(String, String, int)>[
  (context.t('سرعة', 'PAC'), context.t('السرعة', 'Pace'), s.pace),
  (context.t('تسديد', 'SHO'), context.t('التسديد', 'Shooting'), s.shooting),
  (context.t('تمرير', 'PAS'), context.t('التمرير', 'Passing'), s.passing),
  (context.t('مراوغة', 'DRI'), context.t('المراوغة', 'Dribbling'), s.dribbling),
  (context.t('دفاع', 'DEF'), context.t('الدفاع', 'Defending'), s.defending),
  (context.t('بدنية', 'PHY'), context.t('القوة البدنية', 'Physical'), s.physical),
];

/// The finish of a card: the dark ground, the ink and the glow.
class _Finish {
  const _Finish(this.top, this.bottom, this.ink);

  final Color top;
  final Color bottom;
  final Color ink;
}

_Finish _finishOf(CardTier tier) => switch (tier) {
  CardTier.bronze => const _Finish(Color(0xFF2B1B10), Color(0xFF442A16), Color(0xFFE9A464)),
  CardTier.silver => const _Finish(Color(0xFF1B2028), Color(0xFF2E3541), Color(0xFFDCE2EC)),
  CardTier.gold => const _Finish(Color(0xFF2A210D), Color(0xFF45330F), Color(0xFFF6CF55)),
  CardTier.icon => const _Finish(Color(0xFF16081F), Color(0xFF2C0F40), Color(0xFFFFFFFF)),
};

/// A collectible player card, like the ones in football games: overall
/// rating, position, picture, name and six attributes. Its finish (bronze,
/// silver, gold, icon) follows the overall rating. The card is dark in both
/// themes, like a real card.
class PlayerCard extends StatelessWidget {
  const PlayerCard({super.key, required this.user});

  final UserProfile user;

  @override
  Widget build(BuildContext context) {
    final PlayerStats s = user.stats;
    final int overall = s.overall;
    final CardTier tier = tierOf(overall);
    final _Finish f = _finishOf(tier);
    final Team? team = context.app.teams.byId(user.teamId);
    final String name = user.displayName(arabic: context.isArabic);
    final List<(String, String, int)> attrs = cardAttributes(context, s);

    final Widget card = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[f.top, f.bottom],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0.55, -0.85),
            radius: 1.0,
            colors: <Color>[f.ink.withValues(alpha: 0.20), f.ink.withValues(alpha: 0)],
          ),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(
                    width: 66,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '$overall',
                          style: TextStyle(
                            color: f.ink,
                            fontSize: 40,
                            height: 1.05,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          user.position.code,
                          style: TextStyle(
                            color: f.ink,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(width: 30, height: 2, color: f.ink.withValues(alpha: 0.5)),
                        const SizedBox(height: 8),
                        if (team != null)
                          TeamCrest(
                            initial: team.shortName.isEmpty
                                ? '?'
                                : String.fromCharCode(team.shortName.runes.first),
                            color: Color(team.colorValue),
                            photo: team.crest?.thumb,
                            size: 30,
                          )
                        else
                          Icon(Icons.sports_soccer_rounded, size: 26, color: f.ink),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: UiAvatar(
                        name: user.displayName(arabic: context.isArabic),
                        photo: user.photo,
                        seed: user.id,
                        size: 104,
                        ringColor: f.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 18),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                name,
                style: TextStyle(color: f.ink, fontSize: 21, height: 1.2, fontWeight: FontWeight.w800),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 2),
              Text(
                '#${user.number} · ${context.bi(user.level.label)}',
                style: TextStyle(color: f.ink.withValues(alpha: 0.8), fontSize: 13),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 10),
              Container(height: 1, color: f.ink.withValues(alpha: 0.3)),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      children: <Widget>[
                        for (final (String, String, int) a in attrs.take(3))
                          _AttrLine(label: a.$1, value: a.$3, ink: f.ink),
                      ],
                    ),
                  ),
                  Container(width: 1, height: 78, color: f.ink.withValues(alpha: 0.3)),
                  Expanded(
                    child: Column(
                      children: <Widget>[
                        for (final (String, String, int) a in attrs.skip(3))
                          _AttrLine(label: a.$1, value: a.$3, ink: f.ink),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    return Semantics(
      container: true,
      label: context.t('بطاقة $name: تقييم عام $overall', '$name player card: overall $overall'),
      child: ExcludeSemantics(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 330),
          child: tier == CardTier.icon
              ? Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    gradient: AppGradients.brand,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: card,
                )
              : Container(
                  padding: const EdgeInsets.all(1.5),
                  decoration: BoxDecoration(
                    color: f.ink.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(23.5),
                  ),
                  child: card,
                ),
        ),
      ),
    );
  }
}

class _AttrLine extends StatelessWidget {
  const _AttrLine({required this.label, required this.value, required this.ink});

  final String label;
  final int value;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 26,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          SizedBox(
            width: 34,
            child: Text(
              '$value',
              textAlign: TextAlign.end,
              style: TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              style: TextStyle(color: ink.withValues(alpha: 0.85), fontSize: 13, fontWeight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
