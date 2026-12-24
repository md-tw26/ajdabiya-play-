import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/play/teams/challenges_screen.dart';
import 'package:ajdabiya_play/features/play/teams/team_form_screen.dart';
import 'package:ajdabiya_play/features/play/teams/team_widgets.dart';
import 'package:ajdabiya_play/shared/guest_gate.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';

/// Teams: yours at the top, then every team to look at, search, or ask to
/// join. Players without a team can start one here.
class TeamsTab extends StatefulWidget {
  const TeamsTab({super.key});

  @override
  State<TeamsTab> createState() => _TeamsTabState();
}

enum _TeamFilter { all, recruiting, needsMe }

class _TeamsTabState extends State<TeamsTab> {
  final TextEditingController _search = TextEditingController();
  String _query = '';
  _TeamFilter _filter = _TeamFilter.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final AppState app = context.app;
    await Future.wait(<Future<void>>[
      app.teams.loadTeams(),
      app.teams.loadRequests(),
      app.matches.loadChallenges(),
    ]);
  }

  void _create() {
    if (!requireAccount(
      context,
      reason: context.t('سجّل الدخول لتنشئ فريقاً.', 'Sign in to create a team.'),
    )) {
      return;
    }
    pushScreen<void>(context, const TeamFormScreen());
  }

  bool _matches(Team t, String q) {
    if (q.isEmpty) {
      return true;
    }
    final String needle = q.toLowerCase();
    return t.name.ar.toLowerCase().contains(needle) ||
        t.name.en.toLowerCase().contains(needle) ||
        t.shortName.toLowerCase().contains(needle) ||
        t.city.ar.contains(needle) ||
        t.city.en.toLowerCase().contains(needle);
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.teams, app.auth, app.matches],
      builder: (BuildContext context) {
        final bool guest = app.auth.isGuest;
        final Team? mine = guest ? null : app.teams.myTeam;
        final PlayPosition? myPosition = guest ? null : app.auth.me.position;
        final String q = _query.trim();
        final Iterable<Team> pool = switch (_filter) {
          _TeamFilter.all => app.teams.teams,
          _TeamFilter.recruiting => app.teams.recruiting(),
          _TeamFilter.needsMe => app.teams.recruiting(position: myPosition),
        };
        final List<Team> teams = pool.where((Team t) => t.id != mine?.id && _matches(t, q)).toList();
        final int incoming = mine == null ? 0 : app.matches.incoming.length;
        final List<JoinRequest> invitations = mine == null ? app.teams.invitations : const <JoinRequest>[];
        return LoadGate(
          load: app.teams.listLoad,
          retry: _reload,
          skeleton: const CardListSkeleton(picture: 0),
          builder: (BuildContext context) => RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: <Widget>[
                if (mine != null) ...<Widget>[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(context.t('فريقي', 'My team'), style: context.tTitle),
                  ),
                  TeamCard(team: mine),
                  const SizedBox(height: 8),
                  UiButton(
                    label: incoming > 0
                        ? context.t('التحدّيات ($incoming جديد)', 'Challenges ($incoming new)')
                        : context.t('التحدّيات', 'Challenges'),
                    icon: Icons.sports_mma_rounded,
                    variant: UiButtonVariant.outline,
                    expand: true,
                    onPressed: () => pushScreen<void>(context, const ChallengesScreen()),
                  ),
                ] else ...<Widget>[
                  for (final JoinRequest r in invitations)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: InvitationCard(request: r),
                    ),
                  _CreateTeamCard(onCreate: _create),
                ],
                const SizedBox(height: 18),
                UiSearchField(
                  controller: _search,
                  hint: context.t('ابحث عن فريق', 'Search for a team'),
                  onChanged: (String v) => setState(() => _query = v),
                  onClear: () {
                    _search.clear();
                    setState(() => _query = '');
                  },
                ),
                const SizedBox(height: 10),
                UiChipRow<_TeamFilter>(
                  values: <_TeamFilter>[
                    _TeamFilter.all,
                    _TeamFilter.recruiting,
                    if (!guest) _TeamFilter.needsMe,
                  ],
                  labelOf: (_TeamFilter f) => switch (f) {
                    _TeamFilter.all => context.t('كل الفرق', 'All teams'),
                    _TeamFilter.recruiting => context.t('يبحثون عن لاعبين', 'Recruiting'),
                    _TeamFilter.needsMe => context.t('يحتاجون مركزي', 'Need my position'),
                  },
                  iconOf: (_TeamFilter f) => f == _TeamFilter.all ? null : Icons.person_add_alt_1_rounded,
                  selected: _filter,
                  onSelected: (_TeamFilter f) => setState(() => _filter = f),
                  padding: EdgeInsets.zero,
                ),
                const SizedBox(height: 14),
                if (teams.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: UiEmpty(
                      icon: Icons.shield_outlined,
                      title: q.isNotEmpty || _filter != _TeamFilter.all
                          ? context.t('لا فرق بهذه المواصفات', 'No teams like that')
                          : context.t('لا فرق بعد', 'No teams yet'),
                      description: q.isNotEmpty || _filter != _TeamFilter.all
                          ? context.t(
                              'جرّب بحثاً آخر أو أزل التصفية.',
                              'Try another search or clear the filter.',
                            )
                          : context.t(
                              'كن أول من ينشئ فريقاً في مدينتك.',
                              'Be the first to start a team in your city.',
                            ),
                      action: q.isNotEmpty || _filter != _TeamFilter.all
                          ? UiButton(
                              label: context.t('إعادة ضبط', 'Reset'),
                              variant: UiButtonVariant.outline,
                              onPressed: () {
                                _search.clear();
                                setState(() {
                                  _query = '';
                                  _filter = _TeamFilter.all;
                                });
                              },
                            )
                          : null,
                    ),
                  )
                else ...<Widget>[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      context.countOf(
                        teams.length,
                        ar: ('فريق', 'فريقان', 'فرق', 'فريقاً'),
                        en: ('team', 'teams'),
                      ),
                      style: context.tMutedSm,
                    ),
                  ),
                  for (final Team t in teams)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: TeamCard(team: t),
                    ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CreateTeamCard extends StatelessWidget {
  const _CreateTeamCard({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return UiCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const UiIconBox(Icons.shield_outlined, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(context.t('لا فريق لك بعد', 'You have no team yet'), style: context.tTitle),
                    Text(
                      context.t(
                        'أنشئ فريقك أو اطلب الانضمام إلى فريق يبحث عن لاعبين.',
                        'Start your own or ask to join a team that is recruiting.',
                      ),
                      style: context.tMutedSm,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          UiButton(
            label: context.t('أنشئ فريقاً', 'Create a team'),
            icon: Icons.add_rounded,
            variant: UiButtonVariant.gradient,
            expand: true,
            onPressed: onCreate,
          ),
        ],
      ),
    );
  }
}
