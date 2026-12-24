import 'dart:async';

import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/messages/person_picker_sheet.dart';
import 'package:ajdabiya_play/features/play/matches/match_card.dart';
import 'package:ajdabiya_play/features/play/play_labels.dart';
import 'package:ajdabiya_play/features/play/teams/challenge_sheet.dart';
import 'package:ajdabiya_play/features/play/teams/challenges_screen.dart';
import 'package:ajdabiya_play/features/play/teams/join_team_sheet.dart';
import 'package:ajdabiya_play/features/play/teams/member_sheet.dart';
import 'package:ajdabiya_play/features/play/teams/team_form_screen.dart';
import 'package:ajdabiya_play/features/play/teams/team_widgets.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// One team: its record, its players, the requests to join it and what the
/// person can do about it: ask to join, challenge it, chat, manage it.
class TeamScreen extends StatelessWidget {
  const TeamScreen({super.key, required this.teamId});

  final String teamId;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    Widget page(Widget body) => Scaffold(
      appBar: UiAppBar(title: context.t('الفريق', 'Team')),
      body: body,
    );
    Widget nobody() => page(
      UiEmpty(
        icon: Icons.shield_outlined,
        title: context.t('لم نجد هذا الفريق', 'We could not find this team'),
        description: context.t('ربما حُلّ الفريق.', 'The team may have been disbanded.'),
      ),
    );
    return RemoteItem<Team>(
      on: <Listenable>[app.teams, app.directory, app.matches, app.tournaments, app.auth],
      find: () => app.teams.byId(teamId),
      load: () async {
        unawaited(app.matches.loadOfTeam(teamId));
        return app.teams.refresh(teamId);
      },
      skeleton: page(const ListSkeleton(square: true)),
      gone: (BuildContext context) => nobody(),
      builder: (BuildContext context, Team team) => team.closed ? nobody() : _TeamView(team: team),
    );
  }
}

class _TeamView extends StatelessWidget {
  const _TeamView({required this.team});

  final Team team;

  Future<void> _invite(BuildContext context) async {
    final String? id = await showPersonPicker(
      context,
      title: context.t('ادعُ لاعباً إلى الفريق', 'Invite a player to the team'),
      description: context.t('نرسل له دعوة للانضمام.', 'We send them an invitation.'),
    );
    if (id == null || !context.mounted) {
      return;
    }
    final AppState app = context.app;
    final String name = app.directory.user(id).displayName(arabic: context.isArabic);
    final String done = context.t('دُعي $name', '$name was invited');
    final Outcome<void> r = await app.teams.invite(team.id, id);
    if (context.mounted && !showFailure(context, r)) {
      UiToast.success(done);
    }
  }

  Future<void> _leave(BuildContext context) async {
    final AppState app = context.app;
    final bool sole = team.members.length == 1;
    final bool captain = app.teams.isCaptain(team);
    final bool yes = await showUiConfirm(
      context,
      title: context.t('مغادرة الفريق؟', 'Leave the team?'),
      description: sole
          ? context.t('أنت آخر عضو، فسيُحذف الفريق.', 'You are the last member, so the team is removed.')
          : (captain
                ? context.t(
                    'تنتقل القيادة إلى نائبك أو إلى العضو التالي.',
                    'The captaincy passes to your vice captain or the next member.',
                  )
                : context.t('يمكنك طلب الانضمام من جديد.', 'You can ask to join again.')),
      confirmLabel: context.t('غادر الفريق', 'Leave team'),
      cancelLabel: context.t('ابقَ', 'Stay'),
      destructive: true,
    );
    if (!yes || !context.mounted) {
      return;
    }
    final NavigatorState nav = Navigator.of(context);
    final String done = context.t('غادرت الفريق', 'You left the team');
    final Outcome<void> r = await app.teams.leave(team.id);
    if (!context.mounted || showFailure(context, r)) {
      return;
    }
    UiToast.info(done);
    if (sole) {
      await nav.maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final String me = app.auth.myId;
    final bool member = team.has(me);
    final bool manage = app.teams.canManage(team);
    final Team? mine = app.teams.myTeam;
    final List<TeamMember> members = <TeamMember>[...team.members]
      ..sort((TeamMember a, TeamMember b) {
        int rank(TeamRole r) => switch (r) {
          TeamRole.captain => 0,
          TeamRole.vice => 1,
          TeamRole.player => 2,
        };
        final int byRole = rank(a.role).compareTo(rank(b.role));
        return byRole != 0 ? byRole : a.number.compareTo(b.number);
      });
    final List<JoinRequest> requests = manage ? app.teams.pendingFor(team.id) : const <JoinRequest>[];
    final List<MatchGame> games = app.matches.inList(app.matches.ofTeam(team.id)).take(5).toList();
    final List<Tournament> tournaments = app.tournaments.forTeam(team.id);
    final int incoming = member ? app.matches.incoming.length : 0;

    return Scaffold(
      appBar: UiAppBar(
        title: context.bi(team.name),
        actions: <Widget>[
          if (manage)
            UiIconButton(
              icon: Icons.edit_outlined,
              tooltip: context.t('تعديل الفريق', 'Edit team'),
              onPressed: () => pushScreen<void>(context, TeamFormScreen(team: team)),
            ),
        ],
      ),
      body: UiMaxWidth(
        maxWidth: 640,
        child: RefreshIndicator(
          onRefresh: () => Future.wait(<Future<void>>[
            app.teams.loadTeam(team.id),
            app.teams.loadRequests(),
            app.matches.loadOfTeam(team.id),
          ]),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  TeamCrestOf(team, size: 72),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(context.bi(team.name), style: context.tH3),
                        const SizedBox(height: 2),
                        Text(
                          context.t(
                            '${context.bi(team.city)} · منذ ${team.founded.year}',
                            '${context.bi(team.city)} · since ${team.founded.year}',
                          ),
                          style: context.tMuted,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                            if (member)
                              UiBadge(
                                app.teams.isCaptain(team)
                                    ? context.bi(teamRoleLabel(TeamRole.captain))
                                    : context.t('فريقك', 'Your team'),
                                variant: UiBadgeVariant.primary,
                                dense: true,
                              ),
                            if (team.recruiting)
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
                    ),
                  ),
                ],
              ),
              if (team.bio.trim().isNotEmpty) ...<Widget>[
                const SizedBox(height: 14),
                Text(team.bio, style: context.tBody.copyWith(height: 1.6)),
              ],
              const SizedBox(height: 16),
              _StatsCard(team: team),
              if (member) ...<Widget>[
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: UiButton(
                        label: context.t('محادثة الفريق', 'Team chat'),
                        icon: Icons.forum_outlined,
                        variant: UiButtonVariant.gradient,
                        expand: true,
                        onPressed: () => openGroupChat(context, team.id),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: UiButton(
                        label: incoming > 0
                            ? context.t('التحدّيات ($incoming)', 'Challenges ($incoming)')
                            : context.t('التحدّيات', 'Challenges'),
                        icon: Icons.sports_mma_rounded,
                        variant: UiButtonVariant.outline,
                        expand: true,
                        onPressed: () => pushScreen<void>(context, const ChallengesScreen()),
                      ),
                    ),
                  ],
                ),
              ],
              if (requests.isNotEmpty) ...<Widget>[
                UiSectionHeader(
                  title: context.t(
                    'طلبات الانضمام (${requests.length})',
                    'Join requests (${requests.length})',
                  ),
                  padding: const EdgeInsets.fromLTRB(0, 24, 0, 10),
                ),
                for (final JoinRequest r in requests)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _RequestCard(request: r),
                  ),
              ],
              UiSectionHeader(
                title: context.t('اللاعبون (${members.length})', 'Players (${members.length})'),
                action: manage ? context.t('ادعُ', 'Invite') : null,
                onAction: manage ? () => _invite(context) : null,
                padding: const EdgeInsets.fromLTRB(0, 24, 0, 10),
              ),
              UiGroup(
                children: <Widget>[for (final TeamMember m in members) _MemberTile(team: team, member: m)],
              ),
              if (games.isNotEmpty) ...<Widget>[
                UiSectionHeader(
                  title: context.t('مباريات الفريق', 'Team matches'),
                  padding: const EdgeInsets.fromLTRB(0, 24, 0, 10),
                ),
                for (final MatchGame g in games)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: MatchCard(match: g),
                  ),
              ],
              if (tournaments.isNotEmpty) ...<Widget>[
                UiSectionHeader(
                  title: context.t('البطولات', 'Tournaments'),
                  padding: const EdgeInsets.fromLTRB(0, 12, 0, 10),
                ),
                UiGroup(
                  children: <Widget>[
                    for (final Tournament t in tournaments)
                      UiItem(
                        leading: const UiIconBox(Icons.emoji_events_outlined),
                        title: context.bi(t.name),
                        subtitle: context.bi(tournamentStatusLabel(t.status)),
                        onTap: () => openTournament(context, t.id),
                      ),
                  ],
                ),
              ],
              if (member) ...<Widget>[
                const SizedBox(height: 24),
                UiButton(
                  label: context.t('مغادرة الفريق', 'Leave team'),
                  icon: Icons.logout_rounded,
                  variant: UiButtonVariant.ghost,
                  expand: true,
                  onPressed: () => _leave(context),
                ),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: _bottomBar(context, member: member, mine: mine),
    );
  }

  Widget? _bottomBar(BuildContext context, {required bool member, required Team? mine}) {
    final AppState app = context.app;
    if (member) {
      return null;
    }
    if (mine == null) {
      final JoinRequest? invitation = app.teams.invitationFrom(team.id);
      if (invitation != null) {
        return UiStickyBar(child: InvitationCard(request: invitation));
      }
      final bool pending = app.teams.myRequestTo(team.id) != null;
      return UiStickyBar(
        child: pending
            ? Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      context.t('طلبك قيد المراجعة عند القائد.', 'Your request is with the captain.'),
                      style: context.tMuted,
                    ),
                  ),
                  const SizedBox(width: 12),
                  UiButton(
                    label: context.t('سحب الطلب', 'Withdraw'),
                    variant: UiButtonVariant.outline,
                    size: UiButtonSize.lg,
                    onPressed: () async {
                      final Outcome<void> r = await app.teams.withdrawRequest(team.id);
                      if (context.mounted && !showFailure(context, r)) {
                        UiToast.info(context.t('سُحب الطلب', 'Request withdrawn'));
                      }
                    },
                  ),
                ],
              )
            : UiButton(
                label: context.t('اطلب الانضمام', 'Ask to join'),
                icon: Icons.person_add_alt_1_rounded,
                variant: UiButtonVariant.gradient,
                size: UiButtonSize.lg,
                expand: true,
                onPressed: () => showJoinTeamSheet(context, team),
              ),
      );
    }
    if (app.teams.canManage(mine)) {
      return UiStickyBar(
        child: UiButton(
          label: context.t('تحدَّ هذا الفريق', 'Challenge this team'),
          icon: Icons.sports_mma_rounded,
          variant: UiButtonVariant.gradient,
          size: UiButtonSize.lg,
          expand: true,
          onPressed: () => showChallengeSheet(context, team),
        ),
      );
    }
    return null;
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.team});

  final Team team;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    Widget stat(int value, String label) => Expanded(
      child: Column(
        children: <Widget>[
          Text('$value', style: context.tH3.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(label, style: context.tMutedSm, maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
    final int diff = team.goalsFor - team.goalsAgainst;
    return UiCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              stat(team.played, context.t('مباريات', 'Played')),
              stat(team.wins, context.t('فوز', 'Won')),
              stat(team.draws, context.t('تعادل', 'Drawn')),
              stat(team.losses, context.t('خسارة', 'Lost')),
            ],
          ),
          const SizedBox(height: 14),
          Divider(height: 1, color: p.border),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Icon(Icons.sports_soccer_rounded, size: 16, color: p.mutedForeground),
              const SizedBox(width: 6),
              Expanded(
                child: Text(context.t('الأهداف (له – عليه)', 'Goals (for – against)'), style: context.tMuted),
              ),
              Text(
                '${context.score(team.goalsFor, team.goalsAgainst)}  ${ltr('(${diff > 0 ? '+' : ''}$diff)')}',
                style: context.tLabel,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({required this.team, required this.member});

  final Team team;
  final TeamMember member;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UserProfile u = app.directory.user(member.userId);
    final bool me = member.userId == app.auth.myId;
    final bool canAct = app.teams.canManage(team) && !me && member.role != TeamRole.captain;
    final String name = u.displayName(arabic: context.isArabic);
    return UiItem(
      leading: UiAvatar(name: name, photo: u.photo, seed: u.id, size: 40),
      title: me ? '$name (${context.t('أنت', 'you')})' : name,
      subtitle: '${context.bi(u.position.label)} · #${member.number}',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (member.role != TeamRole.player)
            UiBadge(
              context.bi(teamRoleLabel(member.role)),
              variant: member.role == TeamRole.captain ? UiBadgeVariant.brand : UiBadgeVariant.secondary,
              dense: true,
            ),
          if (canAct) ...<Widget>[
            const SizedBox(width: 4),
            UiIconButton(
              icon: Icons.more_horiz_rounded,
              tooltip: context.t('إدارة اللاعب', 'Manage player'),
              size: UiButtonSize.sm,
              onPressed: () => showMemberSheet(context, team, member),
            ),
          ],
        ],
      ),
      showChevron: false,
      onTap: () => openProfile(context, member.userId),
    );
  }
}

class _RequestCard extends StatefulWidget {
  const _RequestCard({required this.request});

  final JoinRequest request;

  @override
  State<_RequestCard> createState() => _RequestCardState();
}

class _RequestCardState extends State<_RequestCard> {
  bool? _sending;

  Future<void> _answer({required bool accept, required String name}) async {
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
      UiToast.success(context.t('انضم $name إلى الفريق', '$name joined the team'));
    } else {
      UiToast.info(context.t('رُفض الطلب', 'Request declined'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final JoinRequest request = widget.request;
    final AppState app = context.app;
    final UserProfile u = app.directory.user(request.userId);
    final String name = u.displayName(arabic: context.isArabic);
    return UiCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          UiPressable(
            onTap: () => openProfile(context, u.id),
            semanticLabel: name,
            builder: (BuildContext context, Set<WidgetState> s) => Row(
              children: <Widget>[
                UiAvatar(name: name, photo: u.photo, seed: u.id, size: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(name, style: context.tLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(
                        '${context.bi(u.position.label)} · ${context.bi(u.level.label)}',
                        style: context.tMutedSm,
                      ),
                    ],
                  ),
                ),
                Text(context.fmtAgo(request.at), style: context.tMutedSm),
              ],
            ),
          ),
          if (request.message.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Text(request.message, style: context.tBody.copyWith(height: 1.5)),
          ],
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: UiButton(
                  label: context.t('قبول', 'Accept'),
                  icon: Icons.check_rounded,
                  size: UiButtonSize.sm,
                  expand: true,
                  loading: _sending ?? false,
                  onPressed: () => _answer(accept: true, name: name),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: UiButton(
                  label: context.t('رفض', 'Decline'),
                  variant: UiButtonVariant.outline,
                  size: UiButtonSize.sm,
                  expand: true,
                  loading: _sending == false,
                  onPressed: () => _answer(accept: false, name: name),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
