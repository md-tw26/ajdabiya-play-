import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/chat_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/messages/inbox_widgets.dart' show ThreadAvatar;
import 'package:ajdabiya_play/features/support/report_sheet.dart';

/// Everything about a conversation in one sheet: who is in it, a way to the
/// person, team or match behind it, mute, block, report, delete.
Future<void> showChatInfo(BuildContext context, String threadId) {
  return showUiSheet<void>(
    context,
    padding: const EdgeInsets.only(bottom: 12),
    builder: (BuildContext ctx) => _InfoBody(threadId: threadId, host: context),
  );
}

class _InfoBody extends StatelessWidget {
  const _InfoBody({required this.threadId, required this.host});

  final String threadId;

  /// The chat screen's context: screens opened from here are pushed on it
  /// after the sheet has closed.
  final BuildContext host;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.chat, app.social, app.directory],
      builder: (BuildContext context) {
        final ChatThread? t = app.chat.thread(threadId);
        if (t == null) {
          return const SizedBox(height: 120);
        }
        final UiPalette p = context.ui;
        final String title = app.chat.titleOf(t, arabic: context.isArabic);
        final String? other = app.chat.otherId(t);
        final UserProfile person = app.directory.user(other ?? '');
        final bool group = t.kind == ChatKind.team || t.kind == ChatKind.match;
        final bool blocked = other != null && app.social.isBlocked(other);
        void close() => Navigator.of(context).pop();
        Widget icon(IconData data, {Color? color}) => Icon(data, size: 20, color: color ?? p.mutedForeground);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
              child: Column(
                children: <Widget>[
                  ThreadAvatar(thread: t, size: 76),
                  const SizedBox(height: 12),
                  Text(title, style: context.tH3, textAlign: TextAlign.center),
                  const SizedBox(height: 2),
                  Text(_line(context, t, person), style: context.tMuted, textAlign: TextAlign.center),
                ],
              ),
            ),
            const UiSeparator(),
            if (t.kind == ChatKind.direct && other != null)
              UiItem(
                leading: icon(Icons.person_outline_rounded),
                title: context.t('عرض الملف الشخصي', 'View profile'),
                showChevron: true,
                onTap: () {
                  close();
                  openProfile(host, other);
                },
              ),
            if (t.kind == ChatKind.team && t.refId != null)
              UiItem(
                leading: icon(Icons.shield_outlined),
                title: context.t('صفحة الفريق', 'Team page'),
                showChevron: true,
                onTap: () {
                  close();
                  openTeam(host, t.refId!);
                },
              ),
            if (t.kind == ChatKind.match && t.refId != null)
              UiItem(
                leading: icon(Icons.sports_soccer_outlined),
                title: context.t('صفحة المباراة', 'Match page'),
                showChevron: true,
                onTap: () {
                  close();
                  openMatch(host, t.refId!);
                },
              ),
            UiItem(
              leading: icon(t.muted ? Icons.notifications_off_outlined : Icons.notifications_none_rounded),
              title: context.t('كتم الإشعارات', 'Mute notifications'),
              trailing: UiSwitch(value: t.muted, onChanged: (_) => app.chat.toggleMute(t.id)),
              onTap: () => app.chat.toggleMute(t.id),
            ),
            if (group) ...<Widget>[
              UiSectionHeader(
                title: context.t('الأعضاء (${t.participants.length})', 'Members (${t.participants.length})'),
              ),
              for (final String id in t.participants)
                _Member(
                  user: app.directory.user(id),
                  isMe: id == app.auth.myId,
                  online: app.chat.isOnline(id),
                  onTap: () {
                    close();
                    openProfile(host, id);
                  },
                ),
            ],
            const UiSeparator(margin: EdgeInsets.only(top: 8)),
            if (t.kind == ChatKind.direct && other != null) ...<Widget>[
              UiItem(
                leading: icon(
                  blocked ? Icons.lock_open_rounded : Icons.block_rounded,
                  color: blocked ? null : context.appColors.error.color,
                ),
                title: blocked
                    ? context.t(
                        'إلغاء حظر ${person.displayName(arabic: true)}',
                        'Unblock ${person.displayName(arabic: false)}',
                      )
                    : context.t(
                        'حظر ${person.displayName(arabic: true)}',
                        'Block ${person.displayName(arabic: false)}',
                      ),
                destructive: !blocked,
                onTap: () {
                  if (blocked) {
                    app.social.unblock(other);
                    UiToast.success(context.t('أُلغي الحظر', 'Unblocked'));
                  } else {
                    app.social.block(other);
                    UiToast.info(context.t('تم الحظر', 'Blocked'));
                  }
                },
              ),
              UiItem(
                leading: icon(Icons.flag_outlined),
                title: context.t('الإبلاغ عن اللاعب', 'Report player'),
                onTap: () {
                  close();
                  showReportSheet(
                    host,
                    target: context.t('هذا اللاعب', 'this player'),
                    targetType: 'user',
                    targetId: other,
                  );
                },
              ),
            ],
            UiItem(
              leading: icon(Icons.delete_outline_rounded, color: context.appColors.error.color),
              title: context.t('حذف المحادثة', 'Delete conversation'),
              destructive: true,
              onTap: () async {
                final String question = context.t('حذف المحادثة؟', 'Delete this conversation?');
                final String detail = context.t(
                  'ستختفي من قائمتك فقط.',
                  'It disappears from your list only.',
                );
                final String yes = context.t('حذف', 'Delete');
                final String no = context.t('إلغاء', 'Cancel');
                final String done = context.t('تم حذف المحادثة', 'Conversation deleted');
                close();
                final bool sure = await showUiConfirm(
                  host,
                  title: question,
                  description: detail,
                  confirmLabel: yes,
                  cancelLabel: no,
                  destructive: true,
                );
                if (!sure || !host.mounted) {
                  return;
                }
                app.chat.deleteThread(t.id);
                UiToast.success(done);
                if (!host.isWide) {
                  Navigator.of(host).maybePop();
                }
              },
            ),
          ],
        );
      },
    );
  }

  String _line(BuildContext context, ChatThread t, UserProfile person) {
    switch (t.kind) {
      case ChatKind.direct:
        return '@${person.username} · ${context.bi(person.position.label)}';
      case ChatKind.system:
        return context.t('الدعم الرسمي لأجدابيا بلاي', 'Official AjdabiyaPlay support');
      case ChatKind.team:
        return context.t('محادثة الفريق', 'Team chat');
      case ChatKind.match:
        return context.t('محادثة المباراة', 'Match chat');
    }
  }
}

class _Member extends StatelessWidget {
  const _Member({required this.user, required this.isMe, required this.online, required this.onTap});

  final UserProfile user;
  final bool isMe;
  final bool online;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return UiItem(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: UiAvatar(
        name: user.displayName(arabic: context.isArabic),
        photo: user.photo,
        seed: user.id,
        size: 38,
        online: online,
      ),
      title: user.displayName(arabic: context.isArabic),
      subtitle: '${context.bi(user.position.label)} · ${context.bi(user.district)}',
      trailing: isMe ? UiBadge(context.t('أنت', 'You'), dense: true) : null,
      onTap: onTap,
    );
  }
}
