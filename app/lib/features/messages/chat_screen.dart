import 'dart:async';

import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/net/api_failure.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/logic/chat_rules.dart';
import 'package:ajdabiya_play/data/models/chat_models.dart';
import 'package:ajdabiya_play/features/messages/chat_bar_states.dart';
import 'package:ajdabiya_play/features/messages/chat_bubbles.dart';
import 'package:ajdabiya_play/features/messages/chat_composer.dart';
import 'package:ajdabiya_play/features/messages/chat_extras.dart';
import 'package:ajdabiya_play/features/messages/chat_info_sheet.dart';
import 'package:ajdabiya_play/features/messages/inbox_widgets.dart';
import 'package:ajdabiya_play/features/messages/message_actions.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/state/chat_controller.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// A conversation on its own screen (a phone, or a tablet in portrait).
class ChatScreen extends StatelessWidget {
  const ChatScreen({super.key, required this.threadId});

  final String threadId;

  @override
  Widget build(BuildContext context) => ChatView(threadId: threadId);
}

/// A conversation: header, messages, and the bar to answer with. With
/// [embedded] it sits beside the inbox on a wide screen, without a back arrow.
class ChatView extends StatefulWidget {
  const ChatView({super.key, required this.threadId, this.embedded = false});

  final String threadId;
  final bool embedded;

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  final ScrollController _scroll = ScrollController();
  final FocusNode _focus = FocusNode();
  ChatController? _chat;
  ChatMessage? _replyTo;
  bool _showJump = false;
  ApiFailure? _failure;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_chat == null) {
      final ChatController chat = context.app.chat;
      _chat = chat;
      // Not during build: opening marks the thread read and tells listeners.
      WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_openThread()));
    }
  }

  /// A conversation reached from a notification may not be in the list yet.
  Future<void> _openThread() async {
    final ChatController? chat = _chat;
    if (!mounted || chat == null) {
      return;
    }
    if (chat.thread(widget.threadId) == null) {
      final Outcome<ChatThread> r = await chat.openThread(widget.threadId);
      if (!mounted) {
        return;
      }
      setState(() => _failure = r.failure);
      if (!r.ok) {
        return;
      }
    }
    chat.setOpen(widget.threadId);
  }

  @override
  void dispose() {
    _chat?.closeThread(widget.threadId);
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onScroll() {
    final bool far = _scroll.hasClients && _scroll.offset > 480;
    if (far != _showJump) {
      setState(() => _showJump = far);
    }
    final ChatThread? t = _chat?.thread(widget.threadId);
    if (t != null && _scroll.hasClients && _scroll.position.extentAfter < 600) {
      unawaited(_chat!.loadOlder(t)); // Does nothing at the very beginning.
    }
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(0, duration: UiMotion.slow, curve: UiMotion.curve);
      }
    });
  }

  void _reply(ChatMessage m) {
    setState(() => _replyTo = m);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    return Watch(
      on: <Listenable>[app.chat, app.directory, app.social],
      builder: (BuildContext context) {
        final ChatThread? thread = app.chat.thread(widget.threadId);
        if (thread == null) {
          return Scaffold(
            appBar: UiAppBar(
              title: context.t('المحادثة', 'Chat'),
              automaticallyImplyLeading: !widget.embedded,
            ),
            body: _failure == null
                ? const ListSkeleton()
                : _failure!.code == 'not_found'
                ? UiEmpty(
                    icon: Icons.chat_bubble_outline_rounded,
                    title: context.t('المحادثة غير متاحة', 'This chat is gone'),
                    description: context.t('ربما حُذفت.', 'It may have been deleted.'),
                  )
                : FailureView(failure: _failure!, retry: _openThread),
          );
        }
        final String? other = app.chat.otherId(thread);
        return Scaffold(
          backgroundColor: p.background,
          appBar: _header(context, thread, other),
          body: Column(
            children: <Widget>[
              Expanded(
                child: Stack(
                  children: <Widget>[
                    _messages(context, thread),
                    if (_showJump)
                      PositionedDirectional(
                        end: 16,
                        bottom: 12,
                        child: UiIconButton(
                          icon: Icons.keyboard_arrow_down_rounded,
                          tooltip: context.t('إلى آخر رسالة', 'Jump to latest'),
                          variant: UiButtonVariant.outline,
                          onPressed: _toBottom,
                        ),
                      ),
                  ],
                ),
              ),
              _bottom(context, thread, other),
            ],
          ),
        );
      },
    );
  }

  // ----------------------------------------------------------------- header --

  UiAppBar _header(BuildContext context, ChatThread thread, String? other) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final String title = app.chat.titleOf(thread, arabic: context.isArabic);
    final (String, Color) sub = _subtitle(context, thread, other);
    return UiAppBar(
      automaticallyImplyLeading: !widget.embedded,
      titleWidget: UiPressable(
        onTap: () => showChatInfo(context, thread.id),
        semanticLabel: title,
        builder: (BuildContext context, Set<WidgetState> s) => Row(
          children: <Widget>[
            ThreadAvatar(thread: thread, size: 36),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    title,
                    style: context.tLabel.copyWith(fontWeight: FontWeight.w800),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (sub.$1.isNotEmpty)
                    Text(
                      sub.$1,
                      style: context.tMutedSm.copyWith(color: sub.$2, fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        UiIconButton(
          icon: Icons.info_outline_rounded,
          tooltip: context.t('معلومات المحادثة', 'Conversation info'),
          iconColor: p.mutedForeground,
          onPressed: () => showChatInfo(context, thread.id),
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  /// The line under the name and its color.
  (String, Color) _subtitle(BuildContext context, ChatThread t, String? other) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final bool group = t.kind == ChatKind.team || t.kind == ChatKind.match;
    if (t.typing) {
      if (!group) {
        return (context.t('يكتب الآن…', 'typing…'), p.primaryInk);
      }
      final String full = app.directory.user(t.typingBy ?? '').displayName(arabic: context.isArabic);
      final int space = full.indexOf(' ');
      final String first = space <= 0 ? full : full.substring(0, space);
      return (context.t('$first يكتب…', '$first is typing…'), p.primaryInk);
    }
    switch (t.kind) {
      case ChatKind.direct:
        if (other != null && app.chat.isOnline(other)) {
          return (context.t('متصل الآن', 'Online'), context.appColors.online);
        }
        return ('@${app.directory.user(other ?? '').username}', p.mutedForeground);
      case ChatKind.system:
        return (context.t('الدعم الرسمي', 'Official support'), p.mutedForeground);
      case ChatKind.team:
        return (
          context.countOf(
            t.participants.length,
            ar: ('عضو واحد', 'عضوان', 'أعضاء', 'عضواً'),
            en: ('member', 'members'),
          ),
          p.mutedForeground,
        );
      case ChatKind.match:
        return (
          context.countOf(
            t.participants.length,
            ar: ('لاعب واحد', 'لاعبان', 'لاعبين', 'لاعباً'),
            en: ('player', 'players'),
          ),
          p.mutedForeground,
        );
    }
  }

  // ---------------------------------------------------------------- messages --

  Widget _messages(BuildContext context, ChatThread thread) {
    final AppState app = context.app;
    final List<ChatRow> rows = chatRows(thread.messages);
    final bool typing = thread.typing;
    if (rows.isEmpty && !typing) {
      return thread.opened ? EmptyChat(thread: thread, onSent: _toBottom) : const _ChatSkeleton();
    }
    final ChatMessage? newest = thread.last;
    final int extra = typing ? 1 : 0;
    final int older = thread.hasOlder ? 1 : 0;
    return UiMaxWidth(
      maxWidth: 760,
      child: ListView.builder(
        controller: _scroll,
        reverse: true,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        itemCount: rows.length + extra + older,
        itemBuilder: (BuildContext context, int i) {
          if (typing && i == 0) {
            return TypingBubble(thread: thread);
          }
          if (i == rows.length + extra) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(
                child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
              ),
            );
          }
          final ChatRow row = rows[rows.length - 1 - (i - extra)];
          if (row is DayRow) {
            return DaySeparator(day: row.day);
          }
          final MessageRow r = row as MessageRow;
          final ChatMessage m = r.message;
          final bool mine = m.senderId == app.auth.myId;
          return Padding(
            padding: EdgeInsets.only(top: r.firstInRun ? 8 : 1, bottom: 1),
            child: MessageBubble(
              key: ValueKey<String>(m.clientId.isEmpty ? m.id : m.clientId),
              thread: thread,
              message: m,
              firstInRun: r.firstInRun,
              lastInRun: r.lastInRun,
              showSeen: mine && identical(m, newest) && m.status == MessageStatus.read,
              onReact: (ChatMessage msg, String emoji) {
                if (msg.id.isNotEmpty) {
                  app.chat.toggleReaction(thread.id, msg.id, emoji);
                }
              },
              onActions: (ChatMessage msg) {
                if (!msg.deleted && msg.id.isNotEmpty) {
                  showMessageActions(context, thread: thread, message: msg, onReply: _reply);
                }
              },
            ),
          );
        },
      ),
    );
  }

  // ------------------------------------------------------------------ bottom --

  Widget _bottom(BuildContext context, ChatThread thread, String? other) {
    final AppState app = context.app;
    if (thread.isRequest && other != null) {
      return RequestBar(
        thread: thread,
        otherId: other,
        onGone: () {
          if (!widget.embedded) {
            Navigator.of(context).maybePop();
          }
        },
      );
    }
    if (other != null && app.social.isBlocked(other)) {
      return BlockedBar(otherId: other);
    }
    return ChatComposer(
      thread: thread,
      focusNode: _focus,
      replyTo: _replyTo,
      onCancelReply: () {
        if (_replyTo != null) {
          setState(() => _replyTo = null);
        }
      },
      onSent: _toBottom,
    );
  }
}

/// Bubbles on their way.
class _ChatSkeleton extends StatelessWidget {
  const _ChatSkeleton();

  @override
  Widget build(BuildContext context) {
    const List<(double, bool)> shapes = <(double, bool)>[
      (180, false),
      (230, false),
      (150, true),
      (210, true),
      (120, false),
      (190, true),
    ];
    return UiMaxWidth(
      maxWidth: 760,
      child: ListView(
        reverse: true,
        padding: const EdgeInsets.all(12),
        children: <Widget>[
          for (final (double width, bool mine) in shapes)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Align(
                alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                child: UiSkeleton(width: width, height: 38, radius: 18),
              ),
            ),
        ],
      ),
    );
  }
}
