import 'dart:math' as math;

import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/features/play/play_labels.dart';
import 'package:ajdabiya_play/features/play/teams/team_form_screen.dart';
import 'package:ajdabiya_play/features/play/tournaments/tournament_card.dart';
import 'package:ajdabiya_play/features/play/tournaments/tournament_fixtures_tab.dart';
import 'package:ajdabiya_play/features/play/tournaments/tournament_overview_tab.dart';
import 'package:ajdabiya_play/features/play/tournaments/tournament_table_tab.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/guest_gate.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

/// One tournament: overview, fixtures, table and top scorers, with the way to
/// sign a team up (and out) while sign-ups are open.
class TournamentScreen extends StatefulWidget {
  const TournamentScreen({super.key, required this.tournamentId});

  final String tournamentId;

  @override
  State<TournamentScreen> createState() => _TournamentScreenState();
}

class _TournamentScreenState extends State<TournamentScreen> {
  int _tab = 0;
  bool _busy = false;

  Future<void> _register(Tournament t, Team team) async {
    final AppState app = context.app;
    final int balance = app.wallet.balance;
    if (t.fee > balance) {
      final bool topUp = await showUiConfirm(
        context,
        title: context.t('رصيدك لا يكفي', 'Your balance is not enough'),
        description: context.t(
          'الرسوم ${context.fmtMoney(t.fee)} ورصيدك ${context.fmtMoney(balance)}. اشحن المحفظة ثم سجّل فريقك.',
          'The fee is ${context.fmtMoney(t.fee)} and your balance is ${context.fmtMoney(balance)}. Top up, then sign your team up.',
        ),
        confirmLabel: context.t('اشحن المحفظة', 'Top up'),
        cancelLabel: context.t('رجوع', 'Back'),
      );
      if (topUp && mounted) {
        openWallet(context);
      }
      return;
    }
    final bool yes = await showUiConfirm(
      context,
      title: context.t('تسجيل ${context.bi(team.name)}؟', 'Sign up ${context.bi(team.name)}?'),
      description: t.fee == 0
          ? context.t('التسجيل مجاني.', 'Sign-up is free.')
          : context.t(
              'تُخصم الرسوم ${context.fmtMoney(t.fee)} من محفظتك (رصيدك ${context.fmtMoney(balance)}). تستردّها إن سحبت الفريق قبل البداية.',
              '${context.fmtMoney(t.fee)} comes out of your wallet (balance ${context.fmtMoney(balance)}). You get it back if you withdraw before the start.',
            ),
      confirmLabel: context.t('سجّل الفريق', 'Sign up'),
      cancelLabel: context.t('رجوع', 'Back'),
    );
    if (!yes || !mounted) {
      return;
    }
    setState(() => _busy = true);
    final Outcome<Tournament> r = await app.tournaments.register(t);
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (showFailure(context, r)) {
      return;
    }
    final bool started = r.value!.status == TournamentStatus.ongoing;
    UiToast.success(
      context.t('سُجّل فريقك', 'Your team is in'),
      description: started
          ? context.t('اكتمل العدد وانطلقت البطولة.', 'The field is full and the tournament has started.')
          : context.t('تنطلق البطولة عند اكتمال الفرق.', 'It starts once all the teams have joined.'),
    );
    if (started) {
      setState(() => _tab = 1);
    }
  }

  Future<void> _withdraw(Tournament t, Team team) async {
    final bool yes = await showUiConfirm(
      context,
      title: context.t('سحب الفريق من البطولة؟', 'Withdraw the team?'),
      description: t.fee > 0
          ? context.t(
              'تُردّ الرسوم ${context.fmtMoney(t.fee)} إلى محفظتك.',
              'The ${context.fmtMoney(t.fee)} fee goes back to your wallet.',
            )
          : context.t(
              'يمكنك التسجيل من جديد ما دام التسجيل مفتوحاً.',
              'You can sign up again while sign-ups are open.',
            ),
      confirmLabel: context.t('اسحب الفريق', 'Withdraw'),
      cancelLabel: context.t('ابقَ', 'Stay'),
      destructive: true,
    );
    if (!yes || !mounted) {
      return;
    }
    setState(() => _busy = true);
    final Outcome<Tournament> r = await context.app.tournaments.withdraw(t);
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (showFailure(context, r)) {
      return;
    }
    UiToast.info(
      context.t('سُحب فريقك', 'Your team withdrew'),
      description: t.fee > 0
          ? context.t('رُدّت الرسوم إلى محفظتك.', 'The fee is back in your wallet.')
          : null,
    );
  }

  Widget? _bar(Tournament t) {
    if (t.status != TournamentStatus.registration) {
      return null;
    }
    final AppState app = context.app;
    if (app.auth.isGuest) {
      return UiStickyBar(
        child: UiButton(
          label: context.t('سجّل فريقك', 'Sign your team up'),
          icon: Icons.how_to_reg_rounded,
          variant: UiButtonVariant.gradient,
          size: UiButtonSize.lg,
          expand: true,
          onPressed: () {
            requireAccount(
              context,
              reason: context.t(
                'سجّل الدخول لتسجّل فريقك في البطولة.',
                'Sign in to sign your team up for the tournament.',
              ),
            );
          },
        ),
      );
    }
    final Team? mine = app.teams.myTeam;
    if (mine == null) {
      return UiStickyBar(
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                context.t('تحتاج فريقاً لتشارك في البطولة.', 'You need a team to take part.'),
                style: context.tMuted,
              ),
            ),
            const SizedBox(width: 12),
            UiButton(
              label: context.t('أنشئ فريقاً', 'Create a team'),
              icon: Icons.add_rounded,
              variant: UiButtonVariant.gradient,
              size: UiButtonSize.lg,
              onPressed: () => pushScreen<void>(context, const TeamFormScreen()),
            ),
          ],
        ),
      );
    }
    final bool manage = app.teams.canManage(mine);
    if (t.teamIds.contains(mine.id)) {
      return UiStickyBar(
        child: Row(
          children: <Widget>[
            Icon(Icons.check_circle_outline_rounded, size: 20, color: context.appColors.success.color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                context.t('${context.bi(mine.name)} مسجّل', '${context.bi(mine.name)} is in'),
                style: context.tLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (manage) ...<Widget>[
              const SizedBox(width: 12),
              UiButton(
                label: context.t('سحب الفريق', 'Withdraw'),
                variant: UiButtonVariant.outline,
                size: UiButtonSize.lg,
                loading: _busy,
                onPressed: () => _withdraw(t, mine),
              ),
            ],
          ],
        ),
      );
    }
    if (!manage) {
      return UiStickyBar(
        child: Text(
          context.t(
            'القائد أو نائبه هو من يسجّل الفريق في البطولات.',
            'The captain or vice captain signs the team up.',
          ),
          style: context.tMuted,
          textAlign: TextAlign.center,
        ),
      );
    }
    if (!t.registrationOpen) {
      return UiStickyBar(
        child: Text(
          context.t('اكتمل عدد الفرق.', 'The field is full.'),
          style: context.tMuted,
          textAlign: TextAlign.center,
        ),
      );
    }
    return UiStickyBar(
      child: UiButton(
        label: t.fee == 0
            ? context.t('سجّل فريقك · مجاني', 'Sign your team up · Free')
            : context.t(
                'سجّل فريقك · ${context.fmtMoney(t.fee)}',
                'Sign your team up · ${context.fmtMoney(t.fee)}',
              ),
        icon: Icons.how_to_reg_rounded,
        variant: UiButtonVariant.gradient,
        size: UiButtonSize.lg,
        expand: true,
        loading: _busy,
        onPressed: () => _register(t, mine),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    Widget page(Widget body) => Scaffold(
      appBar: UiAppBar(title: context.t('البطولة', 'Tournament')),
      body: body,
    );
    return RemoteItem<Tournament>(
      on: <Listenable>[app.tournaments, app.teams, app.directory, app.wallet, app.auth],
      find: () => app.tournaments.byId(widget.tournamentId),
      load: () => app.tournaments.loadOne(widget.tournamentId),
      skeleton: page(const CardListSkeleton(picture: 0)),
      gone: (BuildContext context) => page(
        UiEmpty(
          icon: Icons.emoji_events_outlined,
          title: context.t('لم نجد هذه البطولة', 'We could not find this tournament'),
          description: context.t('ربما أُلغيت.', 'It may have been removed.'),
        ),
      ),
      builder: (BuildContext context, Tournament t) => Scaffold(
        appBar: UiAppBar(
          title: context.t('البطولة', 'Tournament'),
          actions: <Widget>[
            UiIconButton(
              icon: Icons.ios_share_rounded,
              tooltip: context.t('انسخ الرابط', 'Copy link'),
              onPressed: () => _copyLink(t),
            ),
          ],
        ),
        body: UiMaxWidth(
          maxWidth: 640,
          child: RefreshIndicator(
            onRefresh: () => app.tournaments.loadOne(t.id),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: <Widget>[
                _Header(tournament: t),
                const SizedBox(height: 18),
                UiTabs(
                  scrollable: true,
                  tabs: <UiTabItem>[
                    UiTabItem(label: context.t('نظرة عامة', 'Overview')),
                    UiTabItem(label: context.t('المباريات', 'Fixtures')),
                    UiTabItem(label: context.t('الترتيب', 'Table')),
                    UiTabItem(label: context.t('الهدّافون', 'Scorers')),
                  ],
                  index: _tab,
                  onChanged: (int i) => setState(() => _tab = i),
                ),
                const SizedBox(height: 16),
                switch (_tab) {
                  0 => TournamentOverviewTab(tournament: t),
                  1 => TournamentFixturesTab(tournament: t),
                  2 => TournamentTableTab(tournament: t),
                  _ => TournamentScorersTab(tournament: t),
                },
              ],
            ),
          ),
        ),
        bottomNavigationBar: _bar(t),
      ),
    );
  }

  Future<void> _copyLink(Tournament t) async {
    final String done = context.t('تم نسخ رابط البطولة', 'Tournament link copied');
    await Clipboard.setData(ClipboardData(text: tournamentLink(context, t.id)));
    UiToast.success(done);
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.tournament});

  final Tournament tournament;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final Tournament t = tournament;
    final bool guest = app.auth.isGuest;
    final Team? mine = guest ? null : app.teams.myTeam;
    final bool joined = app.tournaments.isRegistered(t, mine?.id);
    final bool organiser = !guest && app.tournaments.canManage(t);
    final Team? champion = app.teams.byId(t.championId);
    final double fill = t.maxTeams == 0 ? 0 : t.teamIds.length / t.maxTeams;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            const UiIconBox(Icons.emoji_events_outlined, size: 64),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(context.bi(t.name), style: context.tH3, maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(tournamentDates(context, t), style: context.tMuted),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      UiBadge(
                        context.bi(tournamentStatusLabel(t.status)),
                        variant: tournamentStatusVariant(t.status),
                        dense: true,
                      ),
                      if (organiser)
                        UiBadge(
                          context.t('أنت المنظّم', 'You organise it'),
                          variant: UiBadgeVariant.primary,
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
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _StatsCard(tournament: t, fill: fill),
        if (champion != null) ...<Widget>[
          const SizedBox(height: 12),
          UiAlert(
            variant: UiAlertVariant.success,
            icon: Icons.emoji_events_rounded,
            title: context.t('بطل البطولة', 'Champions'),
            description: context.bi(champion.name),
          ),
        ],
        if (organiser && t.status == TournamentStatus.registration) ...<Widget>[
          const SizedBox(height: 12),
          _OrganiserTools(tournament: t),
        ],
        if (organiser && t.status == TournamentStatus.ongoing) ...<Widget>[
          const SizedBox(height: 12),
          UiAlert(
            icon: Icons.sports_score_rounded,
            title: context.t('أنت منظّم هذه البطولة', 'You organise this tournament'),
            description: context.t(
              'أدخل النتائج من تبويب «المباريات» فيتحدّث الترتيب والهدّافون.',
              'Enter the scores in the Fixtures tab and the table and scorers update.',
            ),
          ),
        ],
      ],
    );
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.tournament, required this.fill});

  final Tournament tournament;
  final double fill;

  @override
  Widget build(BuildContext context) {
    final Tournament t = tournament;
    Widget stat(String value, String label) => Expanded(
      child: Column(
        children: <Widget>[
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: context.tH3.copyWith(fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 2),
          Text(label, style: context.tMutedSm, maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
    return UiCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              stat('${t.teamIds.length}/${t.maxTeams}', context.t('الفرق', 'Teams')),
              stat(tournamentFeeText(context, t), context.t('الرسوم', 'Entry fee')),
              stat(t.prize > 0 ? context.fmtMoney(t.prize) : '—', context.t('الجائزة', 'Prize')),
            ],
          ),
          if (t.status == TournamentStatus.registration) ...<Widget>[
            const SizedBox(height: 14),
            UiProgress(value: fill, gradient: true),
          ],
        ],
      ),
    );
  }
}

/// Before the start the organiser can begin with fewer teams, or call it off.
class _OrganiserTools extends StatefulWidget {
  const _OrganiserTools({required this.tournament});

  final Tournament tournament;

  @override
  State<_OrganiserTools> createState() => _OrganiserToolsState();
}

class _OrganiserToolsState extends State<_OrganiserTools> {
  static const int _fewest = 3;

  bool _busy = false;

  Future<void> _run(Future<Outcome<Tournament>> Function() action, String done) async {
    setState(() => _busy = true);
    final Outcome<Tournament> r = await action();
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (!showFailure(context, r)) {
      UiToast.success(done);
    }
  }

  Future<void> _start() async {
    final Tournament t = widget.tournament;
    final int missing = math.max(0, t.prize - t.fee * t.teamIds.length);
    final int more = missing - math.max(0, t.prize - t.fee * t.maxTeams);
    final bool yes = await showUiConfirm(
      context,
      title: context.t('ابدأ بـ ${t.teamIds.length} فرق؟', 'Start with ${t.teamIds.length} teams?'),
      description: more > 0
          ? context.t(
              'الرسوم لا تكفي الجائزة. يُخصم ${context.fmtMoney(more)} من محفظتك لإكمالها، ثم تُسحب المباريات.',
              'The fees do not cover the prize. ${context.fmtMoney(more)} comes out of your wallet to complete it, then the fixtures are drawn.',
            )
          : context.t(
              'يُغلق التسجيل وتُسحب المباريات الآن.',
              'Sign-ups close and the fixtures are drawn now.',
            ),
      confirmLabel: context.t('ابدأ البطولة', 'Start'),
      cancelLabel: context.t('رجوع', 'Back'),
    );
    if (yes && mounted) {
      await _run(
        () => context.app.tournaments.startNow(t),
        context.t('انطلقت البطولة', 'The tournament has started'),
      );
    }
  }

  Future<void> _callOff() async {
    final Tournament t = widget.tournament;
    final bool yes = await showUiConfirm(
      context,
      title: context.t('إلغاء البطولة؟', 'Call the tournament off?'),
      description: context.t(
        'تُردّ الرسوم لكل الفرق ويُردّ لك ضمان الجائزة. لا يمكن التراجع.',
        'Every fee and your prize deposit go back. This cannot be undone.',
      ),
      confirmLabel: context.t('ألغِ البطولة', 'Call it off'),
      cancelLabel: context.t('رجوع', 'Back'),
      destructive: true,
    );
    if (yes && mounted) {
      await _run(
        () => context.app.tournaments.callOff(t),
        context.t('أُلغيت البطولة ورُدّت الأموال', 'Called off, the money went back'),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool enough = widget.tournament.teamIds.length >= _fewest;
    return UiCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(context.t('أدوات المنظّم', 'Organiser tools'), style: context.tLabel),
          const SizedBox(height: 4),
          Text(
            enough
                ? context.t(
                    'تبدأ وحدها عند اكتمال الفرق أو في يومها الأول. يمكنك بدءها الآن.',
                    'It starts by itself when it is full or on its first day. You can start it now.',
                  )
                : context.t(
                    'تحتاج $_fewest فرق على الأقل لتبدأ.',
                    'At least $_fewest teams are needed to start.',
                  ),
            style: context.tMutedSm,
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: UiButton(
                  label: context.t('ابدأ الآن', 'Start now'),
                  icon: Icons.play_arrow_rounded,
                  size: UiButtonSize.sm,
                  expand: true,
                  loading: _busy,
                  onPressed: enough ? _start : null,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: UiButton(
                  label: context.t('إلغاء البطولة', 'Call it off'),
                  variant: UiButtonVariant.outline,
                  size: UiButtonSize.sm,
                  expand: true,
                  onPressed: _busy ? null : _callOff,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
