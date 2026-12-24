import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/features/play/play_labels.dart';
import 'package:ajdabiya_play/features/play/tournaments/create_tournament_screen.dart';
import 'package:ajdabiya_play/features/play/tournaments/tournament_card.dart';
import 'package:ajdabiya_play/shared/guest_gate.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';

/// Tournaments: the ones taking sign-ups, running or finished, yours first,
/// and a way to organise your own.
class TournamentsTab extends StatefulWidget {
  const TournamentsTab({super.key});

  @override
  State<TournamentsTab> createState() => _TournamentsTabState();
}

class _TournamentsTabState extends State<TournamentsTab> {
  TournamentStatus? _status;

  void _create() {
    if (!requireAccount(
      context,
      reason: context.t('سجّل الدخول لتنظّم بطولة.', 'Sign in to organise a tournament.'),
    )) {
      return;
    }
    pushScreen<void>(context, const CreateTournamentScreen());
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.tournaments, app.teams, app.auth],
      builder: (BuildContext context) {
        final bool guest = app.auth.isGuest;
        final Team? mine = guest ? null : app.teams.myTeam;
        final List<Tournament> mineList = guest
            ? const <Tournament>[]
            : <Tournament>[
                ...app.tournaments.organizedByMe,
                if (mine != null)
                  for (final Tournament t in app.tournaments.forTeam(mine.id))
                    if (t.organizerId != app.auth.myId) t,
              ];
        final List<Tournament> all = app.tournaments.all
            .where((Tournament t) => _status == null || t.status == _status)
            .toList();
        return LoadGate(
          load: app.tournaments.listLoad,
          retry: app.tournaments.loadAll,
          skeleton: const CardListSkeleton(picture: 0),
          builder: (BuildContext context) => RefreshIndicator(
            onRefresh: app.tournaments.loadAll,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: <Widget>[
                UiButton(
                  label: context.t('نظّم بطولة', 'Organise a tournament'),
                  icon: Icons.add_rounded,
                  variant: UiButtonVariant.gradient,
                  size: UiButtonSize.lg,
                  expand: true,
                  onPressed: _create,
                ),
                if (mineList.isNotEmpty && _status == null) ...<Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: 18, bottom: 10),
                    child: Text(context.t('بطولاتي', 'My tournaments'), style: context.tTitle),
                  ),
                  for (final Tournament t in mineList)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: TournamentCard(tournament: t),
                    ),
                ],
                const SizedBox(height: 14),
                UiChipRow<TournamentStatus?>(
                  values: const <TournamentStatus?>[
                    null,
                    TournamentStatus.registration,
                    TournamentStatus.ongoing,
                    TournamentStatus.finished,
                  ],
                  labelOf: (TournamentStatus? s) =>
                      s == null ? context.t('الكل', 'All') : context.bi(tournamentStatusLabel(s)),
                  selected: _status,
                  onSelected: (TournamentStatus? s) => setState(() => _status = s),
                  padding: EdgeInsets.zero,
                ),
                const SizedBox(height: 14),
                if (all.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: UiEmpty(
                      icon: Icons.emoji_events_outlined,
                      title: context.t('لا بطولات هنا', 'No tournaments here'),
                      description: context.t(
                        'جرّب حالة أخرى أو نظّم بطولتك الأولى.',
                        'Try another status or organise your first one.',
                      ),
                      action: UiButton(
                        label: context.t('نظّم بطولة', 'Organise a tournament'),
                        icon: Icons.add_rounded,
                        onPressed: _create,
                      ),
                    ),
                  )
                else
                  for (final Tournament t in all)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: TournamentCard(tournament: t),
                    ),
              ],
            ),
          ),
        );
      },
    );
  }
}
