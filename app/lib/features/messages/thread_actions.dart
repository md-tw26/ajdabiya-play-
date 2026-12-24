import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/chat_models.dart';

/// What can be done to a whole conversation: pin it, mute it, mark it unread,
/// or remove it from the inbox. Opens on long press, or from the "more"
/// button on wide screens.
Future<void> showThreadActions(BuildContext context, ChatThread thread, {VoidCallback? onDeleted}) {
  final AppState app = context.app;
  final String title = app.chat.titleOf(thread, arabic: context.isArabic);
  return showUiSheet<void>(
    context,
    title: title,
    padding: const EdgeInsetsDirectional.fromSTEB(0, 6, 0, 12),
    builder: (BuildContext ctx) {
      final UiPalette p = ctx.ui;
      void close() => Navigator.of(ctx).pop();
      Widget icon(IconData data) => Icon(data, size: 20, color: p.mutedForeground);

      Future<void> remove() async {
        close();
        final bool sure = await showUiConfirm(
          context,
          title: context.t('حذف المحادثة؟', 'Delete this conversation?'),
          description: context.t(
            'ستختفي من قائمتك فقط، ولن تتأثر نسخة الطرف الآخر.',
            'It disappears from your list only. The other side keeps theirs.',
          ),
          confirmLabel: context.t('حذف', 'Delete'),
          cancelLabel: context.t('إلغاء', 'Cancel'),
          destructive: true,
        );
        if (!sure || !context.mounted) {
          return;
        }
        app.chat.deleteThread(thread.id);
        onDeleted?.call();
        UiToast.success(context.t('تم حذف المحادثة', 'Conversation deleted'));
      }

      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (thread.isRequest) ...<Widget>[
            UiItem(
              leading: icon(Icons.check_circle_outline_rounded),
              title: context.t('قبول الطلب', 'Accept request'),
              onTap: () {
                app.chat.acceptRequest(thread.id);
                close();
                UiToast.success(context.t('تم قبول الطلب', 'Request accepted'));
              },
            ),
          ] else ...<Widget>[
            UiItem(
              leading: icon(thread.pinned ? Icons.push_pin_outlined : Icons.push_pin_rounded),
              title: thread.pinned
                  ? context.t('إلغاء التثبيت', 'Unpin')
                  : context.t('تثبيت في الأعلى', 'Pin to top'),
              onTap: () {
                app.chat.togglePin(thread.id);
                close();
              },
            ),
            UiItem(
              leading: icon(
                thread.muted ? Icons.notifications_active_outlined : Icons.notifications_off_outlined,
              ),
              title: thread.muted
                  ? context.t('إلغاء الكتم', 'Unmute')
                  : context.t('كتم الإشعارات', 'Mute notifications'),
              onTap: () {
                app.chat.toggleMute(thread.id);
                close();
              },
            ),
            UiItem(
              leading: icon(
                thread.unread > 0 ? Icons.mark_chat_read_outlined : Icons.mark_chat_unread_outlined,
              ),
              title: thread.unread > 0
                  ? context.t('تحديد كمقروءة', 'Mark as read')
                  : context.t('تحديد كغير مقروءة', 'Mark as unread'),
              onTap: () {
                if (thread.unread > 0) {
                  app.chat.markRead(thread.id);
                } else {
                  app.chat.markUnread(thread.id);
                }
                close();
              },
            ),
          ],
          const UiSeparator(),
          UiItem(
            leading: Icon(
              thread.isRequest ? Icons.block_rounded : Icons.delete_outline_rounded,
              size: 20,
              color: ctx.appColors.error.color,
            ),
            title: thread.isRequest
                ? context.t('رفض وحذف', 'Decline and delete')
                : context.t('حذف المحادثة', 'Delete conversation'),
            destructive: true,
            onTap: remove,
          ),
        ],
      );
    },
  );
}
