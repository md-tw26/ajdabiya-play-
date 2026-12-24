import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/misc_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/notifications/notification_actions.dart';
import 'package:ajdabiya_play/shared/widgets/brand_mark.dart';

IconData notificationIcon(NotifKind k) => switch (k) {
  NotifKind.like => Icons.favorite_rounded,
  NotifKind.comment => Icons.mode_comment_rounded,
  NotifKind.follow => Icons.person_add_alt_1_rounded,
  NotifKind.mention => Icons.alternate_email_rounded,
  NotifKind.challenge => Icons.sports_mma_rounded,
  NotifKind.joinRequest => Icons.group_add_rounded,
  NotifKind.booking => Icons.event_available_rounded,
  NotifKind.match => Icons.sports_soccer_rounded,
  NotifKind.tournament => Icons.emoji_events_rounded,
  NotifKind.system => Icons.campaign_rounded,
};

/// One notification: who it is from, what happened, when, and (for a
/// challenge or a join request) Accept and Decline.
class NotificationTile extends StatefulWidget {
  const NotificationTile({super.key, required this.n});

  final AppNotification n;

  @override
  State<NotificationTile> createState() => _NotificationTileState();
}

class _NotificationTileState extends State<NotificationTile> {
  /// The answer on its way: true for Accept.
  bool? _sending;

  Future<void> _answer({required bool accept}) async {
    if (_sending != null) {
      return;
    }
    setState(() => _sending = accept);
    await answerNotification(context, widget.n, accept: accept);
    if (mounted) {
      setState(() => _sending = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppNotification n = widget.n;
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final AppColors c = context.appColors;
    final UserProfile? actor = n.actorId == null ? null : app.directory.find(n.actorId!);
    final bool fromTeam = n.kind == NotifKind.system || actor == null;
    final String? name = n.kind == NotifKind.system ? null : actor?.displayName(arabic: context.isArabic);
    final String text = context.bi(n.text);
    final bool open = n.actionable && n.resolved == null;
    final String label = name == null ? text : '$name $text';

    final Widget tile = UiPressable(
      onTap: () => openNotification(context, n),
      semanticLabel: '${n.read ? '' : '${context.t('جديد', 'New')}. '}$label',
      builder: (BuildContext context, Set<WidgetState> s) => Container(
        color: !n.read
            ? p.accent.withValues(alpha: p.dark ? 0.55 : 0.7)
            : (s.contains(WidgetState.hovered) ? p.accent.withValues(alpha: 0.4) : null),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: 50,
              height: 50,
              child: Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  if (fromTeam)
                    const BrandMark(size: 46)
                  else
                    UiAvatar(
                      name: actor.displayName(arabic: context.isArabic),
                      photo: actor.photo,
                      seed: actor.id,
                      size: 46,
                    ),
                  PositionedDirectional(
                    bottom: -2,
                    end: -4,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: p.background,
                        shape: BoxShape.circle,
                        border: Border.all(color: p.border),
                      ),
                      child: Icon(
                        notificationIcon(n.kind),
                        size: 12,
                        color: n.kind == NotifKind.like ? c.like : p.foreground,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text.rich(
                    TextSpan(
                      children: <InlineSpan>[
                        if (name != null)
                          TextSpan(
                            text: '$name ',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        TextSpan(text: text),
                      ],
                    ),
                    style: context.tBody.copyWith(fontWeight: n.read ? FontWeight.w400 : FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(context.fmtAgo(n.at), style: context.tMutedSm),
                  if (n.actionable) ...<Widget>[
                    const SizedBox(height: 10),
                    if (open)
                      Row(
                        children: <Widget>[
                          UiButton(
                            label: context.t('قبول', 'Accept'),
                            size: UiButtonSize.sm,
                            loading: _sending ?? false,
                            onPressed: () => _answer(accept: true),
                          ),
                          const SizedBox(width: 8),
                          UiButton(
                            label: context.t('رفض', 'Decline'),
                            size: UiButtonSize.sm,
                            variant: UiButtonVariant.outline,
                            loading: _sending == false,
                            onPressed: () => _answer(accept: false),
                          ),
                        ],
                      )
                    else
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: UiBadge(
                          n.resolved == true
                              ? context.t('تم القبول', 'Accepted')
                              : context.t('تم الرفض', 'Declined'),
                          variant: n.resolved == true ? UiBadgeVariant.success : UiBadgeVariant.secondary,
                          dense: true,
                        ),
                      ),
                  ],
                ],
              ),
            ),
            if (!n.read) ...<Widget>[
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(color: c.badge, shape: BoxShape.circle),
                ),
              ),
            ],
            if (context.isWide && !open) ...<Widget>[
              const SizedBox(width: 4),
              UiIconButton(
                icon: Icons.close_rounded,
                tooltip: context.t('إزالة', 'Remove'),
                size: UiButtonSize.sm,
                onPressed: () => app.notifications.remove(n),
              ),
            ],
          ],
        ),
      ),
    );

    if (open) {
      return tile;
    }
    return Dismissible(
      key: ValueKey<String>('dismiss_${n.id}'),
      onDismissed: (DismissDirection d) => app.notifications.remove(n),
      background: _swipeBackground(context, AlignmentDirectional.centerStart),
      secondaryBackground: _swipeBackground(context, AlignmentDirectional.centerEnd),
      child: tile,
    );
  }

  Widget _swipeBackground(BuildContext context, AlignmentGeometry align) {
    final AppColors c = context.appColors;
    return Container(
      color: c.error.solid,
      alignment: align,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Icon(Icons.delete_outline_rounded, color: c.error.onSolid),
    );
  }
}
