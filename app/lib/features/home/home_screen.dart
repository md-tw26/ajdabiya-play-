import 'dart:async';

import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/social_models.dart';
import 'package:ajdabiya_play/features/home/compose_bar.dart';
import 'package:ajdabiya_play/features/home/composer_screen.dart';
import 'package:ajdabiya_play/features/home/discovery_widgets.dart';
import 'package:ajdabiya_play/features/home/post_card.dart';
import 'package:ajdabiya_play/features/home/stories.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/guest_gate.dart';
import 'package:ajdabiya_play/shared/widgets/brand_mark.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/shared/widgets/wordmark.dart';
import 'package:ajdabiya_play/state/app_core.dart' show Paged;
import 'package:ajdabiya_play/state/social_controller.dart';

/// The first tab: stories, a box to write in, and everyone's posts.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ScrollController _scroll = ScrollController();
  FeedFilter _filter = FeedFilter.all;

  SocialController get _social => context.app.social;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.hasClients && _scroll.position.pixels > _scroll.position.maxScrollExtent - 900) {
      unawaited(_social.more(_social.home(_filter)));
    }
  }

  void _toTop() {
    if (_scroll.hasClients) {
      _scroll.animateTo(0, duration: UiMotion.slow, curve: UiMotion.curve);
    }
  }

  Future<void> _refresh() async {
    final Paged<String> list = _social.home(_filter);
    await Future.wait(<Future<void>>[_social.load(list), _social.loadStories()]);
    if (mounted && list.ready && list.failure != null) {
      toastFailure(context, list.failure!);
    }
  }

  /// Others posted while this feed was open.
  void _showFresh() {
    _toTop();
    unawaited(_refresh());
  }

  Future<void> _compose(ComposerKind kind) async {
    if (!requireAccount(
      context,
      reason: context.t(
        'أنشئ حساباً لتنشر وتتفاعل مع اللاعبين.',
        'Create an account to post and talk to players.',
      ),
    )) {
      return;
    }
    final Post? post = await openComposer(context, kind: kind);
    if (!mounted || post == null) {
      return;
    }
    _setFilter(FeedFilter.all);
    _toTop();
    UiToast.success(context.t('تم نشر منشورك', 'Your post is live'));
  }

  void _setFilter(FeedFilter f) {
    if (f == _filter) {
      return;
    }
    setState(() => _filter = f);
    final Paged<String> list = _social.home(f);
    if (!list.ready) {
      unawaited(_social.load(list));
    }
  }

  String _filterLabel(BuildContext context, FeedFilter f) => switch (f) {
    FeedFilter.all => context.t('الكل', 'All'),
    FeedFilter.following => context.t('أتابعهم', 'Following'),
    FeedFilter.recruit => context.t('لاعب مطلوب', 'Player wanted'),
    FeedFilter.results => context.t('النتائج', 'Results'),
    FeedFilter.polls => context.t('استطلاعات', 'Polls'),
  };

  IconData _filterIcon(FeedFilter f) => switch (f) {
    FeedFilter.all => Icons.dynamic_feed_rounded,
    FeedFilter.following => Icons.people_alt_outlined,
    FeedFilter.recruit => Icons.person_add_alt_1_outlined,
    FeedFilter.results => Icons.scoreboard_outlined,
    FeedFilter.polls => Icons.poll_outlined,
  };

  PreferredSizeWidget _appBar(BuildContext context, AppState app, bool wide) {
    return UiAppBar(
      automaticallyImplyLeading: false,
      titleWidget: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const BrandMark(size: 32),
          const SizedBox(width: 10),
          const Wordmark(fontSize: 22),
        ],
      ),
      actions: <Widget>[
        if (wide)
          UiIconButton(
            icon: Icons.refresh_rounded,
            tooltip: context.t('تحديث', 'Refresh'),
            onPressed: _refresh,
          ),
        UiIconButton(
          icon: Icons.search_rounded,
          tooltip: context.t('بحث', 'Search'),
          onPressed: () => app.tab.value = AppTab.explore,
        ),
        Watch(
          on: <Listenable>[app.notifications, app.auth],
          builder: (BuildContext context) => UiIconButton(
            icon: Icons.notifications_none_rounded,
            tooltip: context.t('الإشعارات', 'Notifications'),
            badgeCount: app.auth.isGuest ? 0 : app.notifications.unread,
            onPressed: () => openNotifications(context),
          ),
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _empty(BuildContext context, AppState app) {
    final (IconData, String, String, String, VoidCallback) e = switch (_filter) {
      FeedFilter.following => (
        Icons.people_outline_rounded,
        context.t('لا منشورات بعد', 'Nothing here yet'),
        context.t(
          'تابع لاعبين وفرقاً لتظهر منشوراتهم هنا.',
          'Follow players and teams to see their posts here.',
        ),
        context.t('ابحث عن لاعبين', 'Find players'),
        () => app.tab.value = AppTab.explore,
      ),
      FeedFilter.recruit => (
        Icons.person_add_alt_1_outlined,
        context.t('لا طلبات لاعبين الآن', 'No calls for players right now'),
        context.t('انشر أول طلب وجمّع فريقك.', 'Post the first one and fill your squad.'),
        context.t('انشر طلب لاعب', 'Post a call'),
        () => _compose(ComposerKind.recruit),
      ),
      FeedFilter.results => (
        Icons.scoreboard_outlined,
        context.t('لا نتائج بعد', 'No results yet'),
        context.t('شارك نتيجة مباراتك الأخيرة.', 'Share the score of your last match.'),
        context.t('انشر نتيجة', 'Post a result'),
        () => _compose(ComposerKind.result),
      ),
      FeedFilter.polls => (
        Icons.poll_outlined,
        context.t('لا استطلاعات بعد', 'No polls yet'),
        context.t('اسأل اللاعبين عن رأيهم.', 'Ask players what they think.'),
        context.t('ابدأ استطلاعاً', 'Start a poll'),
        () => _compose(ComposerKind.poll),
      ),
      FeedFilter.all => (
        Icons.sports_soccer_rounded,
        context.t('لا منشورات بعد', 'No posts yet'),
        context.t('اكتب أول منشور.', 'Write the first post.'),
        context.t('منشور جديد', 'New post'),
        () => _compose(ComposerKind.text),
      ),
    };
    return UiEmpty(
      icon: e.$1,
      title: e.$2,
      description: e.$3,
      action: UiButton(label: e.$4, variant: UiButtonVariant.gradient, onPressed: e.$5),
    );
  }

  Widget _feed(BuildContext context, AppState app, {required bool bordered}) {
    final UiPalette p = context.ui;
    return Watch(
      on: <Listenable>[app.social, app.auth, app.directory],
      builder: (BuildContext context) {
        final Paged<String> list = _social.home(_filter);
        final List<Post> shown = _social.postsIn(list);
        final bool strip = _filter == FeedFilter.all && shown.length > 3;
        final int count = shown.length + (strip ? 1 : 0);
        return RefreshIndicator(
          onRefresh: _refresh,
          color: p.primaryInk,
          backgroundColor: p.card,
          child: CustomScrollView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: <Widget>[
              SliverToBoxAdapter(
                child: Container(
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: p.border)),
                  ),
                  child: const StoriesBar(),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: ComposeBar(onCompose: _compose),
                ),
              ),
              SliverPersistentHeader(
                pinned: true,
                delegate: _FilterHeader(
                  background: p.background,
                  border: p.border,
                  child: UiChipRow<FeedFilter>(
                    values: FeedFilter.values,
                    selected: _filter,
                    labelOf: (FeedFilter f) => _filterLabel(context, f),
                    iconOf: _filterIcon,
                    onSelected: _setFilter,
                  ),
                ),
              ),
              if (list.waiting)
                const SliverToBoxAdapter(child: FeedSkeleton())
              else if (!list.ready)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: FailureView(failure: list.failure!, retry: _refresh),
                )
              else if (shown.isEmpty)
                SliverFillRemaining(hasScrollBody: false, child: _empty(context, app))
              else
                SliverPadding(
                  padding: EdgeInsets.only(top: bordered ? 14 : 0),
                  sliver: SliverList.builder(
                    itemCount: count,
                    itemBuilder: (BuildContext context, int i) {
                      if (strip && i == 3) {
                        return const Padding(padding: EdgeInsets.only(bottom: 2), child: SuggestionsStrip());
                      }
                      final Post post = shown[strip && i > 3 ? i - 1 : i];
                      return PostCard(key: ValueKey<String>(post.id), post: post, bordered: bordered);
                    },
                  ),
                ),
              if (shown.isNotEmpty) SliverToBoxAdapter(child: FeedFooter(done: !list.hasMore)),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final bool wide = box.maxWidth >= 720;
        final bool side = box.maxWidth >= 1040;
        final Widget feed = Stack(
          alignment: Alignment.topCenter,
          children: <Widget>[
            _feed(context, app, bordered: wide),
            _FreshPill(onTap: _showFresh),
          ],
        );
        return Scaffold(
          backgroundColor: context.ui.background,
          appBar: _appBar(context, app, wide),
          body: !wide
              ? feed
              : Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: side ? 1000 : 640),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(child: feed),
                        if (side) ...<Widget>[
                          const SizedBox(width: 20),
                          SizedBox(
                            width: 320,
                            child: ListView(
                              padding: const EdgeInsets.only(top: 14, bottom: 24),
                              children: const <Widget>[
                                TrendingCard(),
                                SizedBox(height: 14),
                                SuggestionsCard(),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
        );
      },
    );
  }
}

/// The filter chips, stuck to the top while the feed scrolls under them.
class _FilterHeader extends SliverPersistentHeaderDelegate {
  _FilterHeader({required this.child, required this.background, required this.border});

  final Widget child;
  final Color background;
  final Color border;

  @override
  double get minExtent => 54;

  @override
  double get maxExtent => 54;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      decoration: BoxDecoration(
        color: background,
        border: Border(
          top: BorderSide(color: border),
          bottom: BorderSide(color: border),
        ),
      ),
      alignment: Alignment.center,
      child: child,
    );
  }

  @override
  bool shouldRebuild(covariant _FilterHeader oldDelegate) => true;
}

/// "3 new posts": others wrote while this feed was open.
class _FreshPill extends StatelessWidget {
  const _FreshPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.social],
      builder: (BuildContext context) {
        final int n = app.social.freshPosts;
        return Positioned(
          top: 10,
          child: AnimatedSwitcher(
            duration: UiMotion.slow,
            child: n == 0
                ? const SizedBox.shrink()
                : UiButton(
                    label: context.countOf(
                      n,
                      ar: ('منشور جديد', 'منشوران جديدان', 'منشورات جديدة', 'منشوراً جديداً'),
                      en: ('new post', 'new posts'),
                    ),
                    icon: Icons.arrow_upward_rounded,
                    size: UiButtonSize.sm,
                    onPressed: onTap,
                  ),
          ),
        );
      },
    );
  }
}

/// The end of a list of posts: a spinner while more are on their way.
class FeedFooter extends StatelessWidget {
  const FeedFooter({super.key, required this.done});

  final bool done;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: done
          ? Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(Icons.check_circle_outline_rounded, size: 18, color: p.mutedForeground),
                const SizedBox(width: 8),
                Text(context.t('اطلعت على كل شيء', "You're all caught up"), style: context.tMuted),
              ],
            )
          : const Center(
              child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4)),
            ),
    );
  }
}

/// Grey shapes where posts will be while the feed first loads.
class FeedSkeleton extends StatelessWidget {
  const FeedSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    Widget post({required bool media}) => Container(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Row(
            children: <Widget>[
              UiSkeleton(width: 42, height: 42, circle: true),
              SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    UiSkeleton(width: 130),
                    SizedBox(height: 8),
                    UiSkeleton(width: 80, height: 11),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const UiSkeleton(),
          const SizedBox(height: 8),
          const UiSkeleton(width: 220),
          if (media) ...<Widget>[
            const SizedBox(height: 14),
            const AspectRatio(aspectRatio: 1.6, child: UiSkeleton(height: double.infinity, radius: 14)),
          ],
        ],
      ),
    );
    return Semantics(
      label: context.t('جارٍ التحميل', 'Loading'),
      child: Column(children: <Widget>[post(media: true), post(media: false)]),
    );
  }
}
