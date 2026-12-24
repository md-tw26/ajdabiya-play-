import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/features/play/teams/challenge_sheet.dart';
import 'package:ajdabiya_play/features/play/teams/team_widgets.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// The challenges your team sent and received, and how they were answered.
class ChallengesScreen extends StatefulWidget {
  const ChallengesScreen({super.key, this.initialTab = 0});

  /// 0 received, 1 sent, 2 answered.
  final int initialTab;

  @override
  State<ChallengesScreen> createState() => _ChallengesScreenState();
}

class _ChallengesScreenState extends State<ChallengesScreen> {
  late int _tab = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Scaffold(
      appBar: UiAppBar(title: context.t('التحدّيات', 'Challenges')),
      body: LoadOnce(
        load: app.matches.loadChallenges,
        child: Watch(
          on: <Listenable>[app.matches, app.teams, app.auth, app.directory],
          builder: (BuildContext context) => LoadGate(
            load: app.matches.challengesLoad,
            retry: app.matches.loadChallenges,
            skeleton: const CardListSkeleton(picture: 0),
            builder: (BuildContext context) {
              final Team? mine = app.teams.myTeam;
              if (mine == null) {
                return UiEmpty(
                  icon: Icons.sports_mma_rounded,
                  title: context.t('التحدّيات للفرق', 'Challenges are for teams'),
                  description: context.t(
                    'انضم إلى فريق أو أنشئ فريقك لتتحدّى الفرق الأخرى.',
                    'Join a team or create yours to challenge other teams.',
                  ),
                  action: UiButton(
                    label: context.t('رجوع', 'Back'),
                    variant: UiButtonVariant.outline,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                );
              }
              final List<Challenge> incoming = app.matches.incoming;
              final List<Challenge> outgoing = app.matches.outgoing;
              final List<Challenge> answered = app.matches.answered;
              final List<Challenge> shown = switch (_tab) {
                0 => incoming,
                1 => outgoing,
                _ => answered,
              };
              return UiMaxWidth(
                maxWidth: 640,
                child: RefreshIndicator(
                  onRefresh: app.matches.loadChallenges,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                    children: <Widget>[
                      UiTabs(
                        tabs: <UiTabItem>[
                          UiTabItem(label: context.t('الواردة', 'Received'), count: incoming.length),
                          UiTabItem(label: context.t('المرسلة', 'Sent'), count: outgoing.length),
                          UiTabItem(label: context.t('السجل', 'History')),
                        ],
                        index: _tab,
                        onChanged: (int i) => setState(() => _tab = i),
                      ),
                      const SizedBox(height: 14),
                      if (_tab == 0 && !app.teams.canManage(mine) && incoming.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: UiAlert(
                            icon: Icons.info_outline_rounded,
                            title: context.t('القائد ونائبه يردّان', 'The captain and vice captain answer'),
                            description: context.t(
                              'يمكنك الاطلاع على التحدّيات، والردّ يكون من إدارة الفريق.',
                              'You can read them; replies come from the team leaders.',
                            ),
                          ),
                        ),
                      if (shown.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 24),
                          child: UiEmpty(
                            icon: Icons.sports_mma_rounded,
                            title: switch (_tab) {
                              0 => context.t('لا تحدّيات واردة', 'No challenges received'),
                              1 => context.t('لا تحدّيات مرسلة', 'No challenges sent'),
                              _ => context.t('لا سجل بعد', 'No history yet'),
                            },
                            description: _tab == 2
                                ? context.t(
                                    'التحدّيات المنتهية تظهر هنا.',
                                    'Answered challenges show up here.',
                                  )
                                : context.t(
                                    'افتح صفحة فريق آخر واضغط «تحدَّ الفريق».',
                                    'Open another team and tap “Challenge team”.',
                                  ),
                          ),
                        )
                      else
                        for (final Challenge c in shown)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _ChallengeCard(challenge: c, myTeam: mine),
                          ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  const _ChallengeCard({required this.challenge, required this.myTeam});

  final Challenge challenge;
  final Team myTeam;

  (String, UiBadgeVariant, IconData) _status(BuildContext context) => switch (challenge.status) {
    ChallengeStatus.pending => (
      context.t('بانتظار الرد', 'Waiting'),
      UiBadgeVariant.warning,
      Icons.hourglass_top_rounded,
    ),
    ChallengeStatus.accepted => (
      context.t('مقبول', 'Accepted'),
      UiBadgeVariant.success,
      Icons.check_circle_outline_rounded,
    ),
    ChallengeStatus.declined => (
      context.t('مرفوض', 'Declined'),
      UiBadgeVariant.destructive,
      Icons.cancel_outlined,
    ),
    ChallengeStatus.countered => (
      context.t('عُرض وقت آخر', 'Other time offered'),
      UiBadgeVariant.info,
      Icons.update_rounded,
    ),
  };

  Future<void> _accept(BuildContext context) async {
    final Outcome<MatchGame?> r = await context.app.matches.respond(challenge.id, accept: true);
    if (!context.mounted || showFailure(context, r)) {
      return;
    }
    UiToast.success(
      context.t('قبلتم التحدّي', 'Challenge accepted'),
      description: context.t(
        'أُنشئت المباراة وتجدها في مبارياتك.',
        'The match is created and in your matches.',
      ),
    );
    final MatchGame? game = r.value;
    if (game != null) {
      openMatch(context, game.id);
    }
  }

  Future<void> _decline(BuildContext context) async {
    final bool yes = await showUiConfirm(
      context,
      title: context.t('رفض التحدّي؟', 'Decline this challenge?'),
      confirmLabel: context.t('ارفض', 'Decline'),
      cancelLabel: context.t('رجوع', 'Back'),
      destructive: true,
    );
    if (!yes || !context.mounted) {
      return;
    }
    final Outcome<MatchGame?> r = await context.app.matches.respond(challenge.id, accept: false);
    if (context.mounted && !showFailure(context, r)) {
      UiToast.info(context.t('رُفض التحدّي', 'Challenge declined'));
    }
  }

  Future<void> _withdraw(BuildContext context) async {
    final bool yes = await showUiConfirm(
      context,
      title: context.t('سحب التحدّي؟', 'Withdraw this challenge?'),
      confirmLabel: context.t('اسحب', 'Withdraw'),
      cancelLabel: context.t('رجوع', 'Back'),
      destructive: true,
    );
    if (!yes || !context.mounted) {
      return;
    }
    final Outcome<void> r = await context.app.matches.withdraw(challenge.id);
    if (context.mounted && !showFailure(context, r)) {
      UiToast.info(context.t('سُحب التحدّي', 'Challenge withdrawn'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final Challenge c = challenge;
    final bool sentByMe = c.fromTeamId == myTeam.id;
    final Team? other = app.teams.byId(sentByMe ? c.toTeamId : c.fromTeamId);
    final Venue? venue = c.venueId == null ? null : app.directory.venue(c.venueId!);
    final bool manage = app.teams.canManage(myTeam);
    final (String label, UiBadgeVariant variant, IconData icon) = _status(context);
    final String matchId = c.matchId ?? '';
    return UiCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              if (other != null) TeamCrestOf(other, size: 40) else const SizedBox(width: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      other == null ? '—' : context.bi(other.name),
                      style: context.tTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      sentByMe
                          ? context.t('أرسلتم التحدّي', 'You sent the challenge')
                          : context.t('تحدّاكم', 'They challenged you'),
                      style: context.tMutedSm,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              UiBadge(label, variant: variant, icon: icon, dense: true),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Icon(Icons.event_rounded, size: 16, color: p.mutedForeground),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${context.fmtDay(c.proposedAt)} · ${context.fmtClock(c.proposedAt)}',
                  style: context.tBody,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Icon(Icons.stadium_outlined, size: 16, color: p.mutedForeground),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  venue == null
                      ? context.t('الملعب يُحدَّد لاحقاً', 'Pitch to be agreed')
                      : context.bi(venue.name),
                  style: context.tBody,
                ),
              ),
            ],
          ),
          if (c.message.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: p.muted, borderRadius: UiRadius.rLg),
              child: Text(c.message, style: context.tBody.copyWith(height: 1.5)),
            ),
          ],
          if (c.status == ChallengeStatus.pending && !sentByMe && manage) ...<Widget>[
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: UiButton(
                    label: context.t('قبول', 'Accept'),
                    icon: Icons.check_rounded,
                    size: UiButtonSize.sm,
                    expand: true,
                    onPressed: () => _accept(context),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: UiButton(
                    label: context.t('رفض', 'Decline'),
                    variant: UiButtonVariant.outline,
                    size: UiButtonSize.sm,
                    expand: true,
                    onPressed: () => _decline(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            UiButton(
              label: context.t('اقترح وقتاً آخر', 'Suggest another time'),
              icon: Icons.update_rounded,
              variant: UiButtonVariant.ghost,
              size: UiButtonSize.sm,
              expand: true,
              onPressed: () => showCounterSheet(context, c),
            ),
          ],
          if (c.status == ChallengeStatus.pending && sentByMe && manage) ...<Widget>[
            const SizedBox(height: 12),
            UiButton(
              label: context.t('سحب التحدّي', 'Withdraw'),
              variant: UiButtonVariant.outline,
              size: UiButtonSize.sm,
              expand: true,
              onPressed: () => _withdraw(context),
            ),
          ],
          if (matchId.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            UiButton(
              label: context.t('افتح المباراة', 'Open the match'),
              icon: Icons.sports_soccer_rounded,
              size: UiButtonSize.sm,
              expand: true,
              onPressed: () => openMatch(context, matchId),
            ),
          ],
        ],
      ),
    );
  }
}
