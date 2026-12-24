import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/core/util/text_utils.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/social_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/guest_gate.dart';
import 'package:ajdabiya_play/shared/widgets/team_crest.dart';
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:flutter/gestures.dart' show TapGestureRecognizer;

/// Text direction for a post: Arabic when it has Arabic letters, left-to-right
/// when it is only Latin, the app's own otherwise.
TextDirection? directionOfText(String text) {
  if (isArabicText(text)) {
    return TextDirection.rtl;
  }
  return RegExp('[A-Za-z]').hasMatch(text) ? TextDirection.ltr : null;
}

class _Token {
  _Token(this.text, {this.tap});

  final String text;
  final TapGestureRecognizer? tap;

  bool get isLink => tap != null;
}

final RegExp _linkPattern = RegExp(r'(#[\p{L}\p{N}_]+)|(@[A-Za-z0-9_.]+)', unicode: true);

/// Post text with #hashtags and @mentions as links.
class RichPostText extends StatefulWidget {
  const RichPostText(this.text, {super.key, this.maxLines, this.style});

  final String text;
  final int? maxLines;
  final TextStyle? style;

  @override
  State<RichPostText> createState() => _RichPostTextState();
}

class _RichPostTextState extends State<RichPostText> {
  final List<_Token> _tokens = <_Token>[];

  @override
  void initState() {
    super.initState();
    _parse();
  }

  @override
  void didUpdateWidget(RichPostText old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) {
      _parse();
    }
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  void _clear() {
    for (final _Token t in _tokens) {
      t.tap?.dispose();
    }
    _tokens.clear();
  }

  void _parse() {
    _clear();
    int cursor = 0;
    for (final Match m in _linkPattern.allMatches(widget.text)) {
      if (m.start > cursor) {
        _tokens.add(_Token(widget.text.substring(cursor, m.start)));
      }
      final String link = m.group(0)!;
      _tokens.add(
        _Token(
          link,
          tap: TapGestureRecognizer()
            ..onTap = () {
              if (!mounted) {
                return;
              }
              if (link.startsWith('#')) {
                openHashtag(context, link);
              } else {
                openMention(context, link);
              }
            },
        ),
      );
      cursor = m.end;
    }
    if (cursor < widget.text.length) {
      _tokens.add(_Token(widget.text.substring(cursor)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final TextStyle base = (widget.style ?? context.tBody).copyWith(height: 1.55);
    return Text.rich(
      TextSpan(
        style: base,
        children: <InlineSpan>[
          for (final _Token t in _tokens)
            TextSpan(
              text: t.text,
              recognizer: t.tap,
              style: t.isLink ? base.copyWith(color: p.primaryInk, fontWeight: FontWeight.w600) : null,
            ),
        ],
      ),
      textDirection: directionOfText(widget.text),
      maxLines: widget.maxLines,
      overflow: widget.maxLines == null ? TextOverflow.clip : TextOverflow.ellipsis,
    );
  }
}

/// An icon with a count under a post: like, comment, share, save. The icon
/// pops when it turns on.
class PostActionButton extends StatefulWidget {
  const PostActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.activeIcon,
    this.active = false,
    this.activeColor,
    this.count,
  });

  final IconData icon;
  final IconData? activeIcon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final Color? activeColor;
  final int? count;

  @override
  State<PostActionButton> createState() => _PostActionButtonState();
}

class _PostActionButtonState extends State<PostActionButton> with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  );
  late final Animation<double> _scale = TweenSequence<double>(<TweenSequenceItem<double>>[
    TweenSequenceItem<double>(
      tween: Tween<double>(begin: 1, end: 1.4).chain(CurveTween(curve: Curves.easeOut)),
      weight: 40,
    ),
    TweenSequenceItem<double>(
      tween: Tween<double>(begin: 1.4, end: 1).chain(CurveTween(curve: Curves.easeIn)),
      weight: 60,
    ),
  ]).animate(_pop);

  @override
  void didUpdateWidget(PostActionButton old) {
    super.didUpdateWidget(old);
    if (!old.active && widget.active) {
      _pop.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return UiPressable(
      onTap: widget.onTap,
      semanticLabel: widget.count == null ? widget.label : '${widget.label}, ${widget.count}',
      selected: widget.active,
      builder: (BuildContext context, Set<WidgetState> states) {
        final bool hot = states.contains(WidgetState.hovered);
        final bool focused = states.contains(WidgetState.focused);
        final Color ink = widget.active
            ? (widget.activeColor ?? p.primaryInk)
            : (hot ? p.foreground : p.mutedForeground);
        return Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: UiRadius.rLg,
            color: hot ? p.accent : UiPalette.transparent,
            boxShadow: focused ? p.focusRing() : const <BoxShadow>[],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ScaleTransition(
                scale: _scale,
                child: Icon(
                  widget.active ? (widget.activeIcon ?? widget.icon) : widget.icon,
                  size: 23,
                  color: ink,
                ),
              ),
              if (widget.count != null) ...<Widget>[
                const SizedBox(width: 6),
                Text(
                  compactCount(widget.count!),
                  style: context.tLabel.copyWith(color: ink, fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text, this.onTap});

  final IconData icon;
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final Widget row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 18, color: p.mutedForeground),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: onTap == null
                  ? context.tBody
                  : context.tBody.copyWith(color: p.primaryInk, fontWeight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
    return onTap == null ? row : UiPressable(onTap: onTap, semanticLabel: text, builder: (_, _) => row);
  }
}

/// "Player wanted": what the squad needs, when and where, and a way in.
class RecruitCard extends StatelessWidget {
  const RecruitCard({super.key, required this.post});

  final Post post;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final RecruitInfo r = post.recruit!;
    return Watch(
      on: <Listenable>[app.social, app.directory],
      builder: (BuildContext context) {
        final Venue? venue = app.directory.venue(r.venueId);
        final JoinState state = r.mine;
        final bool mine = post.authorId == app.auth.myId;
        final bool full = r.left <= 0;
        final bool past = r.when.isBefore(clockNow());
        final String venueName = venue == null
            ? context.t('ملعب', 'Pitch')
            : '${context.bi(venue.name)} · ${context.bi(venue.district)}';

        Widget action;
        if (mine) {
          action = Text(
            context.t(
              'هذا منشورك. طلبات اللاعبين تصلك في الإشعارات لتقبلها أو ترفضها.',
              'This is your post. Requests arrive in your notifications to accept or decline.',
            ),
            style: context.tMutedSm,
          );
        } else if (state == JoinState.accepted) {
          action = UiAlert(
            variant: UiAlertVariant.success,
            icon: Icons.check_circle_outline_rounded,
            title: context.t('تم قبولك في المباراة', 'You are in the match'),
            description: context.t('ستجد التفاصيل في الإشعارات.', 'Details are in your notifications.'),
          );
        } else if (state == JoinState.pending) {
          action = UiButton(
            label: context.t('بانتظار الرد · إلغاء الطلب', 'Waiting · cancel request'),
            icon: Icons.hourglass_top_rounded,
            variant: UiButtonVariant.outline,
            expand: true,
            onPressed: () async {
              final Outcome<void> r = await app.social.toggleJoin(post.id);
              if (context.mounted) {
                showFailure(context, r);
              }
            },
          );
        } else if (state == JoinState.declined) {
          action = UiAlert(
            icon: Icons.info_outline_rounded,
            title: context.t('اختار صاحب المنشور لاعباً آخر', 'They chose another player'),
          );
        } else {
          action = UiButton(
            label: past
                ? context.t('انتهى الموعد', 'Already played')
                : (full
                      ? context.t('اكتمل العدد', 'Squad is full')
                      : context.t('أطلب الانضمام', 'Ask to join')),
            icon: Icons.sports_soccer_rounded,
            variant: UiButtonVariant.gradient,
            expand: true,
            onPressed: full || past
                ? null
                : () async {
                    if (!requireAccount(context)) {
                      return;
                    }
                    final Outcome<void> r = await app.social.toggleJoin(post.id);
                    if (!context.mounted || showFailure(context, r)) {
                      return;
                    }
                    UiToast.success(
                      context.t('أُرسل طلبك', 'Request sent'),
                      description: context.t('سنخبرك عند قبوله.', 'We will tell you when it is accepted.'),
                    );
                  },
          );
        }

        return Container(
          margin: const EdgeInsets.fromLTRB(14, 12, 14, 0),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: p.subtle,
            borderRadius: UiRadius.rXl,
            border: Border.all(color: p.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  UiBadge(
                    context.t('لاعب مطلوب', 'Player wanted'),
                    variant: UiBadgeVariant.brand,
                    icon: Icons.person_add_alt_1_rounded,
                  ),
                  const Spacer(),
                  Text(
                    full
                        ? context.t('اكتمل', 'Full')
                        : context.t('متبقي ${r.left} من ${r.spots}', '${r.left} of ${r.spots} left'),
                    style: context.tLabel,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _InfoLine(
                icon: Icons.shield_outlined,
                text: '${context.bi(r.position.label)} · ${r.position.code}',
              ),
              _InfoLine(icon: Icons.event_outlined, text: context.fmtWhen(r.when)),
              _InfoLine(
                icon: Icons.place_outlined,
                text: venueName,
                onTap: venue == null ? null : () => openVenue(context, venue.id),
              ),
              _InfoLine(
                icon: Icons.payments_outlined,
                text: context.t(
                  '${context.fmtMoney(r.pricePerPlayer)} للاعب',
                  '${context.fmtMoney(r.pricePerPlayer)} per player',
                ),
              ),
              const SizedBox(height: 10),
              UiProgress(value: r.spots == 0 ? 0 : r.joined / r.spots, gradient: true),
              const SizedBox(height: 12),
              action,
            ],
          ),
        );
      },
    );
  }
}

/// The final score of a match, with both teams and its best player.
class ResultCard extends StatelessWidget {
  const ResultCard({super.key, required this.post});

  final Post post;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final MatchResultInfo r = post.result!;
    return Watch(
      on: <Listenable>[app.teams, app.directory],
      builder: (BuildContext context) {
        final UserProfile? mvp = r.mvpId == null ? null : app.directory.find(r.mvpId!);
        final Venue? venue = r.venueId == null ? null : app.directory.venue(r.venueId!);
        return Container(
          margin: const EdgeInsets.fromLTRB(14, 12, 14, 0),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: p.subtle,
            borderRadius: UiRadius.rXl,
            border: Border.all(color: p.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  UiBadge(
                    context.t('نتيجة مباراة', 'Full time'),
                    variant: UiBadgeVariant.secondary,
                    icon: Icons.flag_rounded,
                  ),
                  const Spacer(),
                  if (venue != null)
                    Flexible(
                      child: Text(
                        context.bi(venue.name),
                        style: context.tMutedSm,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _Side(name: r.teamA, won: r.scoreA > r.scoreB),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      context.score(r.scoreA, r.scoreB),
                      style: context.tHero.copyWith(fontWeight: FontWeight.w900),
                    ),
                  ),
                  Expanded(
                    child: _Side(name: r.teamB, won: r.scoreB > r.scoreA),
                  ),
                ],
              ),
              if (mvp != null) ...<Widget>[
                const SizedBox(height: 14),
                UiPressable(
                  onTap: () => openProfile(context, mvp.id),
                  semanticLabel: mvp.displayName(arabic: context.isArabic),
                  builder: (BuildContext context, Set<WidgetState> s) => Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: p.card,
                      borderRadius: UiRadius.rLg,
                      border: Border.all(color: p.border),
                    ),
                    child: Row(
                      children: <Widget>[
                        UiAvatar(
                          name: mvp.displayName(arabic: context.isArabic),
                          photo: mvp.photo,
                          seed: mvp.id,
                          size: 28,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            context.t(
                              'نجم المباراة: ${mvp.displayName(arabic: true)}',
                              'Player of the match: ${mvp.displayName(arabic: false)}',
                            ),
                            style: context.tLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const Icon(Icons.star_rounded, size: 18, color: Color(0xFFFCAF45)),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Side extends StatelessWidget {
  const _Side({required this.name, required this.won});

  /// As it was written. A team in the app with this name lends its crest.
  final String name;
  final bool won;

  @override
  Widget build(BuildContext context) {
    final Team? t = context.app.teams.teams
        .where((Team t) => t.name.ar == name || t.name.en == name)
        .firstOrNull;
    final String mark = t == null || t.shortName.isEmpty ? name.trim() : t.shortName;
    final Widget crest = TeamCrest(
      initial: mark.isEmpty ? '?' : String.fromCharCode(mark.runes.first),
      color: t == null ? context.ui.mutedForeground : Color(t.colorValue),
      photo: t?.crest?.thumb,
      size: 46,
    );
    return UiPressable(
      onTap: t == null ? null : () => openTeam(context, t.id),
      semanticLabel: name,
      builder: (BuildContext context, Set<WidgetState> s) => Column(
        children: <Widget>[
          crest,
          const SizedBox(height: 6),
          Text(
            t == null ? name : context.bi(t.name),
            style: context.tLabel.copyWith(fontWeight: won ? FontWeight.w800 : FontWeight.w600),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

String _pollLeft(BuildContext context, Duration d) {
  if (d.inDays >= 1) {
    final int n = d.inDays;
    return context.isArabic
        ? (n == 1 ? 'يتبقى يوم' : (n == 2 ? 'يتبقى يومان' : (n <= 10 ? 'يتبقى $n أيام' : 'يتبقى $n يوماً')))
        : 'Ends in ${n}d';
  }
  if (d.inHours >= 1) {
    return context.isArabic ? 'يتبقى ${d.inHours} س' : 'Ends in ${d.inHours}h';
  }
  final int m = d.inMinutes < 1 ? 1 : d.inMinutes;
  return context.isArabic ? 'يتبقى $m د' : 'Ends in ${m}m';
}

/// A poll: tap an option to vote once, then see the split.
class PollCard extends StatelessWidget {
  const PollCard({super.key, required this.post});

  final Post post;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.social],
      builder: (BuildContext context) {
        final UiPalette p = context.ui;
        final String? voted = post.votedOption;
        final bool open = post.pollOpen;
        final bool results = voted != null || !open;
        final int total = post.pollVotes;
        return Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final PollOption o in post.options)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: results
                      ? _ResultBar(
                          text: o.text,
                          percent: total == 0 ? 0 : o.votes * 100 / total,
                          chosen: voted == o.id,
                        )
                      : UiPressable(
                          onTap: () {
                            if (!requireAccount(context)) {
                              return;
                            }
                            app.social.vote(post.id, o.id);
                          },
                          semanticLabel: o.text,
                          builder: (BuildContext context, Set<WidgetState> s) {
                            final bool hot = s.contains(WidgetState.hovered);
                            return Container(
                              height: 46,
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              alignment: AlignmentDirectional.centerStart,
                              decoration: BoxDecoration(
                                color: hot ? p.accent : UiPalette.transparent,
                                borderRadius: UiRadius.rLg,
                                border: Border.all(color: p.input),
                              ),
                              child: Text(
                                o.text,
                                style: context.tLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          },
                        ),
                ),
              Text(
                [
                  context.countOf(total, ar: ('صوت واحد', 'صوتان', 'أصوات', 'صوتاً'), en: ('vote', 'votes')),
                  open
                      ? _pollLeft(context, post.pollEndsAt!.difference(clockNow()))
                      : context.t('انتهى التصويت', 'Poll closed'),
                ].join(' · '),
                style: context.tMutedSm,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ResultBar extends StatelessWidget {
  const _ResultBar({required this.text, required this.percent, required this.chosen});

  final String text;
  final double percent;
  final bool chosen;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final int shown = percent.round();
    return ClipRRect(
      borderRadius: UiRadius.rLg,
      child: Container(
        height: 46,
        decoration: BoxDecoration(
          borderRadius: UiRadius.rLg,
          border: Border.all(color: chosen ? p.primaryInk : p.border),
        ),
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: FractionallySizedBox(
                widthFactor: (percent / 100).clamp(0.0, 1.0),
                alignment: AlignmentDirectional.centerStart,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: p.primaryInk.withValues(alpha: chosen ? 0.28 : 0.14)),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: <Widget>[
                  if (chosen) ...<Widget>[
                    Icon(Icons.check_circle_rounded, size: 18, color: p.primaryInk),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(text, style: context.tLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text('$shown%', style: context.tLabel),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Colors used by action buttons that are on.
extension PostColors on BuildContext {
  Color get likeColor => appColors.like;
}
