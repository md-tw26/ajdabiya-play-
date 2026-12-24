import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/text_utils.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/social_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/home/post_widgets.dart';
import 'package:ajdabiya_play/shared/venue_text.dart';
import 'package:ajdabiya_play/shared/widgets/follow_button.dart';
import 'package:ajdabiya_play/shared/widgets/media_view.dart';
import 'package:ajdabiya_play/shared/widgets/team_crest.dart';
import 'package:ajdabiya_play/state/social_controller.dart' show TrendingTag;

/// A tappable row with a hover background, the base of every result tile.
class _Row extends StatelessWidget {
  const _Row({required this.onTap, required this.label, required this.child});

  final VoidCallback onTap;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return UiPressable(
      onTap: onTap,
      semanticLabel: label,
      builder: (BuildContext context, Set<WidgetState> s) => Container(
        color: s.contains(WidgetState.hovered) || s.contains(WidgetState.pressed) ? p.accent : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: child,
      ),
    );
  }
}

String _teamInitial(Team t) => t.shortName.isEmpty ? '?' : String.fromCharCode(t.shortName.runes.first);

// ----------------------------------------------------------------- player ----

class PlayerTile extends StatelessWidget {
  const PlayerTile({super.key, required this.user, this.onOpen});

  final UserProfile user;

  /// Called when the row is tapped, before the profile opens.
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final Team? team = app.teams.byId(user.teamId);
    final String name = user.displayName(arabic: context.isArabic);
    return _Row(
      label: name,
      onTap: () {
        onOpen?.call();
        openProfile(context, user.id);
      },
      child: Row(
        children: <Widget>[
          UiAvatar(
            name: user.displayName(arabic: context.isArabic),
            photo: user.photo,
            seed: user.id,
            size: 48,
            online: app.chat.isOnline(user.id),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        name,
                        style: context.tLabel.copyWith(fontWeight: FontWeight.w700),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (user.verified) ...<Widget>[
                      const SizedBox(width: 4),
                      Icon(Icons.verified_rounded, size: 15, color: context.appColors.verified),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${ltr('@${user.username}')} · ${context.bi(user.position.label)}',
                  style: context.tMutedSm,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (user.lookingForTeam || team != null) ...<Widget>[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: <Widget>[
                      if (user.lookingForTeam)
                        UiBadge(
                          context.t('يبحث عن فريق', 'Looking for a team'),
                          variant: UiBadgeVariant.success,
                          dense: true,
                        ),
                      if (team != null)
                        UiBadge(context.bi(team.name), variant: UiBadgeVariant.outline, dense: true),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (user.id != app.auth.myId)
            FollowButton(userId: user.id)
          else
            Text(context.t('أنت', 'You'), style: context.tMutedSm.copyWith(color: p.mutedForeground)),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------- team ----

class TeamTile extends StatelessWidget {
  const TeamTile({super.key, required this.team, this.onOpen});

  final Team team;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final String name = context.bi(team.name);
    return _Row(
      label: name,
      onTap: () {
        onOpen?.call();
        openTeam(context, team.id);
      },
      child: Row(
        children: <Widget>[
          TeamCrest(
            initial: _teamInitial(team),
            color: Color(team.colorValue),
            photo: team.crest?.thumb,
            size: 48,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  name,
                  style: context.tLabel.copyWith(fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${context.bi(team.city)} · ${context.countOf(team.members.length, ar: ('لاعب', 'لاعبان', 'لاعبين', 'لاعباً'), en: ('player', 'players'))}',
                  style: context.tMutedSm,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: <Widget>[
                    UiBadge(
                      ltr('${team.wins}-${team.draws}-${team.losses}'),
                      variant: UiBadgeVariant.secondary,
                      dense: true,
                    ),
                    if (team.recruiting)
                      UiBadge(
                        context.t('يستقبل لاعبين', 'Recruiting'),
                        variant: UiBadgeVariant.success,
                        dense: true,
                      ),
                  ],
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: context.ui.mutedForeground),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ venue ----

class VenueTile extends StatelessWidget {
  const VenueTile({super.key, required this.venue, this.onOpen});

  final Venue venue;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final String name = context.bi(venue.name);
    return _Row(
      label: name,
      onTap: () {
        onOpen?.call();
        openVenue(context, venue.id);
      },
      child: Row(
        children: <Widget>[
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              borderRadius: UiRadius.rLg,
              border: Border.all(color: p.border),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(UiRadius.lg - 1),
              child: PitchPicture(venue),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  name,
                  style: context.tLabel.copyWith(fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${context.bi(venue.district)} · ${venue.type.code} · ${context.bi(venue.surface.label)}',
                  style: context.tMutedSm,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    Icon(Icons.star_rounded, size: 16, color: context.appColors.rating),
                    const SizedBox(width: 3),
                    Text(venue.rating.toStringAsFixed(1), style: context.tLabel),
                    if (venue.onMap) ...<Widget>[
                      const SizedBox(width: 10),
                      Icon(Icons.place_outlined, size: 15, color: p.mutedForeground),
                      const SizedBox(width: 2),
                      Flexible(
                        child: Text(
                          distanceText(context, venue),
                          style: context.tMutedSm,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                context.fmtMoney(venue.pricePerHour),
                style: context.tLabel.copyWith(fontWeight: FontWeight.w800),
              ),
              Text(context.t('للساعة', 'per hour'), style: context.tMutedSm),
            ],
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------- post ----

IconData postKindIcon(PostKind k) => switch (k) {
  PostKind.text => Icons.notes_rounded,
  PostKind.image => Icons.image_outlined,
  PostKind.recruit => Icons.person_add_alt_1_outlined,
  PostKind.result => Icons.scoreboard_outlined,
  PostKind.poll => Icons.poll_outlined,
  PostKind.highlight => Icons.play_circle_outline_rounded,
};

class PostTile extends StatelessWidget {
  const PostTile({super.key, required this.post, this.onOpen});

  final Post post;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final UserProfile author = app.directory.user(post.authorId);
    final String name = author.displayName(arabic: context.isArabic);
    final String text = post.text.trim().isEmpty
        ? switch (post.kind) {
            PostKind.recruit => context.t('لاعب مطلوب', 'Player wanted'),
            PostKind.result => context.t('نتيجة مباراة', 'Match result'),
            PostKind.poll => context.t('استطلاع', 'Poll'),
            PostKind.highlight => context.t('مقطع', 'Clip'),
            _ => context.t('منشور', 'Post'),
          }
        : post.text.trim();
    return _Row(
      label: name,
      onTap: () {
        onOpen?.call();
        openPost(context, post.id);
      },
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          UiAvatar(
            name: author.displayName(arabic: context.isArabic),
            photo: author.photo,
            seed: author.id,
            size: 40,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        name,
                        style: context.tLabel.copyWith(fontWeight: FontWeight.w700),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(context.fmtAgo(post.createdAt), style: context.tMutedSm),
                  ],
                ),
                const SizedBox(height: 3),
                RichPostText(text, maxLines: 2, style: context.tBody),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    Icon(postKindIcon(post.kind), size: 15, color: p.mutedForeground),
                    const SizedBox(width: 4),
                    Icon(Icons.favorite_border_rounded, size: 15, color: p.mutedForeground),
                    const SizedBox(width: 3),
                    Text(compactCount(post.likes), style: context.tMutedSm),
                    const SizedBox(width: 10),
                    Icon(Icons.mode_comment_outlined, size: 15, color: p.mutedForeground),
                    const SizedBox(width: 3),
                    Text(compactCount(post.comments), style: context.tMutedSm),
                  ],
                ),
              ],
            ),
          ),
          if (post.hasMedia) ...<Widget>[
            const SizedBox(width: 12),
            ClipRRect(
              borderRadius: UiRadius.rLg,
              child: SizedBox(
                width: 64,
                height: 64,
                child: MediaPicture(file: post.media, art: post.mediaVariant, small: true),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ------------------------------------------------------------- tournament ----

class TournamentTile extends StatelessWidget {
  const TournamentTile({super.key, required this.tournament, this.onOpen});

  final Tournament tournament;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final Tournament t = tournament;
    final String name = context.bi(t.name);
    final (String, UiBadgeVariant) status = switch (t.status) {
      TournamentStatus.registration when t.registrationOpen => (
        context.t('التسجيل مفتوح', 'Registration open'),
        UiBadgeVariant.success,
      ),
      TournamentStatus.registration => (context.t('اكتمل العدد', 'Full'), UiBadgeVariant.warning),
      TournamentStatus.ongoing => (context.t('جارية', 'Live'), UiBadgeVariant.info),
      TournamentStatus.finished => (context.t('انتهت', 'Finished'), UiBadgeVariant.secondary),
      TournamentStatus.cancelled => (context.t('أُلغيت', 'Called off'), UiBadgeVariant.destructive),
    };
    return _Row(
      label: name,
      onTap: () {
        onOpen?.call();
        openTournament(context, t.id);
      },
      child: Row(
        children: <Widget>[
          UiIconBox(Icons.emoji_events_outlined, size: 48, color: context.appColors.energy),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  name,
                  style: context.tLabel.copyWith(fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${context.fmtDayMonth(t.start)} – ${context.fmtDayMonth(t.end)} · ${t.teamIds.length}/${t.maxTeams}',
                  style: context.tMutedSm,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: <Widget>[
                    UiBadge(status.$1, variant: status.$2, dense: true),
                    UiBadge(
                      t.fee == 0
                          ? context.t('مجاني', 'Free entry')
                          : context.t('رسوم ${context.fmtMoney(t.fee)}', 'Entry ${context.fmtMoney(t.fee)}'),
                      variant: UiBadgeVariant.outline,
                      dense: true,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: context.ui.mutedForeground),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------------- tag ----

class TagTile extends StatelessWidget {
  const TagTile({super.key, required this.tag, this.onOpen});

  final TrendingTag tag;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    return _Row(
      label: tag.tag,
      onTap: () {
        onOpen?.call();
        openHashtag(context, tag.tag);
      },
      child: Row(
        children: <Widget>[
          const UiIconBox(Icons.tag_rounded, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  tag.tag,
                  style: context.tLabel.copyWith(fontWeight: FontWeight.w700),
                  textDirection: directionOfText(tag.tag),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  context.countOf(
                    tag.posts,
                    ar: ('منشور واحد', 'منشوران', 'منشورات', 'منشوراً'),
                    en: ('post', 'posts'),
                  ),
                  style: context.tMutedSm,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
