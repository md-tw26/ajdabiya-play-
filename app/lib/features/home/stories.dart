import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/theme/widgets/brand_gradient.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/social_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/home/add_story_sheet.dart';
import 'package:ajdabiya_play/features/home/story_viewer.dart';
import 'package:ajdabiya_play/shared/widgets/brand_bits.dart' show PlayingPill;

/// The row of stories at the top of the feed: yours first, then the people
/// you have not watched yet, then the rest.
class StoriesBar extends StatelessWidget {
  const StoriesBar({super.key});

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.social, app.directory, app.auth],
      builder: (BuildContext context) {
        final bool guest = app.auth.isGuest;
        final String me = app.auth.myId;
        final List<StoryGroup> groups = app.social.storyGroups;
        final StoryGroup? mine = guest ? null : groups.where((StoryGroup g) => g.userId == me).firstOrNull;
        final List<StoryGroup> others = groups.where((StoryGroup g) => g.userId != me).toList();
        if (guest && others.isEmpty) {
          return const SizedBox.shrink();
        }
        // The viewer walks through this list, in this order.
        final List<String> ids = <String>[if (mine != null) me, for (final StoryGroup g in others) g.userId];
        final TextStyle name = context.tMutedSm;
        final double line = MediaQuery.textScalerOf(context).scale(name.fontSize! * (name.height ?? 1.5));
        return SizedBox(
          // Padding, ring, the gap under a "live" pill, and one line of text.
          height: 20 + _StoryTile._ring + 14 + line.ceilToDouble(),
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            children: <Widget>[
              if (!guest)
                _StoryTile(
                  userId: me,
                  name: context.t('قصتك', 'Your story'),
                  seen: mine == null || app.social.hasSeen(me),
                  noRing: mine == null,
                  plus: true,
                  onTap: () => mine == null ? showAddStorySheet(context) : openStories(context, ids, 0),
                  onPlus: () => showAddStorySheet(context),
                ),
              for (final StoryGroup g in others)
                _StoryTile(
                  userId: g.userId,
                  name: _firstName(context, app.directory.user(g.userId)),
                  seen: app.social.hasSeen(g.userId),
                  live: g.live,
                  onTap: () => openStories(context, ids, ids.indexOf(g.userId)),
                ),
            ],
          ),
        );
      },
    );
  }
}

String _firstName(BuildContext context, UserProfile u) {
  final String full = u.displayName(arabic: context.isArabic).trim();
  final int space = full.indexOf(' ');
  return space <= 0 ? full : full.substring(0, space);
}

class _StoryTile extends StatelessWidget {
  const _StoryTile({
    required this.userId,
    required this.name,
    required this.seen,
    required this.onTap,
    this.live = false,
    this.noRing = false,
    this.plus = false,
    this.onPlus,
  });

  final String userId;
  final String name;
  final bool seen;
  final bool live;

  /// Your own tile before you have posted: an avatar with no ring.
  final bool noRing;
  final bool plus;
  final VoidCallback onTap;
  final VoidCallback? onPlus;

  static const double _ring = 68;
  static const double _avatar = 57;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final UserProfile user = app.directory.user(userId);
    final Widget avatar = UiAvatar(
      name: user.displayName(arabic: context.isArabic),
      photo: user.photo,
      seed: user.id,
      size: _avatar,
    );
    return SizedBox(
      width: 78,
      child: UiPressable(
        onTap: onTap,
        semanticLabel: name,
        builder: (BuildContext context, Set<WidgetState> states) => Column(
          children: <Widget>[
            Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.bottomCenter,
              children: <Widget>[
                if (noRing)
                  SizedBox(
                    width: _ring,
                    height: _ring,
                    child: Center(child: avatar),
                  )
                else
                  StoryRing(seen: seen, live: live, size: _ring, child: avatar),
                if (live) Positioned(bottom: -9, child: PlayingPill(ringColor: p.background)),
                if (plus)
                  PositionedDirectional(
                    bottom: -4,
                    end: -2,
                    child: UiPressable(
                      onTap: onPlus,
                      semanticLabel: context.t('إضافة قصة', 'Add story'),
                      builder: (BuildContext context, Set<WidgetState> s) => Padding(
                        padding: const EdgeInsets.all(6),
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: p.primary,
                            border: Border.all(color: p.background, width: 2),
                          ),
                          child: Icon(Icons.add_rounded, size: 16, color: p.primaryForeground),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(height: live ? 14 : 7),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: context.tMutedSm.copyWith(
                color: seen ? p.mutedForeground : p.foreground,
                fontWeight: seen ? FontWeight.w500 : FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
