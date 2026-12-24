import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/chat_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';

/// Shown instead of the composer when the first message came from someone
/// you do not follow: accept, delete, or block before you can answer.
class RequestBar extends StatelessWidget {
  const RequestBar({super.key, required this.thread, required this.otherId, required this.onGone});

  final ChatThread thread;
  final String otherId;

  /// The request was deleted or the sender blocked: leave the screen.
  final VoidCallback onGone;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UserProfile user = app.directory.user(otherId);
    final String name = user.displayName(arabic: context.isArabic);
    return UiStickyBar(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            context.t('$name يريد مراسلتك', '$name wants to message you'),
            style: context.tLabel,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            context.t(
              'لن يعرف أنك قرأت رسالته حتى تقبل.',
              'They will not know you read it until you accept.',
            ),
            style: context.tMutedSm,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: UiButton(
                  label: context.t('حذف', 'Delete'),
                  variant: UiButtonVariant.outline,
                  expand: true,
                  onPressed: () {
                    app.chat.deleteThread(thread.id);
                    onGone();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: UiButton(
                  label: context.t('حظر', 'Block'),
                  variant: UiButtonVariant.outline,
                  expand: true,
                  onPressed: () async {
                    final bool sure = await showUiConfirm(
                      context,
                      title: context.t('حظر $name؟', 'Block $name?'),
                      description: context.t(
                        'لن يستطيع مراسلتك، ولن يظهر لك في الاقتراحات.',
                        'They will not be able to message you or show up in suggestions.',
                      ),
                      confirmLabel: context.t('حظر', 'Block'),
                      cancelLabel: context.t('إلغاء', 'Cancel'),
                      destructive: true,
                    );
                    if (!sure) {
                      return;
                    }
                    app.social.block(otherId);
                    app.chat.deleteThread(thread.id);
                    onGone();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: UiButton(
                  label: context.t('قبول', 'Accept'),
                  expand: true,
                  onPressed: () {
                    app.chat.acceptRequest(thread.id);
                    UiToast.success(context.t('تم قبول الطلب', 'Request accepted'));
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Shown instead of the composer for someone you blocked.
class BlockedBar extends StatelessWidget {
  const BlockedBar({super.key, required this.otherId});

  final String otherId;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final String name = app.directory.user(otherId).displayName(arabic: context.isArabic);
    return UiStickyBar(
      child: Row(
        children: <Widget>[
          Icon(Icons.block_rounded, size: 20, color: context.ui.mutedForeground),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              context.t(
                'حظرت $name. لا يمكنكما تبادل الرسائل.',
                'You blocked $name. You cannot message each other.',
              ),
              style: context.tMuted,
            ),
          ),
          const SizedBox(width: 8),
          UiButton(
            label: context.t('إلغاء الحظر', 'Unblock'),
            variant: UiButtonVariant.outline,
            size: UiButtonSize.sm,
            onPressed: () {
              app.social.unblock(otherId);
              UiToast.success(context.t('أُلغي الحظر', 'Unblocked'));
            },
          ),
        ],
      ),
    );
  }
}
