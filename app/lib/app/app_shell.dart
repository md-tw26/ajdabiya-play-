import 'dart:async';

import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/net/api_failure.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/logic/app_link.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/explore/explore_screen.dart';
import 'package:ajdabiya_play/features/home/home_screen.dart';
import 'package:ajdabiya_play/features/messages/messages_screen.dart';
import 'package:ajdabiya_play/features/play/play_attention.dart';
import 'package:ajdabiya_play/features/play/play_hub_screen.dart';
import 'package:ajdabiya_play/features/profile/profile_screen.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/widgets/brand_nav_bar.dart';
import 'package:ajdabiya_play/shared/widgets/wordmark.dart';

/// The signed-in app: five tabs under a bottom bar, or beside a side bar on a
/// wide screen. Tabs are built the first time they are opened and then kept,
/// so scroll positions and typed text survive a trip to another tab.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final Set<int> _built = <int>{AppTab.home};
  StreamSubscription<ApiFailure>? _problems;
  late final ValueNotifier<(LinkKind, String)?> _link;

  @override
  void initState() {
    super.initState();
    // What no screen was waiting for: a like that did not arrive, say.
    _problems = context.app.core.problems.listen((ApiFailure f) {
      if (mounted) {
        toastFailure(context, f);
      }
    });
    _link = context.app.link..addListener(_followLink);
    WidgetsBinding.instance.addPostFrameCallback((_) => _followLink());
  }

  /// Opens the post, match, pitch … of a shared link, once.
  void _followLink() {
    final (LinkKind, String)? found = _link.value;
    if (!mounted || found == null) {
      return;
    }
    _link.value = null;
    final (LinkKind kind, String id) = found;
    switch (kind) {
      case LinkKind.post:
        openPost(context, id);
      case LinkKind.match:
        openMatch(context, id);
      case LinkKind.venue:
        openVenue(context, id);
      case LinkKind.tournament:
        openTournament(context, id);
      case LinkKind.person:
        unawaited(openMention(context, id));
    }
  }

  @override
  void dispose() {
    _link.removeListener(_followLink);
    unawaited(_problems?.cancel());
    super.dispose();
  }

  Widget _page(int tab) => switch (tab) {
    AppTab.home => const HomeScreen(),
    AppTab.explore => const ExploreScreen(),
    AppTab.play => const PlayHubScreen(),
    AppTab.messages => const MessagesScreen(),
    _ => const ProfileScreen(),
  };

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.tab, app.chat, app.auth, app.matches, app.teams],
      builder: (BuildContext context) {
        final int index = app.tab.value;
        _built.add(index);
        final bool wide = context.isWide;
        final bool guest = app.auth.isGuest;
        final List<BrandNavItem> items = <BrandNavItem>[
          BrandNavItem(
            icon: Icons.home_outlined,
            activeIcon: Icons.home_rounded,
            label: context.t('الرئيسية', 'Home'),
          ),
          BrandNavItem(
            icon: Icons.explore_outlined,
            activeIcon: Icons.explore_rounded,
            label: context.t('استكشف', 'Explore'),
          ),
          BrandNavItem(
            icon: Icons.sports_soccer_outlined,
            activeIcon: Icons.sports_soccer_rounded,
            label: context.t('العب', 'Play'),
            badge: PlayAttention.of(app).total,
          ),
          BrandNavItem(
            icon: Icons.chat_bubble_outline_rounded,
            activeIcon: Icons.chat_bubble_rounded,
            label: context.t('الرسائل', 'Messages'),
            badge: guest ? 0 : app.chat.unreadCount,
          ),
          BrandNavItem(
            icon: Icons.person_outline_rounded,
            activeIcon: Icons.person_rounded,
            label: context.t('حسابي', 'Me'),
          ),
        ];
        final Widget pages = IndexedStack(
          index: index,
          children: <Widget>[
            for (int i = 0; i < items.length; i++) _built.contains(i) ? _page(i) : const SizedBox.shrink(),
          ],
        );
        void select(int i) => app.tab.value = i;

        final Widget body = wide
            ? Row(
                children: <Widget>[
                  BrandSideNav(
                    items: items,
                    currentIndex: index,
                    onTap: select,
                    header: const Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Wordmark(fontSize: 24),
                    ),
                    footer: guest ? const _GuestBar(vertical: true) : const _MiniAccount(),
                  ),
                  Expanded(child: pages),
                ],
              )
            : Column(
                children: <Widget>[
                  Expanded(child: pages),
                  if (guest) const _GuestBar(),
                ],
              );

        return PopScope(
          canPop: index == AppTab.home,
          onPopInvokedWithResult: (bool didPop, Object? result) {
            if (!didPop) {
              select(AppTab.home);
            }
          },
          child: Scaffold(
            backgroundColor: context.ui.background,
            body: Column(
              children: <Widget>[
                const _OfflineBar(),
                Expanded(child: body),
              ],
            ),
            bottomNavigationBar: wide ? null : BrandNavBar(items: items, currentIndex: index, onTap: select),
          ),
        );
      },
    );
  }
}

/// "No connection" while the live line to the server is down. A short break
/// (switching from Wi-Fi to mobile data) shows nothing.
class _OfflineBar extends StatefulWidget {
  const _OfflineBar();

  @override
  State<_OfflineBar> createState() => _OfflineBarState();
}

class _OfflineBarState extends State<_OfflineBar> {
  static const Duration _patience = Duration(seconds: 6);

  late final ValueNotifier<bool> _open;
  Timer? _wait;
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    _open = context.app.live.open..addListener(_changed);
    _changed();
  }

  @override
  void dispose() {
    _wait?.cancel();
    _open.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    _wait?.cancel();
    if (!_open.value) {
      _wait = Timer(_patience, () => _show(true));
    } else if (_shown) {
      _show(false);
    }
  }

  void _show(bool shown) {
    if (mounted) {
      setState(() => _shown = shown);
    }
  }

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return AnimatedSize(
      duration: UiMotion.base,
      curve: UiMotion.curve,
      alignment: Alignment.topCenter,
      child: !_shown
          ? const SizedBox(width: double.infinity)
          : Material(
              color: p.muted,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.cloud_off_rounded, size: 16, color: p.mutedForeground),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          context.t('لا اتصال بالخادم. نحاول من جديد…', 'No connection. Trying again…'),
                          style: context.tMutedSm,
                        ),
                      ),
                      UiButton(
                        label: context.t('الآن', 'Now'),
                        variant: UiButtonVariant.ghost,
                        size: UiButtonSize.sm,
                        onPressed: context.app.live.wake,
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

/// "You are browsing as a guest" with the way in.
class _GuestBar extends StatelessWidget {
  const _GuestBar({this.vertical = false});

  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final Widget label = Text(
      context.t('أنت تتصفح كضيف', 'You are browsing as a guest'),
      style: context.tLabel,
    );
    final Widget button = UiButton(
      label: context.t('تسجيل الدخول', 'Sign in'),
      variant: UiButtonVariant.gradient,
      size: UiButtonSize.sm,
      expand: vertical,
      onPressed: context.app.auth.signOut,
    );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.subtle,
        border: vertical ? Border.all(color: p.border) : Border(top: BorderSide(color: p.border)),
        borderRadius: vertical ? UiRadius.rLg : null,
      ),
      child: vertical
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[label, const SizedBox(height: 10), button],
            )
          : Row(
              children: <Widget>[
                Expanded(child: label),
                const SizedBox(width: 12),
                button,
              ],
            ),
    );
  }
}

/// The signed-in person at the foot of the side bar.
class _MiniAccount extends StatelessWidget {
  const _MiniAccount();

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.auth, app.directory],
      builder: (BuildContext context) {
        final UserProfile me = app.auth.me;
        return UiCard(
          padding: const EdgeInsets.all(10),
          onTap: () => app.tab.value = AppTab.profile,
          semanticLabel: context.t('حسابي', 'My account'),
          child: Row(
            children: <Widget>[
              UiAvatar(
                name: me.displayName(arabic: context.isArabic),
                photo: me.photo,
                size: 36,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      me.displayName(arabic: context.isArabic),
                      style: context.tLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      ltr('@${me.username}'),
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
      },
    );
  }
}
