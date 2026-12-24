import 'dart:math' as math;

import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/chat_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/home/post_widgets.dart' show directionOfText;
import 'package:ajdabiya_play/features/messages/chat_cards.dart';
import 'package:ajdabiya_play/features/messages/inbox_widgets.dart' show messageSummary;
import 'package:ajdabiya_play/shared/widgets/media_view.dart';
import 'package:ajdabiya_play/shared/widgets/photo_viewer.dart';
import 'package:ajdabiya_play/state/app_core.dart' show OutgoingFile;
import 'package:ajdabiya_play/state/chat_controller.dart';

/// One message in a conversation: who sent it, what it carries, when, and
/// how far it got. Mine sit at the end of the line (the right in English,
/// the left in Arabic), everyone else's at the start.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.thread,
    required this.message,
    required this.firstInRun,
    required this.lastInRun,
    required this.showSeen,
    required this.onActions,
    required this.onReact,
  });

  final ChatThread thread;
  final ChatMessage message;

  /// First and last of a run of messages from the same person: only the
  /// first shows the name, only the last shows the picture and the tail.
  final bool firstInRun;
  final bool lastInRun;

  /// The newest message of mine, when the other side has read it.
  final bool showSeen;

  /// Long press or right click.
  final ValueChanged<ChatMessage> onActions;
  final void Function(ChatMessage message, String emoji) onReact;

  @override
  Widget build(BuildContext context) {
    final ChatMessage m = message;
    if (m.kind == MessageKind.system) {
      return SystemLine(message: m);
    }
    final AppState app = context.app;
    final bool mine = m.senderId == app.auth.myId;
    final bool group = thread.kind == ChatKind.team || thread.kind == ChatKind.match;
    final bool avatarSlot = group && !mine;
    final UserProfile sender = app.directory.user(m.senderId);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double room = box.maxWidth - (avatarSlot ? 34 : 0);
        final double maxBubble = math.min(room * 0.8, 460);
        return Row(
          mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            if (avatarSlot) ...<Widget>[
              SizedBox(
                width: 28,
                child: lastInRun
                    ? GestureDetector(
                        onTap: () => openProfile(context, sender.id),
                        child: UiAvatar(
                          name: sender.displayName(arabic: context.isArabic),
                          photo: sender.photo,
                          seed: sender.id,
                          size: 28,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 6),
            ],
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxBubble),
              child: Column(
                crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (avatarSlot && firstInRun)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 4, bottom: 2),
                      child: Text(
                        sender.displayName(arabic: context.isArabic),
                        style: context.tMutedSm.copyWith(fontWeight: FontWeight.w700),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  _content(context, mine),
                  if (m.status == MessageStatus.failed) _Unsent(thread: thread, message: m),
                  if (m.reactions.isNotEmpty && !m.deleted)
                    _Reactions(message: m, myId: app.auth.myId, onReact: (String emoji) => onReact(m, emoji)),
                  if (showSeen)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        context.t('تمت المشاهدة', 'Seen'),
                        style: context.tMutedSm.copyWith(fontSize: 11),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _content(BuildContext context, bool mine) {
    final ChatMessage m = message;
    final BorderRadiusDirectional radius = _radius(mine: mine);
    if (m.deleted) {
      return _DeletedBubble(radius: radius);
    }
    final Widget body = switch (m.kind) {
      MessageKind.image => _ImageBubble(message: m, mine: mine, radius: radius, quote: _quote(context, mine)),
      MessageKind.location => _CardWithMeta(
        mine: mine,
        message: m,
        child: LocationCard(message: m),
      ),
      MessageKind.matchInvite => _CardWithMeta(
        mine: mine,
        message: m,
        child: MatchInviteCard(message: m),
      ),
      MessageKind.post => _CardWithMeta(
        mine: mine,
        message: m,
        child: SharedPostCard(message: m),
      ),
      _ => _TextBubble(message: m, mine: mine, radius: radius, quote: _quote(context, mine)),
    };
    final bool card =
        m.kind == MessageKind.location || m.kind == MessageKind.matchInvite || m.kind == MessageKind.post;
    return GestureDetector(
      onLongPress: () => onActions(m),
      onSecondaryTap: () => onActions(m),
      onDoubleTap: card ? null : () => onReact(m, '❤️'),
      child: body,
    );
  }

  /// The corners: round on the side facing the middle of the screen; on the
  /// sender's side tight inside a run, with a small tail on the last one.
  BorderRadiusDirectional _radius({required bool mine}) {
    const double big = 18;
    final Radius top = Radius.circular(firstInRun ? big : 6);
    final Radius bottom = Radius.circular(lastInRun ? 4 : 6);
    const Radius round = Radius.circular(big);
    return mine
        ? BorderRadiusDirectional.only(topStart: round, bottomStart: round, topEnd: top, bottomEnd: bottom)
        : BorderRadiusDirectional.only(topEnd: round, bottomEnd: round, topStart: top, bottomStart: bottom);
  }

  Widget? _quote(BuildContext context, bool mine) {
    final String? id = message.replyToId;
    if (id == null) {
      return null;
    }
    final ChatMessage? original = context.app.chat.messageById(thread, id);
    if (original == null) {
      return null;
    }
    return _ReplyQuote(original: original, mine: mine);
  }
}

// ----------------------------------------------------------------- pieces --

Color _bubbleFill(UiPalette p, bool mine) => mine ? p.primary : p.muted;
Color _bubbleInk(UiPalette p, bool mine) => mine ? p.primaryForeground : p.foreground;

class _TextBubble extends StatelessWidget {
  const _TextBubble({required this.message, required this.mine, required this.radius, required this.quote});

  final ChatMessage message;
  final bool mine;
  final BorderRadiusDirectional radius;
  final Widget? quote;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final Color ink = _bubbleInk(p, mine);
    final String text = message.text;
    // Room kept at the end of the last line for the time (and ticks), which
    // sit in the corner on top of it.
    final double reserve = mine ? 76 : 52;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      decoration: BoxDecoration(color: _bubbleFill(p, mine), borderRadius: radius),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ?quote,
          Directionality(
            textDirection: directionOfText(text) ?? Directionality.of(context),
            child: Stack(
              children: <Widget>[
                Text.rich(
                  TextSpan(
                    children: <InlineSpan>[
                      TextSpan(text: text),
                      WidgetSpan(child: SizedBox(width: reserve, height: 12)),
                    ],
                  ),
                  style: context.tBodyLg.copyWith(color: ink, height: 1.35),
                ),
                PositionedDirectional(
                  end: 0,
                  bottom: 0,
                  child: MessageMeta(
                    message: message,
                    mine: mine,
                    color: ink.withValues(alpha: 0.75),
                    readColor: ink,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ImageBubble extends StatelessWidget {
  const _ImageBubble({required this.message, required this.mine, required this.radius, required this.quote});

  final ChatMessage message;
  final bool mine;
  final BorderRadiusDirectional radius;
  final Widget? quote;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final Color ink = _bubbleInk(p, mine);
    final String caption = message.text;
    return Container(
      width: 246,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: _bubbleFill(p, mine), borderRadius: radius),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (quote != null) Padding(padding: const EdgeInsets.fromLTRB(6, 6, 6, 0), child: quote),
          UiPressable(
            onTap: () => openPhoto(context, file: message.media, caption: caption),
            semanticLabel: context.t('صورة', 'Photo'),
            builder: (BuildContext context, Set<WidgetState> s) => ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: AspectRatio(
                aspectRatio: (message.media?.ratio ?? 4 / 3).clamp(0.75, 1.8),
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    if (context.app.chat.photoOf(message) case final OutgoingFile photo)
                      Image.memory(photo.bytes, fit: BoxFit.cover)
                    else
                      MediaPicture(file: message.media),
                    if (caption.isEmpty)
                      PositionedDirectional(
                        end: 6,
                        bottom: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0x99000000),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: MessageMeta(
                            message: message,
                            mine: mine,
                            color: const Color(0xCCFFFFFF),
                            readColor: const Color(0xFFFFFFFF),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (caption.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(9, 7, 9, 3),
              child: Directionality(
                textDirection: directionOfText(caption) ?? Directionality.of(context),
                child: Text(caption, style: context.tBodyLg.copyWith(color: ink, height: 1.35)),
              ),
            ),
          if (caption.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 9, bottom: 4),
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: MessageMeta(
                  message: message,
                  mine: mine,
                  color: ink.withValues(alpha: 0.75),
                  readColor: ink,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A card and, under it, the time (cards have no bubble to hold it).
class _CardWithMeta extends StatelessWidget {
  const _CardWithMeta({required this.mine, required this.message, required this.child});

  final bool mine;
  final ChatMessage message;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        child,
        const SizedBox(height: 3),
        MessageMeta(
          message: message,
          mine: mine,
          color: context.ui.mutedForeground,
          readColor: context.ui.primaryInk,
        ),
      ],
    );
  }
}

class _DeletedBubble extends StatelessWidget {
  const _DeletedBubble({required this.radius});

  final BorderRadiusDirectional radius;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        border: Border.all(color: p.border),
        borderRadius: radius,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.block_flipped, size: 14, color: p.mutedForeground),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              context.t('تم حذف هذه الرسالة', 'This message was deleted'),
              style: context.tMutedSm.copyWith(fontStyle: FontStyle.italic),
            ),
          ),
        ],
      ),
    );
  }
}

/// The message being answered, quoted at the top of the reply.
class _ReplyQuote extends StatelessWidget {
  const _ReplyQuote({required this.original, required this.mine});

  final ChatMessage original;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final Color ink = _bubbleInk(p, mine);
    final String who = original.senderId == app.auth.myId
        ? context.t('أنت', 'You')
        : app.directory.user(original.senderId).displayName(arabic: context.isArabic);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsetsDirectional.fromSTEB(8, 5, 8, 5),
      decoration: BoxDecoration(
        color: const Color(0xFF000000).withValues(alpha: mine ? 0.16 : 0.18),
        borderRadius: BorderRadius.circular(8),
        border: BorderDirectional(start: BorderSide(color: ink.withValues(alpha: 0.75), width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            who,
            style: TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w800),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            messageSummary(context, original),
            style: TextStyle(color: ink.withValues(alpha: 0.85), fontSize: 12.5),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// "Not sent": send it again, or drop it.
class _Unsent extends StatelessWidget {
  const _Unsent({required this.thread, required this.message});

  final ChatThread thread;
  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final ChatController chat = context.app.chat;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          Text(
            context.t('لم تُرسل', 'Not sent'),
            style: context.tMutedSm.copyWith(color: context.appColors.error.color),
          ),
          UiButton(
            label: context.t('إعادة الإرسال', 'Try again'),
            icon: Icons.refresh_rounded,
            variant: UiButtonVariant.outline,
            size: UiButtonSize.sm,
            onPressed: () => chat.retry(thread.id, message),
          ),
          UiButton(
            label: context.t('حذف', 'Remove'),
            variant: UiButtonVariant.ghost,
            size: UiButtonSize.sm,
            onPressed: () => chat.discard(thread.id, message),
          ),
        ],
      ),
    );
  }
}

/// The emoji people reacted with, under the bubble. Tap one to add or
/// remove yours.
class _Reactions extends StatelessWidget {
  const _Reactions({required this.message, required this.myId, required this.onReact});

  final ChatMessage message;
  final String myId;
  final ValueChanged<String> onReact;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        children: <Widget>[
          for (final MapEntry<String, List<String>> e in message.reactions.entries)
            UiPressable(
              onTap: () => onReact(e.key),
              semanticLabel: '${e.key} ${e.value.length}',
              builder: (BuildContext context, Set<WidgetState> s) {
                final bool mineOn = e.value.contains(myId);
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: mineOn ? p.primary.withValues(alpha: 0.28) : p.muted,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: mineOn ? p.primaryInk : p.border),
                  ),
                  child: Text(
                    e.value.length > 1 ? '${e.key} ${e.value.length}' : e.key,
                    style: const TextStyle(fontSize: 13),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

/// The time, and for my own messages how far they got: a clock while
/// sending, one tick when sent, two when delivered, two bright ones when read.
class MessageMeta extends StatelessWidget {
  const MessageMeta({
    super.key,
    required this.message,
    required this.mine,
    required this.color,
    this.readColor,
  });

  final ChatMessage message;
  final bool mine;
  final Color color;

  /// The two ticks of a read message; [color] when null.
  final Color? readColor;

  @override
  Widget build(BuildContext context) {
    final MessageStatus status = message.status;
    final IconData icon = switch (status) {
      MessageStatus.sending => Icons.schedule_rounded,
      MessageStatus.failed => Icons.error_outline_rounded,
      MessageStatus.sent => Icons.done_rounded,
      MessageStatus.delivered || MessageStatus.read => Icons.done_all_rounded,
    };
    final String label = switch (status) {
      MessageStatus.sending => context.t('قيد الإرسال', 'Sending'),
      MessageStatus.failed => context.t('لم تُرسل', 'Not sent'),
      MessageStatus.sent => context.t('أُرسلت', 'Sent'),
      MessageStatus.delivered => context.t('وصلت', 'Delivered'),
      MessageStatus.read => context.t('قُرئت', 'Read'),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(context.fmtClock(message.at), style: TextStyle(color: color, fontSize: 11, height: 1)),
        if (mine) ...<Widget>[
          const SizedBox(width: 3),
          Semantics(
            label: label,
            child: Icon(icon, size: 14, color: status == MessageStatus.read ? (readColor ?? color) : color),
          ),
        ],
      ],
    );
  }
}
