import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/core/util/time_format.dart' show monthName;
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/features/play/play_labels.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// A match's headline: the two teams when it is team against team, the pitch
/// otherwise.
String matchHeadline(BuildContext context, MatchGame m) {
  final AppState app = context.app;
  final Team? a = app.teams.byId(m.teamAId);
  final Team? b = app.teams.byId(m.teamBId);
  if (a != null && b != null) {
    return '${context.bi(a.name)} × ${context.bi(b.name)}';
  }
  final Venue? v = app.directory.venue(m.venueId);
  return v == null ? context.bi(matchKindLabel(m.kind)) : context.bi(v.name);
}

/// "5 – 4", each number on its team's side. Empty until a score exists.
String matchScoreText(BuildContext context, MatchGame m) =>
    m.scoreA == null || m.scoreB == null ? '' : context.score(m.scoreA!, m.scoreB!);

/// What to call a match's state right now, and its color. The server keeps
/// open, confirmed, finished and cancelled; "being played" and "over" follow
/// from the clock.
(String, UiBadgeVariant) matchStateNow(BuildContext context, MatchGame m) {
  final DateTime now = clockNow();
  if (m.status == MatchStatus.open || m.status == MatchStatus.confirmed) {
    if (!now.isBefore(m.end)) {
      return (context.t('انتهى موعدها', 'Over'), UiBadgeVariant.secondary);
    }
    if (!now.isBefore(m.start)) {
      return (context.t('تُلعب الآن', 'Being played'), UiBadgeVariant.warning);
    }
  }
  return (
    context.bi(matchStatusLabel(m.status)),
    switch (m.status) {
      MatchStatus.open => UiBadgeVariant.brand,
      MatchStatus.confirmed => UiBadgeVariant.success,
      MatchStatus.finished => UiBadgeVariant.secondary,
      MatchStatus.cancelled => UiBadgeVariant.destructive,
    },
  );
}

/// "بعد 3 ساعات" / "in 3 hours": how long until [start].
String startsInText(BuildContext context, DateTime start) {
  final Duration d = start.difference(clockNow());
  if (d.inMinutes < 1) {
    return context.t('تبدأ الآن', 'Starting now');
  }
  if (d.inHours < 1) {
    final String n = context.countOf(
      d.inMinutes,
      ar: ('دقيقة', 'دقيقتين', 'دقائق', 'دقيقة'),
      en: ('minute', 'minutes'),
    );
    return context.t('بعد $n', 'in $n');
  }
  if (d.inDays < 1) {
    final String n = context.countOf(
      d.inHours,
      ar: ('ساعة', 'ساعتين', 'ساعات', 'ساعة'),
      en: ('hour', 'hours'),
    );
    return context.t('بعد $n', 'in $n');
  }
  final String n = context.countOf(d.inDays, ar: ('يوم', 'يومين', 'أيام', 'يوماً'), en: ('day', 'days'));
  return context.t('بعد $n', 'in $n');
}

/// Whether the person can still take a seat. A match between two teams only
/// has seats for their own players.
bool canJoinMatch(AppState app, MatchGame m) {
  final bool open =
      !app.matches.isIn(m) &&
      !app.matches.isOver(m) &&
      !m.full &&
      m.status != MatchStatus.cancelled &&
      m.status != MatchStatus.finished;
  if (!open || m.teamAId == null || m.teamBId == null) {
    return open;
  }
  final String? mine = app.teams.myTeam?.id;
  return mine != null && (mine == m.teamAId || mine == m.teamBId);
}

/// The other side's score is waiting: confirm it.
Future<void> confirmMatchResult(BuildContext context, MatchGame m) async {
  final Outcome<MatchGame> r = await context.app.matches.confirmResult(m.id);
  if (context.mounted && !showFailure(context, r)) {
    UiToast.success(context.t('تم تأكيد النتيجة', 'Result confirmed'));
  }
}

/// The other side's score is wrong: clear it so it can be entered again.
Future<void> disputeMatchResult(BuildContext context, MatchGame m) async {
  final bool yes = await showUiConfirm(
    context,
    title: context.t('لا توافق على النتيجة؟', 'Disagree with the result?'),
    description: context.t(
      'ستُمسح النتيجة المُدخلة ويمكن إدخالها من جديد.',
      'The entered score is cleared and can be entered again.',
    ),
    confirmLabel: context.t('نعم، لا أوافق', 'Yes, I disagree'),
    cancelLabel: context.t('رجوع', 'Back'),
    destructive: true,
  );
  if (!yes || !context.mounted) {
    return;
  }
  final Outcome<MatchGame> r = await context.app.matches.disputeResult(m.id);
  if (context.mounted && !showFailure(context, r)) {
    UiToast.info(context.t('مُسحت النتيجة', 'Result cleared'));
  }
}

/// The day of a match as a small calendar tile.
class DateBlock extends StatelessWidget {
  const DateBlock(this.date, {super.key});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return Container(
      width: 58,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: BoxDecoration(color: p.muted, borderRadius: UiRadius.rLg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(context.fmtWeekday(date, short: true), style: context.tMutedSm),
          ),
          Text(
            '${date.day}',
            style: context.tTitle.copyWith(fontSize: 22, height: 1.15, fontWeight: FontWeight.w800),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(monthName(date.month, arabic: context.isArabic), style: context.tMutedSm),
          ),
        ],
      ),
    );
  }
}

/// "A result waits for you": the other side entered a score and the person
/// answers it here.
class ResultPrompt extends StatefulWidget {
  const ResultPrompt({super.key, required this.match, this.opensMatch = true});

  final MatchGame match;

  /// Tapping the card opens the match. Off on the match's own screen.
  final bool opensMatch;

  @override
  State<ResultPrompt> createState() => _ResultPromptState();
}

class _ResultPromptState extends State<ResultPrompt> {
  bool _busy = false;

  Future<void> _confirm() async {
    setState(() => _busy = true);
    await confirmMatchResult(context, widget.match);
    if (mounted) {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final MatchGame match = widget.match;
    return UiCard(
      padding: const EdgeInsets.all(14),
      onTap: widget.opensMatch ? () => openMatch(context, match.id) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const UiIconBox(Icons.sports_score_rounded, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      context.t('نتيجة تنتظر تأكيدك', 'A result waits for your answer'),
                      style: context.tLabel,
                    ),
                    Text(
                      '${matchHeadline(context, match)} · ${matchScoreText(context, match)}',
                      style: context.tMutedSm,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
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
                  label: context.t('تأكيد', 'Confirm'),
                  icon: Icons.check_rounded,
                  size: UiButtonSize.sm,
                  expand: true,
                  loading: _busy,
                  onPressed: _confirm,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: UiButton(
                  label: context.t('لا أوافق', 'Disagree'),
                  variant: UiButtonVariant.outline,
                  size: UiButtonSize.sm,
                  expand: true,
                  onPressed: () => disputeMatchResult(context, match),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
