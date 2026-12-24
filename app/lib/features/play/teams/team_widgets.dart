import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/widgets/team_crest.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// The letter on a team's crest: the first of its short name.
String crestInitial(Team t) {
  final String s = t.shortName.trim().isNotEmpty ? t.shortName.trim() : t.name.ar.trim();
  return s.isEmpty ? '?' : String.fromCharCode(s.runes.first);
}

/// A team's crest in its own color.
class TeamCrestOf extends StatelessWidget {
  const TeamCrestOf(this.team, {super.key, this.size = 44});

  final Team team;
  final double size;

  @override
  Widget build(BuildContext context) => TeamCrest(
    initial: crestInitial(team),
    color: Color(team.colorValue),
    photo: team.crest?.thumb,
    size: size,
  );
}

/// "5 فوز · 2 تعادل · 1 خسارة".
String teamRecordText(BuildContext context, Team t) => context.t(
  '${t.wins} فوز · ${t.draws} تعادل · ${t.losses} خسارة',
  '${t.wins}W · ${t.draws}D · ${t.losses}L',
);

/// A team in a list: crest, name, record and what it is looking for.
class TeamCard extends StatelessWidget {
  const TeamCard({super.key, required this.team});

  final Team team;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.teams, app.auth],
      builder: (BuildContext context) {
        final UiPalette p = context.ui;
        final bool mine = team.has(app.auth.myId);
        return UiCard(
          padding: const EdgeInsets.all(14),
          onTap: () => openTeam(context, team.id),
          semanticLabel: context.bi(team.name),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TeamCrestOf(team, size: 48),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            context.bi(team.name),
                            style: context.tTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (mine) ...<Widget>[
                          const SizedBox(width: 8),
                          UiBadge(
                            context.t('فريقي', 'My team'),
                            variant: UiBadgeVariant.primary,
                            dense: true,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${context.bi(team.city)} · ${context.countOf(team.members.length, ar: ('لاعب', 'لاعبان', 'لاعبين', 'لاعباً'), en: ('player', 'players'))}',
                      style: context.tMutedSm,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      teamRecordText(context, team),
                      style: context.tMutedSm.copyWith(color: p.foreground),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (team.recruiting) ...<Widget>[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: <Widget>[
                          UiBadge(
                            context.t('يبحث عن لاعبين', 'Recruiting'),
                            variant: UiBadgeVariant.brand,
                            icon: Icons.person_add_alt_1_rounded,
                            dense: true,
                          ),
                          for (final PlayPosition pos in team.needs)
                            UiBadge(pos.code, variant: UiBadgeVariant.outline, dense: true),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// "The Eagles want you": a team's invitation, answered in place.
class InvitationCard extends StatefulWidget {
  const InvitationCard({super.key, required this.request});

  final JoinRequest request;

  @override
  State<InvitationCard> createState() => _InvitationCardState();
}

class _InvitationCardState extends State<InvitationCard> {
  bool? _sending;

  Future<void> _answer({required bool accept}) async {
    if (_sending != null) {
      return;
    }
    setState(() => _sending = accept);
    final Outcome<void> r = await context.app.teams.respond(widget.request.id, accept: accept);
    if (!mounted) {
      return;
    }
    setState(() => _sending = null);
    if (showFailure(context, r)) {
      return;
    }
    if (accept) {
      UiToast.success(context.t('انضممت إلى الفريق', 'You joined the team'));
    } else {
      UiToast.info(context.t('اعتذرت عن الدعوة', 'Invitation declined'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final Team? team = app.teams.byId(widget.request.teamId);
    if (team == null) {
      return const SizedBox.shrink();
    }
    return UiCard(
      padding: const EdgeInsets.all(14),
      onTap: () => openTeam(context, team.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              TeamCrestOf(team, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      context.t('${team.name.ar} يدعوك', '${team.name.en} invites you'),
                      style: context.tTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(teamRecordText(context, team), style: context.tMutedSm),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: UiButton(
                  label: context.t('انضم', 'Join'),
                  size: UiButtonSize.sm,
                  expand: true,
                  loading: _sending ?? false,
                  onPressed: () => _answer(accept: true),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: UiButton(
                  label: context.t('اعتذر', 'Decline'),
                  variant: UiButtonVariant.outline,
                  size: UiButtonSize.sm,
                  expand: true,
                  loading: _sending == false,
                  onPressed: () => _answer(accept: false),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
