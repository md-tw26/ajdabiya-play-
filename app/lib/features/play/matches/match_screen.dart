import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/data/models/chat_models.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/messages/person_picker_sheet.dart';
import 'package:ajdabiya_play/features/play/matches/match_widgets.dart';
import 'package:ajdabiya_play/features/play/matches/rate_players_sheet.dart';
import 'package:ajdabiya_play/features/play/matches/result_sheet.dart';
import 'package:ajdabiya_play/features/play/play_labels.dart';
import 'package:ajdabiya_play/features/play/teams/team_widgets.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/guest_gate.dart';
import 'package:ajdabiya_play/shared/match_feedback.dart';
import 'package:ajdabiya_play/shared/venue_text.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

/// One match: who plays, when and where, what it costs, and everything the
/// person can do about it: join, leave, chat, invite, enter the result.
class MatchScreen extends StatelessWidget {
  const MatchScreen({super.key, required this.matchId});

  final String matchId;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    Widget page(Widget body) => Scaffold(
      appBar: UiAppBar(title: context.t('المباراة', 'Match')),
      body: body,
    );
    return RemoteItem<MatchGame>(
      on: <Listenable>[app.matches, app.directory, app.teams, app.auth, app.booking],
      find: () => app.matches.byId(matchId),
      load: () => app.matches.loadMatch(matchId),
      skeleton: page(const CardListSkeleton(picture: 0)),
      gone: (BuildContext context) => page(
        UiEmpty(
          icon: Icons.sports_soccer_rounded,
          title: context.t('لم نجد هذه المباراة', 'We could not find this match'),
          description: context.t(
            'ربما أُلغيت أو تغيّر رابطها.',
            'It may have been removed or its link changed.',
          ),
        ),
      ),
      builder: (BuildContext context, MatchGame m) => _MatchView(match: m),
    );
  }
}

class _MatchView extends StatelessWidget {
  const _MatchView({required this.match});

  final MatchGame match;

  // ---------------------------------------------------------------- actions --

  Future<void> _copyLink(BuildContext context) async {
    final String done = context.t('تم نسخ رابط المباراة', 'Match link copied');
    await Clipboard.setData(ClipboardData(text: matchLink(context, match.id)));
    UiToast.success(done);
  }

  Future<void> _invite(BuildContext context) async {
    if (!requireAccount(
      context,
      reason: context.t('سجّل الدخول لتدعو لاعبين.', 'Sign in to invite players.'),
    )) {
      return;
    }
    final String? id = await showPersonPicker(
      context,
      title: context.t('ادعُ لاعباً', 'Invite a player'),
      description: context.t('نرسل له بطاقة المباراة في رسالة.', 'We send the match card in a message.'),
    );
    if (id == null || !context.mounted) {
      return;
    }
    final AppState app = context.app;
    final String text = context.t('دعوة إلى مباراة', 'Match invite');
    final String done = context.t('أُرسلت الدعوة', 'Invite sent');
    final Outcome<ChatThread> r = await app.chat.openDirect(id);
    if (!context.mounted || showFailure(context, r)) {
      return;
    }
    app.chat.send(r.value!.id, text: text, kind: MessageKind.matchInvite, refId: match.id);
    UiToast.success(done);
  }

  Future<void> _leave(BuildContext context) async {
    final bool yes = await showUiConfirm(
      context,
      title: context.t('مغادرة المباراة؟', 'Leave this match?'),
      description: context.t('يُفرَّغ مقعدك ليأخذه لاعب آخر.', 'Your seat is freed for another player.'),
      confirmLabel: context.t('غادر', 'Leave'),
      cancelLabel: context.t('ابقَ', 'Stay'),
      destructive: true,
    );
    if (!yes || !context.mounted) {
      return;
    }
    final Outcome<MatchGame> r = await context.app.matches.leave(match.id);
    if (context.mounted && !showFailure(context, r)) {
      UiToast.info(context.t('غادرت المباراة', 'You left the match'));
    }
  }

  Future<void> _cancel(BuildContext context) async {
    final bool paid = match.bookingId != null;
    final bool yes = await showUiConfirm(
      context,
      title: context.t('إلغاء المباراة؟', 'Cancel this match?'),
      description: paid
          ? context.t(
              'يُلغى حجز الملعب أيضاً ويُعاد المبلغ حسب سياسة الإلغاء. يُبلَّغ اللاعبون.',
              'The pitch booking is cancelled too and refunded under the cancellation policy.',
            )
          : context.t('يُبلَّغ اللاعبون بالإلغاء.', 'The players are told it is off.'),
      confirmLabel: context.t('ألغِ المباراة', 'Cancel match'),
      cancelLabel: context.t('رجوع', 'Back'),
      destructive: true,
    );
    if (!yes || !context.mounted) {
      return;
    }
    final Outcome<MatchGame> r = await context.app.matches.cancelMatch(match.id);
    if (context.mounted && !showFailure(context, r)) {
      UiToast.info(context.t('أُلغيت المباراة', 'Match cancelled'));
    }
  }

  // ------------------------------------------------------------------ build --

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final MatchGame m = match;
    final Venue? venue = app.directory.venue(m.venueId);
    final String me = app.auth.myId;
    final bool inside = app.matches.isIn(m);
    final bool creator = m.createdBy == me && me.isNotEmpty;
    final bool involved = _mayEnterResult(app, inside: inside, creator: creator);
    final bool over = app.matches.isOver(m);
    final bool cancelled = m.status == MatchStatus.cancelled;
    final bool joinable = canJoinMatch(app, m);
    final bool started = !clockNow().isBefore(m.start);
    final bool scored = m.scoreA != null && m.scoreB != null;
    final bool upcoming = !over && !cancelled;
    final Team? a = app.teams.byId(m.teamAId);
    final Team? b = app.teams.byId(m.teamBId);
    final (String, UiBadgeVariant) state = matchStateNow(context, m);

    final Widget? bar = _bar(
      context,
      joinable: joinable,
      inside: inside,
      creator: creator,
      over: over,
      cancelled: cancelled,
    );

    return Scaffold(
      appBar: UiAppBar(
        title: context.t('المباراة', 'Match'),
        actions: <Widget>[
          UiIconButton(
            icon: Icons.ios_share_rounded,
            tooltip: context.t('انسخ الرابط', 'Copy link'),
            onPressed: () => _copyLink(context),
          ),
        ],
      ),
      body: UiMaxWidth(
        maxWidth: 640,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: <Widget>[
            if (a != null && b != null)
              _TeamsHero(match: m, a: a, b: b, scored: scored)
            else
              _PitchHero(match: m, venue: venue),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                UiBadge(state.$1, variant: state.$2),
                UiBadge(
                  context.bi(matchKindLabel(m.kind)),
                  variant: UiBadgeVariant.secondary,
                  icon: matchKindIcon(m.kind),
                ),
                if (venue != null) UiBadge(venue.type.code, variant: UiBadgeVariant.outline),
                UiBadge(context.bi(m.level.label), variant: UiBadgeVariant.outline),
              ],
            ),
            if (scored || (started && involved && !cancelled)) ...<Widget>[
              const SizedBox(height: 14),
              _ResultSection(match: m, involved: involved, scored: scored),
            ],
            if (scored) _Scorers(match: m),
            if (inside && !cancelled && !clockNow().isBefore(m.end) && m.players.length > 1) ...<Widget>[
              const SizedBox(height: 12),
              UiButton(
                label: context.t('قيّم من لعبت معهم', 'Rate who you played with'),
                icon: Icons.star_outline_rounded,
                variant: UiButtonVariant.outline,
                expand: true,
                onPressed: () => showRatePlayers(context, m),
              ),
            ],
            const SizedBox(height: 16),
            UiGroup(
              children: <Widget>[
                UiItem(
                  leading: const UiIconBox(Icons.event_rounded),
                  title: '${context.fmtWeekday(m.start)} ${context.fmtDayMonth(m.start)}',
                  subtitle:
                      '${context.fmtClock(m.start)} – ${context.fmtClock(m.start.add(Duration(minutes: m.minutes)))} · ${context.fmtDuration(m.minutes)}${upcoming ? ' · ${startsInText(context, m.start)}' : ''}',
                  showChevron: false,
                ),
                UiItem(
                  leading: const UiIconBox(Icons.place_outlined),
                  title: venue == null ? '—' : context.bi(venue.name),
                  subtitle: venue == null ? null : venuePlace(context, venue, withCity: true),
                  onTap: venue == null ? null : () => openVenue(context, venue.id),
                ),
                UiItem(
                  leading: const UiIconBox(Icons.payments_outlined),
                  title: context.t(
                    'حصة اللاعب ${context.fmtMoney(m.costPerPlayer)}',
                    'Each player pays ${context.fmtMoney(m.costPerPlayer)}',
                  ),
                  subtitle: m.bookingId != null
                      ? context.t('الملعب محجوز ومؤكد', 'The pitch is booked')
                      : context.t('الملعب لم يُحجز بعد', 'The pitch is not booked yet'),
                  showChevron: false,
                ),
              ],
            ),
            if (m.note.trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              UiCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(Icons.format_quote_rounded, size: 20, color: p.mutedForeground),
                    const SizedBox(width: 8),
                    Expanded(child: Text(m.note, style: context.tBody.copyWith(height: 1.5))),
                  ],
                ),
              ),
            ],
            if (upcoming) ...<Widget>[
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  if (!m.full)
                    Expanded(
                      child: UiButton(
                        label: context.t('ادعُ لاعباً', 'Invite a player'),
                        icon: Icons.person_add_alt_1_rounded,
                        variant: UiButtonVariant.outline,
                        expand: true,
                        onPressed: () => _invite(context),
                      ),
                    ),
                  if (!m.full) const SizedBox(width: 8),
                  Expanded(
                    child: UiButton(
                      label: context.t('انسخ الرابط', 'Copy link'),
                      icon: Icons.link_rounded,
                      variant: UiButtonVariant.outline,
                      expand: true,
                      onPressed: () => _copyLink(context),
                    ),
                  ),
                ],
              ),
            ],
            UiSectionHeader(
              title: context.t(
                'اللاعبون (${m.playerIds.length}/${m.playersNeeded})',
                'Players (${m.playerIds.length}/${m.playersNeeded})',
              ),
              padding: const EdgeInsets.fromLTRB(0, 22, 0, 10),
            ),
            UiProgress(value: m.playersNeeded == 0 ? 0 : m.playerIds.length / m.playersNeeded),
            const SizedBox(height: 12),
            UiGroup(
              children: <Widget>[
                for (final String id in m.playerIds) _PlayerTile(userId: id, creator: id == m.createdBy),
              ],
            ),
            if (!m.full && upcoming) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                context.t(
                  'تبقّى ${context.countOf(m.spotsLeft, ar: ('مقعد', 'مقعدان', 'مقاعد', 'مقعداً'), en: ('seat', 'seats'))}. شارك المباراة لتكتمل.',
                  '${context.countOf(m.spotsLeft, ar: ('مقعد', 'مقعدان', 'مقاعد', 'مقعداً'), en: ('seat', 'seats'))} left. Share the match to fill it.',
                ),
                style: context.tMutedSm,
              ),
            ],
            if (creator && upcoming) ...<Widget>[
              const SizedBox(height: 20),
              UiButton(
                label: context.t('إلغاء المباراة', 'Cancel match'),
                icon: Icons.close_rounded,
                variant: UiButtonVariant.ghost,
                expand: true,
                onPressed: () => _cancel(context),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: bar,
    );
  }

  /// Between two teams their captains enter the score; in an open match any
  /// player can.
  bool _mayEnterResult(AppState app, {required bool inside, required bool creator}) {
    if (match.teamAId == null || match.teamBId == null) {
      return inside || creator;
    }
    final Team? mine = app.teams.myTeam;
    return creator ||
        mine != null && (mine.id == match.teamAId || mine.id == match.teamBId) && app.teams.canManage(mine);
  }

  Widget? _bar(
    BuildContext context, {
    required bool joinable,
    required bool inside,
    required bool creator,
    required bool over,
    required bool cancelled,
  }) {
    if (cancelled) {
      return null;
    }
    if (joinable) {
      return UiStickyBar(
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(context.t('حصتك', 'Your share'), style: context.tMutedSm),
                  Text(
                    context.fmtMoney(match.costPerPlayer),
                    style: context.tTitle.copyWith(color: context.ui.primaryInk, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            UiButton(
              label: context.t('انضم إلى المباراة', 'Join match'),
              icon: Icons.add_rounded,
              variant: UiButtonVariant.gradient,
              size: UiButtonSize.lg,
              onPressed: () => joinMatch(context, match.id),
            ),
          ],
        ),
      );
    }
    if (!(inside || creator)) {
      return null;
    }
    return UiStickyBar(
      child: Row(
        children: <Widget>[
          Expanded(
            child: UiButton(
              label: context.t('محادثة المباراة', 'Match chat'),
              icon: Icons.forum_outlined,
              variant: UiButtonVariant.gradient,
              size: UiButtonSize.lg,
              expand: true,
              onPressed: () => openGroupChat(context, match.id),
            ),
          ),
          if (!over && !creator) ...<Widget>[
            const SizedBox(width: 8),
            UiButton(
              label: context.t('غادر', 'Leave'),
              variant: UiButtonVariant.outline,
              size: UiButtonSize.lg,
              onPressed: () => _leave(context),
            ),
          ],
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------- heroes ----

class _TeamsHero extends StatelessWidget {
  const _TeamsHero({required this.match, required this.a, required this.b, required this.scored});

  final MatchGame match;
  final Team a;
  final Team b;
  final bool scored;

  @override
  Widget build(BuildContext context) {
    return UiCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(child: _TeamSide(team: a)),
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(
              scored ? matchScoreText(context, match) : context.t('ضد', 'VS'),
              style: context.tH3.copyWith(fontSize: scored ? 30 : 20, fontWeight: FontWeight.w800),
            ),
          ),
          Expanded(child: _TeamSide(team: b)),
        ],
      ),
    );
  }
}

class _TeamSide extends StatelessWidget {
  const _TeamSide({required this.team});

  final Team team;

  @override
  Widget build(BuildContext context) {
    return UiPressable(
      onTap: () => openTeam(context, team.id),
      semanticLabel: context.bi(team.name),
      builder: (BuildContext context, Set<WidgetState> s) => Column(
        children: <Widget>[
          TeamCrestOf(team, size: 56),
          const SizedBox(height: 8),
          Text(
            context.bi(team.name),
            style: context.tLabel,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            teamRecordText(context, team),
            style: context.tMutedSm,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _PitchHero extends StatelessWidget {
  const _PitchHero({required this.match, required this.venue});

  final MatchGame match;
  final Venue? venue;

  @override
  Widget build(BuildContext context) {
    final UserProfile organiser = context.app.directory.user(match.createdBy);
    return UiCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: <Widget>[
          UiIconBox(matchKindIcon(match.kind), size: 52),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  venue == null ? context.bi(matchKindLabel(match.kind)) : context.bi(venue!.name),
                  style: context.tH3,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  context.t(
                    'ينظّمها ${organiser.displayName(arabic: true)}',
                    'Organised by ${organiser.displayName(arabic: false)}',
                  ),
                  style: context.tMutedSm,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- players ----

class _PlayerTile extends StatelessWidget {
  const _PlayerTile({required this.userId, required this.creator});

  final String userId;
  final bool creator;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UserProfile u = app.directory.user(userId);
    final bool me = userId == app.auth.myId;
    return UiItem(
      leading: UiAvatar(
        name: u.displayName(arabic: context.isArabic),
        photo: u.photo,
        seed: u.id,
        size: 40,
      ),
      title: me ? context.t('أنت', 'You') : u.displayName(arabic: context.isArabic),
      subtitle: '${context.bi(u.position.label)} · ${context.bi(u.level.label)}',
      trailing: creator
          ? UiBadge(context.t('المنظّم', 'Organiser'), variant: UiBadgeVariant.brand, dense: true)
          : null,
      showChevron: false,
      onTap: () => openProfile(context, userId),
    );
  }
}

// ----------------------------------------------------------------- result ----

class _ResultSection extends StatelessWidget {
  const _ResultSection({required this.match, required this.involved, required this.scored});

  final MatchGame match;
  final bool involved;
  final bool scored;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final MatchGame m = match;
    if (!scored) {
      return UiCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(context.t('كيف انتهت المباراة؟', 'How did it end?'), style: context.tLabel),
            const SizedBox(height: 4),
            Text(
              context.t(
                'أدخل النتيجة ليؤكدها الطرف الآخر فتُحتسب.',
                'Enter the score; the other side confirms it and it counts.',
              ),
              style: context.tMutedSm,
            ),
            const SizedBox(height: 12),
            UiButton(
              label: context.t('سجّل النتيجة', 'Enter the result'),
              icon: Icons.sports_score_rounded,
              expand: true,
              onPressed: () => showMatchResultSheet(context, m),
            ),
          ],
        ),
      );
    }
    final String score = matchScoreText(context, m);
    if (m.resultConfirmed) {
      return UiAlert(
        variant: UiAlertVariant.success,
        icon: Icons.verified_rounded,
        title: context.t('نتيجة مؤكدة $score', 'Confirmed result $score'),
        description: m.teamAId != null && m.teamBId != null
            ? context.t('سُجّلت في سجلّ الفريقين.', 'It is in both teams\' records.')
            : null,
      );
    }
    if (m.resultBy == app.auth.myId) {
      return UiAlert(
        variant: UiAlertVariant.warning,
        icon: Icons.hourglass_top_rounded,
        title: context.t('أرسلت النتيجة $score', 'You sent the result $score'),
        description: context.t('بانتظار تأكيد الطرف الآخر.', 'Waiting for the other side to confirm.'),
        action: Align(
          alignment: AlignmentDirectional.centerStart,
          child: UiButton(
            label: context.t('تعديل النتيجة', 'Change the result'),
            variant: UiButtonVariant.outline,
            size: UiButtonSize.sm,
            onPressed: () => showMatchResultSheet(context, m),
          ),
        ),
      );
    }
    if (m.canConfirm) {
      return ResultPrompt(match: m, opensMatch: false);
    }
    return UiAlert(
      variant: UiAlertVariant.info,
      icon: Icons.hourglass_top_rounded,
      title: context.t('النتيجة $score', 'Result $score'),
      description: context.t('بانتظار تأكيد اللاعبين.', 'Waiting for the players to confirm.'),
    );
  }
}

/// Who scored, who set the goals up, and the player of the match.
class _Scorers extends StatelessWidget {
  const _Scorers({required this.match});

  final MatchGame match;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final List<MatchPlayer> lines =
        match.players
            .where((MatchPlayer p) => p.goals > 0 || p.assists > 0 || p.userId == match.mvpId)
            .toList()
          ..sort((MatchPlayer a, MatchPlayer b) => b.goals.compareTo(a.goals));
    if (lines.isEmpty) {
      return const SizedBox.shrink();
    }
    String note(MatchPlayer p) => <String>[
      if (p.goals > 0)
        context.countOf(p.goals, ar: ('هدف', 'هدفان', 'أهداف', 'هدفاً'), en: ('goal', 'goals')),
      if (p.assists > 0)
        context.countOf(
          p.assists,
          ar: ('تمريرة حاسمة', 'تمريرتان حاسمتان', 'تمريرات حاسمة', 'تمريرة حاسمة'),
          en: ('assist', 'assists'),
        ),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: UiGroup(
        children: <Widget>[
          for (final MatchPlayer p in lines)
            UiItem(
              leading: UiAvatar(
                name: app.directory.user(p.userId).displayName(arabic: context.isArabic),
                photo: app.directory.user(p.userId).photo,
                seed: p.userId,
                size: 34,
              ),
              title: app.directory.user(p.userId).displayName(arabic: context.isArabic),
              subtitle: note(p).isEmpty ? null : note(p),
              trailing: p.userId == match.mvpId
                  ? UiBadge(
                      context.t('نجم المباراة', 'Star'),
                      variant: UiBadgeVariant.warning,
                      icon: Icons.star_rounded,
                      dense: true,
                    )
                  : null,
              onTap: () => openProfile(context, p.userId),
            ),
        ],
      ),
    );
  }
}
