import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/features/play/play_labels.dart';

/// "من 12 نوفمبر إلى 26 نوفمبر".
String tournamentDates(BuildContext context, Tournament t) =>
    '${context.fmtDayMonth(t.start)} – ${context.fmtDayMonth(t.end)}';

/// "مجاني" or the entry fee.
String tournamentFeeText(BuildContext context, Tournament t) =>
    t.fee == 0 ? context.t('مجاني', 'Free') : context.fmtMoney(t.fee);

/// A tournament in a list: name, dates, how full it is, the fee and the prize.
class TournamentCard extends StatelessWidget {
  const TournamentCard({super.key, required this.tournament});

  final Tournament tournament;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.tournaments, app.teams, app.auth],
      builder: (BuildContext context) {
        final UiPalette p = context.ui;
        final Tournament t = tournament;
        final Team? mine = app.auth.isGuest ? null : app.teams.myTeam;
        final bool joined = app.tournaments.isRegistered(t, mine?.id);
        final double fill = t.maxTeams == 0 ? 0 : t.teamIds.length / t.maxTeams;
        return UiCard(
          padding: const EdgeInsets.all(14),
          onTap: () => openTournament(context, t.id),
          semanticLabel: context.bi(t.name),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const UiIconBox(Icons.emoji_events_outlined, size: 48),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          context.bi(t.name),
                          style: context.tTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(tournamentDates(context, t), style: context.tMutedSm),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  UiBadge(
                    context.bi(tournamentStatusLabel(t.status)),
                    variant: tournamentStatusVariant(t.status),
                    dense: true,
                  ),
                  if (joined)
                    UiBadge(
                      context.t('فريقك مشارك', 'Your team is in'),
                      variant: UiBadgeVariant.success,
                      icon: Icons.check_rounded,
                      dense: true,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      context.t(
                        '${t.teamIds.length} من ${t.maxTeams} فرق',
                        '${t.teamIds.length} of ${t.maxTeams} teams',
                      ),
                      style: context.tMutedSm,
                    ),
                  ),
                  Text(
                    context.t(
                      'رسوم ${tournamentFeeText(context, t)}',
                      'Fee ${tournamentFeeText(context, t)}',
                    ),
                    style: context.tMutedSm,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              UiProgress(value: fill),
              if (t.prize > 0) ...<Widget>[
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Icon(Icons.workspace_premium_rounded, size: 16, color: p.primaryInk),
                    const SizedBox(width: 6),
                    Text(
                      context.t('الجائزة ${context.fmtMoney(t.prize)}', 'Prize ${context.fmtMoney(t.prize)}'),
                      style: context.tLabel,
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
