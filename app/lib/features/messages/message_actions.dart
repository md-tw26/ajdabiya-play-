import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/chat_models.dart';
import 'package:ajdabiya_play/features/support/report_sheet.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

/// The emoji a message can be answered with.
const List<String> kReactionEmoji = <String>['👍', '❤️', '😂', '😮', '🔥', '⚽'];

/// What can be done to one message: react, reply, copy, delete (yours),
/// report (theirs). Opens on long press.
Future<void> showMessageActions(
  BuildContext context, {
  required ChatThread thread,
  required ChatMessage message,
  required ValueChanged<ChatMessage> onReply,
}) {
  final AppState app = context.app;
  final bool mine = message.senderId == app.auth.myId;
  final String? copyable = switch (message.kind) {
    MessageKind.text || MessageKind.post => message.text.trim().isEmpty ? null : message.text,
    MessageKind.image => message.text.trim().isEmpty ? null : message.text,
    _ => null,
  };
  return showUiSheet<void>(
    context,
    padding: const EdgeInsetsDirectional.fromSTEB(0, 6, 0, 12),
    builder: (BuildContext ctx) {
      final UiPalette p = ctx.ui;
      void close() => Navigator.of(ctx).pop();
      Widget icon(IconData data) => Icon(data, size: 20, color: p.mutedForeground);

      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: <Widget>[
                for (final String emoji in kReactionEmoji)
                  Expanded(
                    child: Center(
                      child: _EmojiButton(
                        emoji: emoji,
                        selected: message.reactions[emoji]?.contains(app.auth.myId) ?? false,
                        onTap: () {
                          app.chat.toggleReaction(thread.id, message.id, emoji);
                          close();
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const UiSeparator(margin: EdgeInsets.symmetric(vertical: 6)),
          UiItem(
            leading: icon(Icons.reply_rounded),
            title: context.t('رد', 'Reply'),
            onTap: () {
              close();
              onReply(message);
            },
          ),
          if (copyable != null)
            UiItem(
              leading: icon(Icons.content_copy_rounded),
              title: context.t('نسخ النص', 'Copy text'),
              onTap: () async {
                final String done = context.t('تم النسخ', 'Copied');
                await Clipboard.setData(ClipboardData(text: copyable));
                close();
                UiToast.success(done);
              },
            ),
          if (mine)
            UiItem(
              leading: Icon(Icons.delete_outline_rounded, size: 20, color: ctx.appColors.error.color),
              title: context.t('حذف الرسالة', 'Delete message'),
              destructive: true,
              onTap: () async {
                close();
                final bool sure = await showUiConfirm(
                  context,
                  title: context.t('حذف الرسالة؟', 'Delete this message?'),
                  description: context.t(
                    'ستظهر كرسالة محذوفة للجميع في هذه المحادثة.',
                    'It shows as deleted for everyone in this chat.',
                  ),
                  confirmLabel: context.t('حذف', 'Delete'),
                  cancelLabel: context.t('إلغاء', 'Cancel'),
                  destructive: true,
                );
                if (sure) {
                  app.chat.deleteMessage(thread.id, message.id);
                }
              },
            )
          else
            UiItem(
              leading: icon(Icons.flag_outlined),
              title: context.t('الإبلاغ عن الرسالة', 'Report message'),
              onTap: () {
                close();
                showReportSheet(
                  context,
                  target: context.t('هذه الرسالة', 'this message'),
                  targetType: 'message',
                  targetId: message.id,
                );
              },
            ),
        ],
      );
    },
  );
}

class _EmojiButton extends StatelessWidget {
  const _EmojiButton({required this.emoji, required this.selected, required this.onTap});

  final String emoji;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return UiPressable(
      onTap: onTap,
      semanticLabel: emoji,
      selected: selected,
      builder: (BuildContext context, Set<WidgetState> s) => AnimatedContainer(
        duration: UiMotion.fast,
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected
              ? p.primary.withValues(alpha: 0.3)
              : (s.contains(WidgetState.hovered) || s.contains(WidgetState.pressed) ? p.accent : null),
          border: selected ? Border.all(color: p.primaryInk) : null,
        ),
        child: Text(emoji, style: const TextStyle(fontSize: 24)),
      ),
    );
  }
}
