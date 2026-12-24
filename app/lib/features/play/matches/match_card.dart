import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/play/matches/match_widgets.dart';
import 'package:ajdabiya_play/features/play/play_labels.dart';
import 'package:ajdabiya_play/shared/match_feedback.dart';
import 'package:ajdabiya_play/shared/widgets/status_chip.dart';

/// A match in a list: when, where, who is in, what it costs, and a way in.
class MatchCard extends StatelessWidget {
  const MatchCard({super.key, required this.match});

  final MatchGame match;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.matches, app.directory, app.teams, app.auth],
      builder: (BuildContext context) {
        final UiPalette p = context.ui;
        final MatchGame m = match;
        final Venue? venue = app.directory.venue(m.venueId);
        final bool teamMatch = app.teams.byId(m.teamAId) != null && app.teams.byId(m.teamBId) != null;
        final bool cancelled = m.status == MatchStatus.cancelled;
        final bool scored = m.scoreA != null && m.scoreB != null;
        final String place = venue == null
            ? ''
            : (teamMatch ? context.bi(venue.name) : context.bi(venue.district));
        return UiCard(
          padding: const EdgeInsets.all(14),
          onTap: () => openMatch(context, m.id),
          semanticLabel: matchHeadline(context, m),
          child: Opacity(
            opacity: cancelled ? 0.65 : 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    DateBlock(m.start),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            matchHeadline(context, m),
                            style: context.tTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${context.fmtClock(m.start)} · ${context.fmtDuration(m.minutes)}',
                            style: context.tBody,
                          ),
                          if (place.isNotEmpty)
                            Row(
                              children: <Widget>[
                                Icon(Icons.place_outlined, size: 14, color: p.mutedForeground),
                                const SizedBox(width: 3),
                                Expanded(
                                  child: Text(
                                    place,
                                    style: context.tMutedSm,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Text(
                          scored ? matchScoreText(context, m) : context.fmtMoney(m.costPerPlayer),
                          style: context.tTitle.copyWith(
                            color: scored ? p.foreground : p.primaryInk,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          scored ? context.t('النتيجة', 'Score') : context.t('للاعب', 'per player'),
                          style: context.tMutedSm,
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    UiBadge(
                      context.bi(matchKindLabel(m.kind)),
                      variant: UiBadgeVariant.secondary,
                      icon: matchKindIcon(m.kind),
                      dense: true,
                    ),
                    if (venue != null) UiBadge(venue.type.code, variant: UiBadgeVariant.outline, dense: true),
                    UiBadge(context.bi(m.level.label), variant: UiBadgeVariant.outline, dense: true),
                  ],
                ),
                const SizedBox(height: 12),
                Divider(height: 1, color: p.border),
                const SizedBox(height: 12),
                _Footer(match: m),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.match});

  final MatchGame match;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final AppColors c = context.appColors;
    final MatchGame m = match;
    final bool inside = app.matches.isIn(m);
    final bool over = app.matches.isOver(m);
    final List<String> names = <String>[
      for (final String id in m.playerIds.take(3))
        app.directory.user(id).displayName(arabic: context.isArabic),
    ];
    final Widget status;
    if (m.status == MatchStatus.cancelled) {
      status = StatusChip(
        status: c.error,
        icon: Icons.cancel_outlined,
        label: context.t('أُلغيت', 'Cancelled'),
      );
    } else if (m.scoreA != null && !m.resultConfirmed) {
      status = StatusChip(
        status: c.warning,
        icon: Icons.hourglass_top_rounded,
        label: context.t('بانتظار التأكيد', 'To confirm'),
      );
    } else if (m.scoreA != null) {
      status = StatusChip(
        status: c.success,
        icon: Icons.verified_rounded,
        label: context.t('نتيجة مؤكدة', 'Confirmed'),
      );
    } else if (over) {
      status = NeutralChip(icon: Icons.history_rounded, label: context.t('انتهى الموعد', 'Over'));
    } else if (inside) {
      status = StatusChip(
        status: c.success,
        icon: Icons.check_circle_outline_rounded,
        label: context.t('أنت مشارك', 'You are in'),
      );
    } else if (m.full) {
      status = NeutralChip(icon: Icons.group_rounded, label: context.t('مكتملة', 'Full'));
    } else if (canJoinMatch(app, m)) {
      status = UiButton(
        label: context.t('انضم', 'Join'),
        icon: Icons.add_rounded,
        size: UiButtonSize.sm,
        onPressed: () => joinMatch(context, m.id),
      );
    } else {
      status = NeutralChip(icon: Icons.sports_mma_rounded, label: context.bi(matchKindLabel(m.kind)));
    }
    return Row(
      children: <Widget>[
        UiAvatarGroup(
          names: names,
          photos: <String?>[for (final String id in m.playerIds.take(3)) app.directory.user(id).photo],
          total: m.playerIds.length,
          size: 26,
          max: 3,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            m.full
                ? context.t(
                    '${m.playerIds.length}/${m.playersNeeded} · مكتملة',
                    '${m.playerIds.length}/${m.playersNeeded} · full',
                  )
                : '${m.playerIds.length}/${m.playersNeeded} · ${context.countOf(m.spotsLeft, ar: ('مقعد شاغر', 'مقعدان شاغران', 'مقاعد شاغرة', 'مقعداً شاغراً'), en: ('spot left', 'spots left'))}',
            style: context.tMutedSm,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        status,
      ],
    );
  }
}
