import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/app_gradients.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/core/util/time_format.dart';
import 'package:ajdabiya_play/data/logic/profile_rules.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/profile/player_card.dart';
import 'package:ajdabiya_play/shared/widgets/brand_bits.dart';

/// Level, title and the bar to the next level.
class LevelCard extends StatelessWidget {
  const LevelCard({super.key, required this.stats});

  final PlayerStats stats;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final XpLevel lv = levelFor(xpOf(stats));
    return UiCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppGradients.energy),
                child: Text(
                  '${lv.level}',
                  style: const TextStyle(
                    color: AppGradients.onEnergy,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(context.t('المستوى ${lv.level}', 'Level ${lv.level}'), style: context.tTitle),
                    Text(context.bi(levelTitle(lv.level)), style: context.tMuted),
                  ],
                ),
              ),
              Text('${xpOf(stats)} XP', style: context.tLabel.copyWith(color: p.mutedForeground)),
            ],
          ),
          const SizedBox(height: 14),
          UiProgress(value: lv.fraction, gradient: true, height: 8),
          const SizedBox(height: 8),
          Text(
            lv.level >= kMaxLevel
                ? context.t('بلغت أعلى مستوى!', 'You reached the top level!')
                : context.t(
                    'باقي ${lv.toNext} نقطة للمستوى ${lv.level + 1}',
                    '${lv.toNext} XP to level ${lv.level + 1}',
                  ),
            style: context.tMutedSm,
          ),
        ],
      ),
    );
  }
}

/// Career numbers: six tiles, then wins, draws and losses.
class CareerGrid extends StatelessWidget {
  const CareerGrid({super.key, required this.stats});

  final PlayerStats stats;

  @override
  Widget build(BuildContext context) {
    final List<(String, String)> tiles = <(String, String)>[
      ('${stats.matches}', context.t('مباراة', 'Matches')),
      ('${stats.goals}', context.t('هدف', 'Goals')),
      ('${stats.assists}', context.t('صناعة', 'Assists')),
      ('${stats.mvp}', context.t('أفضل لاعب', 'MVP')),
      ('${stats.cleanSheets}', context.t('شباك نظيفة', 'Clean sheets')),
      (stats.rating.toStringAsFixed(1), context.t('متوسط التقييم', 'Avg rating')),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            final double w = (box.maxWidth - 20) / 3;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                for (final (String, String) t in tiles)
                  SizedBox(
                    width: w,
                    child: _StatTile(value: t.$1, label: t.$2),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        _ResultsBar(stats: stats),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return UiCard(
      radius: UiRadius.lg + 2,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
      child: Column(
        children: <Widget>[
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: context.tH3.copyWith(fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: context.tMutedSm,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// Wins, draws and losses as one split bar with their numbers underneath.
class _ResultsBar extends StatelessWidget {
  const _ResultsBar({required this.stats});

  final PlayerStats stats;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.appColors;
    final int total = stats.wins + stats.draws + stats.losses;
    Widget seg(int n, Color color) => n <= 0
        ? const SizedBox.shrink()
        : Expanded(
            flex: n,
            child: Container(
              height: 10,
              margin: const EdgeInsets.symmetric(horizontal: 1),
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
            ),
          );
    Widget legend(Color color, String label, int n) => Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text('$label $n', style: context.tMutedSm),
      ],
    );
    return UiCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text(context.t('النتائج', 'Results'), style: context.tLabel)),
              Text(
                context.t(
                  'نسبة الفوز ${(stats.winRate * 100).round()}%',
                  '${(stats.winRate * 100).round()}% win rate',
                ),
                style: context.tMutedSm,
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (total == 0)
            Container(
              height: 10,
              decoration: BoxDecoration(color: c.surfaceHighest, borderRadius: BorderRadius.circular(4)),
            )
          else
            Row(
              children: <Widget>[
                seg(stats.wins, c.success.solid),
                seg(stats.draws, c.surfaceHighest),
                seg(stats.losses, c.error.solid),
              ],
            ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: <Widget>[
              legend(c.success.solid, context.t('فوز', 'Won'), stats.wins),
              legend(c.surfaceHighest, context.t('تعادل', 'Drawn'), stats.draws),
              legend(c.error.solid, context.t('خسارة', 'Lost'), stats.losses),
            ],
          ),
          if (stats.form.isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Text(context.t('آخر المباريات', 'Recent form'), style: context.tMutedSm),
                const Spacer(),
                FormDots(
                  results: stats.form
                      .skip(stats.form.length > 5 ? stats.form.length - 5 : 0)
                      .join()
                      .toLowerCase(),
                  size: 24,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Goals in each of the last months as bars.
class MonthlyGoals extends StatelessWidget {
  const MonthlyGoals({super.key, required this.goals});

  /// Oldest first; the last value is this month.
  final List<int> goals;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.appColors;
    final UiPalette p = context.ui;
    final DateTime now = clockNow();
    final int n = goals.length;
    final int top = goals.fold<int>(0, (int m, int g) => g > m ? g : m);
    const double plot = 84;
    return UiCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(context.t('الأهداف شهرياً', 'Goals by month'), style: context.tLabel),
          const SizedBox(height: 14),
          if (top == 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  context.t('لا أهداف في آخر $n أشهر', 'No goals in the last $n months'),
                  style: context.tMutedSm,
                ),
              ),
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                for (int i = 0; i < n; i++)
                  Expanded(
                    child: Semantics(
                      label: context.t(
                        '${monthName(DateTime(now.year, now.month - (n - 1 - i)).month, arabic: true)}: ${goals[i]} هدف',
                        '${monthName(DateTime(now.year, now.month - (n - 1 - i)).month, arabic: false)}: ${goals[i]} goals',
                      ),
                      child: ExcludeSemantics(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              '${goals[i]}',
                              style: context.tSmall.copyWith(
                                color: i == n - 1 ? p.foreground : p.mutedForeground,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              height: goals[i] == 0 ? 3 : (goals[i] / top) * plot,
                              margin: const EdgeInsets.symmetric(horizontal: 7),
                              decoration: BoxDecoration(
                                color: goals[i] == 0
                                    ? p.border
                                    : (i == n - 1 ? c.chart1 : c.chart1.withValues(alpha: 0.55)),
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              monthName(
                                DateTime(now.year, now.month - (n - 1 - i)).month,
                                arabic: context.isArabic,
                              ),
                              style: context.tMutedSm.copyWith(fontSize: 11),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// The six attributes as bars, the best one in bold.
class AttributeBars extends StatelessWidget {
  const AttributeBars({super.key, required this.stats});

  final PlayerStats stats;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.appColors;
    final List<(String, String, int)> attrs = cardAttributes(context, stats);
    final int best = bestAttribute(stats);
    return UiCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        children: <Widget>[
          for (int i = 0; i < attrs.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 104,
                    child: Text(
                      attrs[i].$2,
                      style: context.tLabel.copyWith(
                        fontWeight: i == best ? FontWeight.w800 : FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Expanded(
                    child: UiProgress(value: attrs[i].$3 / 99, color: c.chart1, height: 8),
                  ),
                  SizedBox(
                    width: 38,
                    child: Text(
                      '${attrs[i].$3}',
                      textAlign: TextAlign.end,
                      style: context.tLabel.copyWith(
                        fontWeight: i == best ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
