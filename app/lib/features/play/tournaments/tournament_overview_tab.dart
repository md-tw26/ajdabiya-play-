import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/play/teams/team_widgets.dart';
import 'package:ajdabiya_play/features/play/tournaments/tournament_card.dart';

/// Who runs the tournament, when and where it is played, what it is about and
/// which teams are in.
class TournamentOverviewTab extends StatelessWidget {
  const TournamentOverviewTab({super.key, required this.tournament});

  final Tournament tournament;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final Tournament t = tournament;
    final Venue? venue = t.venueId == null ? null : app.directory.venue(t.venueId!);
    final UserProfile organizer = app.directory.user(t.organizerId);
    final String organizerName = organizer.displayName(arabic: context.isArabic);
    final int left = t.maxTeams - t.teamIds.length;
    final bool signingUp = t.status == TournamentStatus.registration;
    final List<Team> teams = <Team>[for (final String id in t.teamIds) ?app.teams.byId(id)];
    final bool hasAbout = t.about.ar.trim().isNotEmpty || t.about.en.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (signingUp)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: UiAlert(
              icon: Icons.how_to_reg_rounded,
              title: left > 0
                  ? context.t('التسجيل مفتوح', 'Sign-ups are open')
                  : context.t('اكتمل العدد', 'The field is full'),
              description: context.t(
                'تنطلق عند اكتمال ${t.maxTeams} فرق، أو في يومها الأول إن سجّلت 3 فرق على الأقل. تُسحب المباريات وقتها.',
                'It starts once ${t.maxTeams} teams have joined, or on its first day with at least 3. The fixtures are drawn then.',
              ),
            ),
          ),
        UiGroup(
          children: <Widget>[
            UiItem(
              leading: UiAvatar(name: organizerName, photo: organizer.photo, seed: organizer.id, size: 40),
              title: organizerName,
              subtitle: context.t('المنظّم', 'Organiser'),
              showChevron: true,
              onTap: () => openProfile(context, organizer.id),
            ),
            UiItem(
              leading: const UiIconBox(Icons.event_rounded),
              title: tournamentDates(context, t),
              subtitle: context.t('مدة البطولة', 'Dates'),
            ),
            if (venue != null)
              UiItem(
                leading: const UiIconBox(Icons.stadium_outlined),
                title: context.bi(venue.name),
                subtitle: '${context.bi(venue.district)} · ${venue.type.code}',
                showChevron: true,
                onTap: () => openVenue(context, venue.id),
              ),
            UiItem(
              leading: const UiIconBox(Icons.sports_soccer_rounded),
              title: context.bi(t.format),
              subtitle: context.t('النظام', 'Format'),
            ),
          ],
        ),
        if (hasAbout) ...<Widget>[
          UiSectionHeader(
            title: context.t('عن البطولة', 'About'),
            padding: const EdgeInsets.fromLTRB(0, 22, 0, 8),
          ),
          Text(context.bi(t.about), style: context.tBody.copyWith(height: 1.6)),
        ],
        UiSectionHeader(
          title: context.t(
            'الفرق (${t.teamIds.length}/${t.maxTeams})',
            'Teams (${t.teamIds.length}/${t.maxTeams})',
          ),
          padding: const EdgeInsets.fromLTRB(0, 22, 0, 10),
        ),
        if (teams.isEmpty)
          UiCard(
            padding: const EdgeInsets.all(16),
            child: Text(
              context.t('لم يسجّل أي فريق بعد. كن الأول!', 'No team has signed up yet. Be the first!'),
              style: context.tMuted,
            ),
          )
        else
          UiGroup(
            children: <Widget>[
              for (final Team team in teams)
                UiItem(
                  leading: TeamCrestOf(team, size: 40),
                  title: context.bi(team.name),
                  subtitle: teamRecordText(context, team),
                  showChevron: true,
                  onTap: () => openTeam(context, team.id),
                ),
            ],
          ),
        if (signingUp && left > 0)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              context.countOf(
                left,
                ar: ('مقعد شاغر', 'مقعدان شاغران', 'مقاعد شاغرة', 'مقعداً شاغراً'),
                en: ('open spot', 'open spots'),
              ),
              style: context.tMutedSm,
            ),
          ),
      ],
    );
  }
}
