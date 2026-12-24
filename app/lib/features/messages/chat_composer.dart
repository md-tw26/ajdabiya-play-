import 'dart:async';

import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/chat_models.dart';
import 'package:ajdabiya_play/features/home/post_widgets.dart' show directionOfText;
import 'package:ajdabiya_play/features/messages/chat_attach_sheet.dart';
import 'package:ajdabiya_play/features/messages/inbox_widgets.dart' show messageSummary;
import 'package:ajdabiya_play/state/chat_controller.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;

/// The bar at the bottom of a chat: attach, a field that grows to five
/// lines, and send. Enter sends on a keyboard, Shift+Enter starts a new
/// line. With nothing typed the send button is a quick ⚽.
class ChatComposer extends StatefulWidget {
  const ChatComposer({
    super.key,
    required this.thread,
    required this.focusNode,
    required this.onSent,
    this.replyTo,
    this.onCancelReply,
  });

  final ChatThread thread;
  final FocusNode focusNode;

  /// Called after something is sent, so the chat can scroll to it.
  final VoidCallback onSent;
  final ChatMessage? replyTo;
  final VoidCallback? onCancelReply;

  @override
  State<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends State<ChatComposer> {
  final TextEditingController _text = TextEditingController();
  late final ChatController _chat = context.app.chat;

  /// Runs while the other side sees "typing…".
  Timer? _quiet;
  DateTime _told = DateTime(2000);

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  /// "Typing…" goes out at most every three seconds, and stops after a pause.
  void _typing(String text) {
    if (text.trim().isEmpty) {
      _stopTyping();
      return;
    }
    final DateTime now = DateTime.now();
    if (now.difference(_told) > const Duration(seconds: 3)) {
      _told = now;
      _chat.typing(widget.thread.id, on: true);
    }
    _quiet?.cancel();
    _quiet = Timer(const Duration(seconds: 4), _stopTyping);
  }

  void _stopTyping() {
    final Timer? quiet = _quiet;
    if (quiet != null) {
      quiet.cancel();
      _quiet = null;
      _told = DateTime(2000);
      _chat.typing(widget.thread.id, on: false);
    }
  }

  @override
  void dispose() {
    _stopTyping();
    _text.dispose();
    super.dispose();
  }

  bool get _hasText => _text.text.trim().isNotEmpty;

  void _send() {
    final String body = _text.text.trim();
    if (body.isEmpty) {
      return;
    }
    _stopTyping();
    _chat.send(widget.thread.id, text: body, replyToId: widget.replyTo?.id);
    _text.clear();
    widget.onCancelReply?.call();
    widget.onSent();
  }

  void _quick() {
    _chat.send(widget.thread.id, text: '⚽', replyToId: widget.replyTo?.id);
    widget.onCancelReply?.call();
    widget.onSent();
  }

  void _attach() {
    showChatAttachSheet(
      context,
      thread: widget.thread,
      replyToId: widget.replyTo?.id,
      onSent: () {
        widget.onCancelReply?.call();
        widget.onSent();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final ChatMessage? reply = widget.replyTo;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.background,
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (reply != null) _ReplyBar(message: reply, onClose: widget.onCancelReply),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  UiIconButton(
                    icon: Icons.add_rounded,
                    tooltip: context.t('إرفاق', 'Attach'),
                    onPressed: _attach,
                  ),
                  Expanded(
                    child: CallbackShortcuts(
                      bindings: <ShortcutActivator, VoidCallback>{
                        const SingleActivator(LogicalKeyboardKey.enter): _send,
                      },
                      child: UiTextField(
                        controller: _text,
                        focusNode: widget.focusNode,
                        onChanged: _typing,
                        hint: context.t('اكتب رسالة…', 'Write a message…'),
                        minLines: 1,
                        maxLines: 5,
                        keyboardType: TextInputType.multiline,
                        textInputAction: TextInputAction.newline,
                        capitalization: TextCapitalization.sentences,
                        textDirection: directionOfText(_text.text),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (_hasText)
                    UiIconButton(
                      icon: Icons.send_rounded,
                      tooltip: context.t('إرسال', 'Send'),
                      variant: UiButtonVariant.primary,
                      onPressed: _send,
                    )
                  else
                    UiIconButton(
                      icon: Icons.sports_soccer_rounded,
                      tooltip: context.t('أرسل كرة', 'Send a ball'),
                      onPressed: _quick,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReplyBar extends StatelessWidget {
  const _ReplyBar({required this.message, required this.onClose});

  final ChatMessage message;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final String who = message.senderId == app.auth.myId
        ? context.t('نفسك', 'yourself')
        : app.directory.user(message.senderId).displayName(arabic: context.isArabic);
    return Container(
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 4, 6),
      decoration: BoxDecoration(
        color: p.muted,
        borderRadius: UiRadius.rLg,
        border: BorderDirectional(start: BorderSide(color: p.primaryInk, width: 3)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  context.t('الرد على $who', 'Replying to $who'),
                  style: TextStyle(color: p.primaryInk, fontSize: 12, fontWeight: FontWeight.w800),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  messageSummary(context, message),
                  style: context.tMutedSm,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          UiIconButton(
            icon: Icons.close_rounded,
            tooltip: context.t('إلغاء الرد', 'Cancel reply'),
            size: UiButtonSize.sm,
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}
