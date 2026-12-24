import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/app_gradients.dart';
import 'package:ajdabiya_play/core/theme/app_theme.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/data/models/chat_models.dart';
import 'package:ajdabiya_play/data/models/social_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/home/add_story_sheet.dart';
import 'package:ajdabiya_play/features/home/story_canvas.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/guest_gate.dart';
import 'package:ajdabiya_play/shared/widgets/brand_bits.dart' show PlayingPill;
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:ajdabiya_play/state/social_controller.dart' show SocialController;

/// Opens the story viewer on [userIds][[initial]]. Tapping a name closes the
/// viewer and opens that profile.
Future<void> openStories(BuildContext context, List<String> userIds, int initial) async {
  final String? profileId = await Navigator.of(context).push<String>(
    PageRouteBuilder<String>(
      opaque: true,
      transitionDuration: UiMotion.slow,
      reverseTransitionDuration: UiMotion.base,
      pageBuilder: (BuildContext c, Animation<double> a, Animation<double> s) =>
          StoryViewer(userIds: userIds, initial: initial),
      transitionsBuilder: (BuildContext c, Animation<double> a, Animation<double> s, Widget child) {
        final CurvedAnimation curved = CurvedAnimation(parent: a, curve: UiMotion.curve);
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(scale: Tween<double>(begin: 0.94, end: 1).animate(curved), child: child),
        );
      },
    ),
  );
  if (profileId != null && context.mounted) {
    openProfile(context, profileId);
  }
}

/// Stories one after another: tap to move on, hold to pause, swipe to change
/// person, swipe down to leave.
class StoryViewer extends StatefulWidget {
  const StoryViewer({super.key, required this.userIds, required this.initial});

  final List<String> userIds;
  final int initial;

  @override
  State<StoryViewer> createState() => _StoryViewerState();
}

class _StoryViewerState extends State<StoryViewer> with SingleTickerProviderStateMixin {
  static const Duration _perItem = Duration(seconds: 5);

  late final AnimationController _clock = AnimationController(vsync: this, duration: _perItem);
  final FocusNode _focus = FocusNode();
  final TextEditingController _reply = TextEditingController();
  final Set<String> _liked = <String>{};
  late int _g = widget.initial.clamp(0, widget.userIds.length - 1);
  int _i = 0;
  bool _holding = false;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _clock.addStatusListener((AnimationStatus s) {
      if (s == AnimationStatus.completed) {
        _next();
      }
    });
    _focus.addListener(_syncClock);
    _reply.addListener(() => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _markSeen();
      _syncClock();
    });
  }

  @override
  void dispose() {
    _clock.dispose();
    _focus.dispose();
    _reply.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------ clock --

  bool get _paused => _holding || _focus.hasFocus;

  void _syncClock() {
    if (!mounted) {
      return;
    }
    if (_paused) {
      _clock.stop();
    } else if (!_clock.isCompleted) {
      _clock.forward();
    }
    setState(() {});
  }

  void _restart() {
    _clock.value = 0;
    if (!_paused) {
      _clock.forward();
    }
  }

  /// Runs [action] (a sheet, a dialog) with the timer stopped.
  Future<void> _while(Future<void> Function() action) async {
    _clock.stop();
    await action();
    if (mounted && !_paused) {
      _clock.forward();
    }
  }

  // ------------------------------------------------------------- navigation --

  StoryGroup? _group(AppState app) {
    final String uid = widget.userIds[_g];
    for (final StoryGroup g in app.social.storyGroups) {
      if (g.userId == uid) {
        return g;
      }
    }
    return null;
  }

  List<StoryItem> _items(AppState app) {
    final StoryGroup? g = _group(app);
    return g == null ? const <StoryItem>[] : app.social.liveItems(g);
  }

  void _markSeen() {
    context.app.social.markSeen(widget.userIds[_g]);
  }

  void _close([String? profileId]) {
    if (_closing) {
      return;
    }
    _closing = true;
    _clock.stop();
    Navigator.of(context).pop(profileId);
  }

  void _goGroup(int g) {
    setState(() {
      _g = g;
      _i = 0;
    });
    _reply.clear();
    _markSeen();
    _restart();
  }

  void _next() {
    final int count = _items(context.app).length;
    if (_i < count - 1) {
      setState(() => _i += 1);
      _restart();
    } else if (_g < widget.userIds.length - 1) {
      _goGroup(_g + 1);
    } else {
      _close();
    }
  }

  void _prev() {
    if (_i > 0) {
      setState(() => _i -= 1);
      _restart();
    } else if (_g > 0) {
      _goGroup(_g - 1);
    } else {
      _restart();
    }
  }

  void _onTap(double dx, double width) {
    if (_focus.hasFocus) {
      _focus.unfocus();
      return;
    }
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    final bool leadingSide = rtl ? dx > width * 0.65 : dx < width * 0.35;
    if (leadingSide) {
      _prev();
    } else {
      _next();
    }
  }

  void _onHorizontalSwipe(double velocity) {
    if (velocity.abs() < 350) {
      return;
    }
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    final bool forward = rtl ? velocity > 0 : velocity < 0;
    if (forward) {
      if (_g < widget.userIds.length - 1) {
        _goGroup(_g + 1);
      } else {
        _close();
      }
    } else if (_g > 0) {
      _goGroup(_g - 1);
    }
  }

  // ---------------------------------------------------------------- actions --

  /// Opens the chat with the author and sends [text]. False when they do not
  /// take messages.
  Future<bool> _write(UserProfile author, String text) async {
    final AppState app = context.app;
    final Outcome<ChatThread> r = await app.chat.openDirect(author.id);
    if (!mounted || showFailure(context, r)) {
      return false;
    }
    app.chat.send(r.value!.id, text: text);
    return true;
  }

  Future<void> _sendReply(UserProfile author) async {
    if (!requireAccount(context)) {
      return;
    }
    final String text = _reply.text.trim();
    if (text.isEmpty) {
      return;
    }
    final String line = context.t('ردّ على قصتك: $text', 'Replied to your story: $text');
    final String done = context.t('أُرسل ردّك', 'Reply sent');
    _focus.unfocus();
    if (await _write(author, line)) {
      _reply.clear();
      UiToast.success(done);
    }
  }

  Future<void> _like(UserProfile author, String itemId) async {
    if (!requireAccount(context) || !_liked.add(itemId)) {
      return;
    }
    setState(() {});
    if (!await _write(author, '❤️') && mounted) {
      setState(() => _liked.remove(itemId));
    }
  }

  Future<void> _delete(String itemId) => _while(() async {
    final SocialController social = context.app.social;
    final String done = context.t('تم حذف القصة', 'Story deleted');
    final bool yes = await showUiConfirm(
      context,
      title: context.t('حذف هذه القصة؟', 'Delete this story?'),
      confirmLabel: context.t('حذف', 'Delete'),
      cancelLabel: context.t('إلغاء', 'Cancel'),
      destructive: true,
    );
    if (yes) {
      final Outcome<void> r = await social.deleteStory(itemId);
      if (r.ok) {
        UiToast.success(done);
      } else if (mounted) {
        showFailure(context, r);
      }
    }
  });

  // ------------------------------------------------------------------ build --

  Widget _header(BuildContext context, StoryGroup group, StoryItem item, UserProfile author, bool mine) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 0),
      child: Row(
        children: <Widget>[
          GestureDetector(
            onTap: mine ? null : () => _close(author.id),
            child: UiAvatar(
              name: author.displayName(arabic: context.isArabic),
              photo: author.photo,
              seed: author.id,
              size: 36,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: mine ? null : () => _close(author.id),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          mine
                              ? context.t('قصتك', 'Your story')
                              : author.displayName(arabic: context.isArabic),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFFFFFFFF),
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      if (author.verified && !mine) ...<Widget>[
                        const SizedBox(width: 4),
                        Icon(Icons.verified_rounded, size: 15, color: context.appColors.verified),
                      ],
                    ],
                  ),
                  Text(
                    context.fmtAgo(item.at),
                    style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          if (group.live) ...<Widget>[const PlayingPill(), const SizedBox(width: 6)],
          UiIconButton(icon: Icons.close_rounded, tooltip: context.t('إغلاق', 'Close'), onPressed: _close),
        ],
      ),
    );
  }

  Widget _footer(BuildContext context, AppState app, UserProfile author, StoryItem item, bool mine) {
    final UiPalette p = context.ui;
    if (mine) {
      final Duration left = SocialController.storyLife - clockNow().difference(item.at);
      final int hours = left.inHours.clamp(0, 24);
      final int minutes = left.inMinutes.clamp(1, 24 * 60);
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                hours >= 1
                    ? context.t('تختفي بعد $hours ساعة', 'Disappears in ${hours}h')
                    : context.t('تختفي بعد $minutes دقيقة', 'Disappears in ${minutes}m'),
                style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 13),
              ),
            ),
            UiButton(
              label: context.t('إضافة', 'Add'),
              icon: Icons.add_rounded,
              variant: UiButtonVariant.secondary,
              size: UiButtonSize.sm,
              onPressed: () => _while(() => showAddStorySheet(context)),
            ),
            const SizedBox(width: 8),
            UiIconButton(
              icon: Icons.delete_outline_rounded,
              tooltip: context.t('حذف القصة', 'Delete story'),
              onPressed: () => _delete(item.id),
            ),
          ],
        ),
      );
    }
    if (app.auth.isGuest) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: UiButton(
          label: context.t('سجّل الدخول للرد', 'Sign in to reply'),
          variant: UiButtonVariant.secondary,
          expand: true,
          onPressed: () => requireAccount(context),
        ),
      );
    }
    final bool liked = _liked.contains(item.id);
    final bool canSend = _reply.text.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 12),
      child: Row(
        children: <Widget>[
          Expanded(
            child: UiTextField(
              controller: _reply,
              focusNode: _focus,
              hint: context.t(
                'رد على ${author.displayName(arabic: true)}…',
                'Reply to ${author.displayName(arabic: false)}…',
              ),
              textInputAction: TextInputAction.send,
              onSubmitted: (String _) => _sendReply(author),
              trailing: canSend
                  ? UiIconButton(
                      icon: Icons.send_rounded,
                      tooltip: context.t('إرسال', 'Send'),
                      size: UiButtonSize.sm,
                      iconColor: p.primaryInk,
                      onPressed: () => _sendReply(author),
                    )
                  : null,
            ),
          ),
          const SizedBox(width: 4),
          UiIconButton(
            icon: liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            tooltip: context.t('إعجاب', 'Like'),
            iconColor: liked ? context.appColors.like : null,
            onPressed: () => _like(author, item.id),
          ),
        ],
      ),
    );
  }

  Widget _screen(BuildContext context, AppState app) {
    final StoryGroup? group = _group(app);
    final List<StoryItem> items = _items(app);
    if (group == null || items.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _close();
        }
      });
      return const ColoredBox(color: Color(0xFF000000));
    }
    if (_i >= items.length) {
      _i = items.length - 1;
    }
    final StoryItem item = items[_i];
    final UserProfile author = app.directory.user(group.userId);
    final bool mine = author.id == app.auth.myId;
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) {
              return Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  StoryCanvas(key: ValueKey<String>('${author.id}-${item.id}'), item: item),
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTapUp: (TapUpDetails d) => _onTap(d.localPosition.dx, box.maxWidth),
                      onLongPressStart: (_) {
                        _holding = true;
                        _syncClock();
                      },
                      onLongPressEnd: (_) {
                        _holding = false;
                        _syncClock();
                      },
                      onVerticalDragEnd: (DragEndDetails d) {
                        if ((d.primaryVelocity ?? 0) > 500) {
                          _close();
                        }
                      },
                      onHorizontalDragEnd: (DragEndDetails d) => _onHorizontalSwipe(d.primaryVelocity ?? 0),
                    ),
                  ),
                  const IgnorePointer(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        height: 140,
                        width: double.infinity,
                        child: DecoratedBox(decoration: BoxDecoration(gradient: AppGradients.scrimTop)),
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    top: 0,
                    start: 0,
                    end: 0,
                    child: AnimatedOpacity(
                      duration: UiMotion.base,
                      opacity: _holding ? 0 : 1,
                      child: IgnorePointer(
                        ignoring: _holding,
                        child: SafeArea(
                          bottom: false,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Padding(
                                padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
                                child: _Segments(count: items.length, index: _i, clock: _clock),
                              ),
                              _header(context, group, item, author, mine),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    bottom: 0,
                    start: 0,
                    end: 0,
                    child: AnimatedOpacity(
                      duration: UiMotion.base,
                      opacity: _holding ? 0 : 1,
                      child: IgnorePointer(
                        ignoring: _holding,
                        child: SafeArea(top: false, child: _footer(context, app, author, item, mine)),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Theme(
      data: AppTheme.dark,
      child: Builder(
        builder: (BuildContext context) => Watch(
          on: <Listenable>[app.social, app.directory, app.auth],
          builder: (BuildContext context) => _screen(context, app),
        ),
      ),
    );
  }
}

/// One thin bar per story in the group: full for the ones you have seen, a
/// filling one for the current story, empty for the rest.
class _Segments extends StatelessWidget {
  const _Segments({required this.count, required this.index, required this.clock});

  final int count;
  final int index;
  final Animation<double> clock;

  @override
  Widget build(BuildContext context) {
    const Color white = Color(0xFFFFFFFF);
    return Row(
      children: <Widget>[
        for (int k = 0; k < count; k++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1.5),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: SizedBox(
                  height: 3,
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      const ColoredBox(color: Color(0x55FFFFFF)),
                      if (k < index)
                        const ColoredBox(color: white)
                      else if (k == index)
                        AnimatedBuilder(
                          animation: clock,
                          builder: (BuildContext context, Widget? _) => FractionallySizedBox(
                            alignment: AlignmentDirectional.centerStart,
                            widthFactor: clock.value.clamp(0.0, 1.0),
                            child: const ColoredBox(color: white),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
