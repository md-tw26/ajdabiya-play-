import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/social_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/explore/media_grid.dart';
import 'package:ajdabiya_play/features/home/composer_screen.dart';
import 'package:ajdabiya_play/features/home/home_screen.dart' show FeedSkeleton;
import 'package:ajdabiya_play/features/home/post_list.dart';
import 'package:ajdabiya_play/features/profile/guest_profile.dart';
import 'package:ajdabiya_play/features/profile/own_profile_widgets.dart';
import 'package:ajdabiya_play/features/profile/player_tab.dart';
import 'package:ajdabiya_play/features/profile/profile_header.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/shared/widgets/notification_bell.dart';
import 'package:ajdabiya_play/state/app_core.dart' show Paged;
import 'package:ajdabiya_play/state/social_controller.dart' show SocialController;

enum _Tab { posts, media, player, saved }

/// A player's profile. With no [userId] it is the signed-in person's own Me
/// tab, with the shortcuts and the profile checklist; for anyone else it is
/// a screen with follow, message and report.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.userId});

  /// Null for the signed-in person's own tab.
  final String? userId;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  _Tab _tab = _Tab.posts;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final bool own = widget.userId == null || widget.userId == app.auth.myId;
    if (own && !app.auth.isSignedIn) {
      return const GuestProfile();
    }
    final String id = own ? app.auth.myId : widget.userId!;
    Widget page(Widget body) => Scaffold(
      appBar: UiAppBar(title: context.t('الملف الشخصي', 'Profile')),
      body: body,
    );
    return RemoteItem<UserProfile>(
      on: <Listenable>[app.auth, app.directory, app.social, app.teams],
      find: () => app.directory.find(id),
      load: () => app.social.loadPerson(id),
      skeleton: page(const _ProfileSkeleton()),
      gone: (BuildContext context) => page(const _NoSuchPlayer()),
      builder: (BuildContext context, UserProfile user) => user.gone
          ? page(const _NoSuchPlayer())
          : Scaffold(appBar: _appBar(context, user, own), body: _body(context, user, own)),
    );
  }

  PreferredSizeWidget _appBar(BuildContext context, UserProfile user, bool own) {
    final String handle = '@${user.username}';
    return UiAppBar(
      automaticallyImplyLeading: !own,
      titleWidget: Text(
        user.username.isEmpty ? context.t('حسابي', 'Me') : ltr(handle),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      actions: own
          ? <Widget>[
              const NotificationBell(),
              UiIconButton(
                icon: Icons.settings_outlined,
                tooltip: context.t('الإعدادات', 'Settings'),
                onPressed: () => openSettings(context),
              ),
            ]
          : null,
    );
  }

  Widget _body(BuildContext context, UserProfile user, bool own) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final bool blocked = !own && app.social.isBlocked(user.id);
    final List<_Tab> tabs = <_Tab>[_Tab.posts, _Tab.media, _Tab.player, if (own) _Tab.saved];
    if (!tabs.contains(_tab)) {
      _tab = _Tab.posts;
    }
    String labelOf(_Tab t) => switch (t) {
      _Tab.posts => context.t('المنشورات', 'Posts'),
      _Tab.media => context.t('الوسائط', 'Media'),
      _Tab.player => context.t('اللاعب', 'Player'),
      _Tab.saved => context.t('المحفوظات', 'Saved'),
    };
    IconData iconOf(_Tab t) => switch (t) {
      _Tab.posts => Icons.article_outlined,
      _Tab.media => Icons.photo_library_outlined,
      _Tab.player => Icons.sports_soccer_rounded,
      _Tab.saved => Icons.bookmark_border_rounded,
    };

    Future<void> refresh() => Future.wait(<Future<void>>[
      app.social.loadPerson(user.id),
      app.social.load(_tab == _Tab.saved ? app.social.savedList : app.social.by(user.id)),
    ]);

    return UiMaxWidth(
      maxWidth: 720,
      child: RefreshIndicator(
        onRefresh: refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: <Widget>[
            SliverToBoxAdapter(
              child: ProfileHeader(user: user, isMe: own),
            ),
            if (own) ...<Widget>[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: OwnShortcuts(user: user),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: CompletenessCard(user: user),
                ),
              ),
            ],
            if (blocked)
              SliverToBoxAdapter(child: _BlockedNotice(user: user))
            else ...<Widget>[
              SliverPersistentHeader(
                pinned: true,
                delegate: _PinnedBar(
                  height: 58,
                  color: p.background,
                  borderColor: p.border,
                  child: UiTabs(
                    scrollable: true,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    index: tabs.indexOf(_tab),
                    onChanged: (int i) => setState(() => _tab = tabs[i]),
                    tabs: <UiTabItem>[
                      for (final _Tab t in tabs)
                        UiTabItem(
                          label: labelOf(t),
                          icon: iconOf(t),
                          count: t == _Tab.posts && user.postsCount > 0 ? user.postsCount : null,
                        ),
                    ],
                  ),
                ),
              ),
              ..._content(context, user, own),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, UserProfile user, bool own) {
    final AppState app = context.app;
    final bool locked = !own && user.isPrivate && user.follow != FollowState.accepted;
    if (locked && _tab != _Tab.player) {
      return <Widget>[
        SliverToBoxAdapter(
          child: _Empty(
            icon: Icons.lock_outline_rounded,
            title: context.t('هذا الحساب خاص', 'This account is private'),
            description: user.follow == FollowState.pending
                ? context.t(
                    'ترى منشوراته حين يقبل طلب متابعتك.',
                    'You see the posts once your request is accepted.',
                  )
                : context.t('تابعه لترى منشوراته.', 'Follow to see the posts.'),
          ),
        ),
      ];
    }
    switch (_tab) {
      case _Tab.player:
        return <Widget>[
          SliverToBoxAdapter(
            child: PlayerTab(user: user, isMe: own),
          ),
        ];
      case _Tab.posts:
        return <Widget>[
          PostListSliver(
            list: app.social.by(user.id),
            empty: _Empty(
              icon: Icons.edit_note_rounded,
              title: own
                  ? context.t('لم تنشر شيئاً بعد', 'You have not posted yet')
                  : context.t('لا منشورات بعد', 'No posts yet'),
              description: own
                  ? context.t(
                      'شارك صورة أو رأياً أو دعوة لمباراة.',
                      'Share a photo, a thought or a match invite.',
                    )
                  : null,
              action: own
                  ? UiButton(
                      label: context.t('منشور جديد', 'New post'),
                      icon: Icons.add_rounded,
                      onPressed: () => openComposer(context),
                    )
                  : null,
            ),
          ),
        ];
      case _Tab.saved:
        return <Widget>[
          PostListSliver(
            list: app.social.savedList,
            empty: _Empty(
              icon: Icons.bookmark_border_rounded,
              title: context.t('لا محفوظات بعد', 'Nothing saved yet'),
              description: context.t(
                'اضغط على علامة الحفظ في أي منشور ليظهر هنا.',
                'Tap the bookmark on any post to keep it here.',
              ),
            ),
          ),
        ];
      case _Tab.media:
        return <Widget>[_MediaSliver(list: app.social.by(user.id))];
    }
  }
}

/// The photos and clips among someone's posts, three to a row.
class _MediaSliver extends StatelessWidget {
  const _MediaSliver({required this.list});

  final Paged<String> list;

  @override
  Widget build(BuildContext context) {
    final SocialController social = context.app.social;
    return SliverToBoxAdapter(
      child: LoadOnce(
        key: ValueKey<Paged<String>>(list),
        load: () async {
          if (!list.ready) {
            await social.load(list);
          }
        },
        child: Watch(
          on: <Listenable>[social],
          builder: (BuildContext context) {
            if (!list.ready) {
              return list.failure == null
                  ? const ListSkeleton(rows: 4, square: true)
                  : FailureView(failure: list.failure!, retry: () => social.load(list));
            }
            final List<Post> media = social.postsIn(list).where((Post p) => p.hasMedia).toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (media.isEmpty && !list.hasMore)
                  _Empty(
                    icon: Icons.photo_library_outlined,
                    title: context.t('لا صور ولا مقاطع بعد', 'No photos or clips yet'),
                  )
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(3, 3, 3, 0),
                    itemCount: media.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 3,
                      crossAxisSpacing: 3,
                    ),
                    itemBuilder: (BuildContext context, int i) =>
                        MediaCell(key: ValueKey<String>(media[i].id), post: media[i]),
                  ),
                NextPage(list: list, more: () => social.more(list)),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _NoSuchPlayer extends StatelessWidget {
  const _NoSuchPlayer();

  @override
  Widget build(BuildContext context) => UiEmpty(
    icon: Icons.person_off_outlined,
    title: context.t('اللاعب غير موجود', 'Player not found'),
    description: context.t('ربما حُذف الحساب.', 'The account may have been removed.'),
  );
}

class _ProfileSkeleton extends StatelessWidget {
  const _ProfileSkeleton();

  @override
  Widget build(BuildContext context) => const SingleChildScrollView(
    physics: NeverScrollableScrollPhysics(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        UiSkeleton(height: 112, radius: 0),
        Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              UiSkeleton(height: 88, circle: true),
              SizedBox(height: 16),
              UiSkeleton(width: 180, height: 20),
              SizedBox(height: 10),
              UiSkeleton(width: 120),
              SizedBox(height: 18),
              UiSkeleton(height: 40, radius: 10),
            ],
          ),
        ),
        FeedSkeleton(),
      ],
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.title, this.description, this.action});

  final IconData icon;
  final String title;
  final String? description;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: UiEmpty(icon: icon, title: title, description: description, action: action),
  );
}

class _BlockedNotice extends StatelessWidget {
  const _BlockedNotice({required this.user});

  final UserProfile user;

  @override
  Widget build(BuildContext context) {
    final String name = user.displayName(arabic: context.isArabic);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          UiAlert(
            icon: Icons.block_rounded,
            title: context.t('حظرت $name', 'You blocked $name'),
            description: context.t(
              'لن ترى منشوراته ولن يستطيع مراسلتك.',
              'You will not see their posts and they cannot message you.',
            ),
          ),
          const SizedBox(height: 12),
          UiButton(
            label: context.t('إلغاء الحظر', 'Unblock'),
            variant: UiButtonVariant.outline,
            onPressed: () {
              context.app.social.unblock(user.id);
              UiToast.success(context.t('أُلغي الحظر', 'Unblocked'));
            },
          ),
        ],
      ),
    );
  }
}

/// Keeps the tab bar on screen while the posts scroll underneath it.
class _PinnedBar extends SliverPersistentHeaderDelegate {
  _PinnedBar({required this.height, required this.color, required this.borderColor, required this.child});

  final double height;
  final Color color;
  final Color borderColor;
  final Widget child;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        border: Border(bottom: BorderSide(color: overlapsContent ? borderColor : color)),
      ),
      child: child,
    );
  }

  @override
  bool shouldRebuild(covariant _PinnedBar old) => true;
}
