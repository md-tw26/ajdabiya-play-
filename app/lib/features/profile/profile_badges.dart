import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/app_gradients.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/bi.dart';
import 'package:ajdabiya_play/data/logic/profile_rules.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';

/// How a badge looks and how it is earned.
class BadgeInfo {
  const BadgeInfo(this.icon, this.title, this.how);

  final IconData icon;
  final Bi title;
  final Bi how;
}

BadgeInfo badgeInfo(ProfileBadge badge) => switch (badge) {
  ProfileBadge.firstMatch => const BadgeInfo(
    Icons.sports_soccer_rounded,
    Bi('أول مباراة', 'First match'),
    Bi('العب مباراتك الأولى', 'Play your first match'),
  ),
  ProfileBadge.veteran => const BadgeInfo(
    Icons.military_tech_rounded,
    Bi('المحارب', 'Veteran'),
    Bi('العب 50 مباراة', 'Play 50 matches'),
  ),
  ProfileBadge.topScorer => const BadgeInfo(
    Icons.local_fire_department_rounded,
    Bi('هدّاف', 'Top scorer'),
    Bi('سجّل 20 هدفاً', 'Score 20 goals'),
  ),
  ProfileBadge.playmaker => const BadgeInfo(
    Icons.swap_horiz_rounded,
    Bi('صانع ألعاب', 'Playmaker'),
    Bi('اصنع 10 أهداف', 'Make 10 assists'),
  ),
  ProfileBadge.mvp => const BadgeInfo(
    Icons.emoji_events_rounded,
    Bi('نجم المباراة', 'Match star'),
    Bi('احصل على أفضل لاعب 3 مرات', 'Be MVP 3 times'),
  ),
  ProfileBadge.wall => const BadgeInfo(
    Icons.shield_rounded,
    Bi('الجدار', 'The wall'),
    Bi('حافظ على نظافة شباكك 5 مرات', 'Keep 5 clean sheets'),
  ),
  ProfileBadge.hotStreak => const BadgeInfo(
    Icons.bolt_rounded,
    Bi('سلسلة انتصارات', 'On a roll'),
    Bi('افز بـ 3 مباريات متتالية', 'Win 3 matches in a row'),
  ),
  ProfileBadge.popular => const BadgeInfo(
    Icons.stars_rounded,
    Bi('نجم المجتمع', 'Community star'),
    Bi('اجمع 100 متابع', 'Reach 100 followers'),
  ),
};

/// Every badge: the earned ones lit with the energy gradient, the others
/// grey with a bar showing how close they are.
class BadgeGrid extends StatelessWidget {
  const BadgeGrid({super.key, required this.user});

  final UserProfile user;

  @override
  Widget build(BuildContext context) {
    final List<BadgeProgress> list = badgeProgress(user);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final bool two = box.maxWidth >= 340;
        final double w = two ? (box.maxWidth - 10) / 2 : box.maxWidth;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: <Widget>[
            for (final BadgeProgress b in list)
              SizedBox(
                width: w,
                child: _BadgeTile(progress: b),
              ),
          ],
        );
      },
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.progress});

  final BadgeProgress progress;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final BadgeInfo info = badgeInfo(progress.badge);
    final bool earned = progress.earned;
    final String title = context.bi(info.title);
    final String how = context.bi(info.how);
    return Semantics(
      container: true,
      label: earned
          ? context.t('$title: حصلت عليها', '$title: earned')
          : context.t(
              '$title: ${progress.have} من ${progress.need}',
              '$title: ${progress.have} of ${progress.need}',
            ),
      child: ExcludeSemantics(
        child: UiCard(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: earned ? AppGradients.energy : null,
                  color: earned ? null : p.muted,
                ),
                child: Icon(info.icon, size: 22, color: earned ? AppGradients.onEnergy : p.mutedForeground),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: context.tLabel.copyWith(
                        color: earned ? p.foreground : p.mutedForeground,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    if (earned)
                      Text(
                        context.t('تم الحصول عليها', 'Earned'),
                        style: context.tMutedSm.copyWith(color: p.primaryInk),
                      )
                    else ...<Widget>[
                      Text(
                        '$how · ${progress.have}/${progress.need}',
                        style: context.tMutedSm,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      UiProgress(value: progress.fraction, height: 4),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
