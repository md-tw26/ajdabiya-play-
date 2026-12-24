import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/home/post_widgets.dart';
import 'package:ajdabiya_play/shared/widgets/follow_button.dart';
import 'package:ajdabiya_play/state/social_controller.dart' show TrendingTag;

String _postsLabel(BuildContext context, int n) =>
    context.countOf(n, ar: ('منشور واحد', 'منشوران', 'منشورات', 'منشوراً'), en: ('post', 'posts'));

/// The hashtags people are using this month, most used first.
class TrendingCard extends StatelessWidget {
  const TrendingCard({super.key, this.limit = 6, this.title});

  final int limit;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    return Watch(
      on: <Listenable>[app.social],
      builder: (BuildContext context) {
        final List<TrendingTag> tags = app.social.trending(limit: limit);
        if (tags.isEmpty) {
          return const SizedBox.shrink();
        }
        return UiCard(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Row(
                  children: <Widget>[
                    Icon(Icons.trending_up_rounded, size: 20, color: p.primaryInk),
                    const SizedBox(width: 8),
                    Text(title ?? context.t('الأكثر تداولاً', 'Trending'), style: context.tTitle),
                  ],
                ),
              ),
              for (final TrendingTag t in tags)
                UiPressable(
                  onTap: () => openHashtag(context, t.tag),
                  semanticLabel: t.tag,
                  builder: (BuildContext context, Set<WidgetState> s) => Container(
                    color: s.contains(WidgetState.hovered) ? p.accent : null,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                t.tag,
                                style: context.tLabel.copyWith(fontWeight: FontWeight.w700),
                                textDirection: directionOfText(t.tag),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(_postsLabel(context, t.posts), style: context.tMutedSm),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, color: p.mutedForeground),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

String _subtitle(BuildContext context, UserProfile u) =>
    '${context.bi(u.position.label)} · ${context.bi(u.level.label)}';

/// "Who to follow": a short vertical list, for the side column.
class SuggestionsCard extends StatelessWidget {
  const SuggestionsCard({super.key, this.limit = 4});

  final int limit;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    return Watch(
      on: <Listenable>[app.social, app.directory, app.auth],
      builder: (BuildContext context) {
        final List<UserProfile> people = app.social.suggestedPlayers(limit: limit);
        if (people.isEmpty) {
          return const SizedBox.shrink();
        }
        return UiCard(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Row(
                  children: <Widget>[
                    Icon(Icons.group_add_outlined, size: 20, color: p.primaryInk),
                    const SizedBox(width: 8),
                    Text(context.t('لاعبون قد تعرفهم', 'Players you may know'), style: context.tTitle),
                  ],
                ),
              ),
              for (final UserProfile u in people)
                UiPressable(
                  onTap: () => openProfile(context, u.id),
                  semanticLabel: u.displayName(arabic: context.isArabic),
                  builder: (BuildContext context, Set<WidgetState> s) => Container(
                    color: s.contains(WidgetState.hovered) ? p.accent : null,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      children: <Widget>[
                        UiAvatar(
                          name: u.displayName(arabic: context.isArabic),
                          photo: u.photo,
                          seed: u.id,
                          size: 42,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              _NameLine(user: u),
                              Text(
                                _subtitle(context, u),
                                style: context.tMutedSm,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        FollowButton(userId: u.id),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// A player's name with the verified tick.
class _NameLine extends StatelessWidget {
  const _NameLine({required this.user, this.center = false});

  final UserProfile user;
  final bool center;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: center ? MainAxisAlignment.center : MainAxisAlignment.start,
      children: <Widget>[
        Flexible(
          child: Text(
            user.displayName(arabic: context.isArabic),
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
    );
  }
}

/// A row of player cards in the middle of the feed.
class SuggestionsStrip extends StatelessWidget {
  const SuggestionsStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    return Watch(
      on: <Listenable>[app.social, app.directory, app.auth],
      builder: (BuildContext context) {
        final List<UserProfile> people = app.social.suggestedPlayers(limit: 8);
        if (people.isEmpty) {
          return const SizedBox.shrink();
        }
        return Container(
          decoration: BoxDecoration(
            color: p.subtle,
            border: Border(
              top: BorderSide(color: p.border),
              bottom: BorderSide(color: p.border),
            ),
          ),
          padding: const EdgeInsets.only(top: 14, bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(context.t('لاعبون قد تعرفهم', 'Players you may know'), style: context.tTitle),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 184,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: people.length,
                  separatorBuilder: (BuildContext context, int i) => const SizedBox(width: 10),
                  itemBuilder: (BuildContext context, int i) => _PlayerTile(user: people[i]),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PlayerTile extends StatelessWidget {
  const _PlayerTile({required this.user});

  final UserProfile user;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return UiPressable(
      onTap: () => openProfile(context, user.id),
      semanticLabel: user.displayName(arabic: context.isArabic),
      builder: (BuildContext context, Set<WidgetState> s) => Container(
        width: 150,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: s.contains(WidgetState.hovered) ? p.accent : p.card,
          borderRadius: UiRadius.rXl,
          border: Border.all(color: p.border),
        ),
        child: Column(
          children: <Widget>[
            UiAvatar(
              name: user.displayName(arabic: context.isArabic),
              photo: user.photo,
              seed: user.id,
              size: 56,
            ),
            const SizedBox(height: 8),
            _NameLine(user: user, center: true),
            const SizedBox(height: 2),
            Text(
              context.bi(user.position.label),
              style: context.tMutedSm,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const Spacer(),
            FollowButton(userId: user.id, expand: true),
          ],
        ),
      ),
    );
  }
}
