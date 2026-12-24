import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/logic/notification_rules.dart';
import 'package:ajdabiya_play/data/models/misc_models.dart';
import 'package:ajdabiya_play/features/notifications/notification_tile.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';

/// Everything that happened around you: likes, comments, follows, challenges,
/// join requests, bookings, results. Grouped by day, filterable, with Accept
/// and Decline where an answer is needed.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  NotifFilter _filter = NotifFilter.all;

  String _label(BuildContext context, NotifFilter f) => switch (f) {
    NotifFilter.all => context.t('الكل', 'All'),
    NotifFilter.unread => context.t('غير المقروءة', 'Unread'),
    NotifFilter.social => context.t('التفاعل', 'Social'),
    NotifFilter.play => context.t('اللعب', 'Play'),
  };

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    return Watch(
      on: <Listenable>[app.notifications, app.directory, app.social],
      builder: (BuildContext context) {
        final List<AppNotification> all = app.notifications.items;
        final List<AppNotification> shown = all
            .where((AppNotification n) => matchesFilter(n, _filter))
            .toList();
        final int unread = app.notifications.unread;
        final List<NotifDay> days = groupByDay(shown);
        return Scaffold(
          appBar: UiAppBar(
            title: context.t('الإشعارات', 'Notifications'),
            actions: <Widget>[
              UiIconButton(
                icon: Icons.done_all_rounded,
                tooltip: context.t('تعليم الكل كمقروء', 'Mark all as read'),
                onPressed: unread == 0
                    ? null
                    : () {
                        app.notifications.markAllRead();
                        UiToast.success(context.t('تم تعليم الكل كمقروء', 'All marked as read'));
                      },
              ),
            ],
          ),
          body: UiMaxWidth(
            maxWidth: 680,
            child: Column(
              children: <Widget>[
                const SizedBox(height: 12),
                UiChipRow<NotifFilter>(
                  values: NotifFilter.values,
                  labelOf: (NotifFilter f) => _label(context, f),
                  selected: _filter,
                  onSelected: (NotifFilter f) => setState(() => _filter = f),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: LoadGate(
                    load: app.notifications.list,
                    retry: app.notifications.load,
                    skeleton: const ListSkeleton(rows: 8),
                    builder: (BuildContext context) => RefreshIndicator(
                      onRefresh: app.notifications.load,
                      child: shown.isEmpty
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: <Widget>[
                                UiEmpty(
                                  icon: Icons.notifications_none_rounded,
                                  title: _filter == NotifFilter.unread
                                      ? context.t('لا إشعارات غير مقروءة', 'You are all caught up')
                                      : context.t('لا إشعارات بعد', 'No notifications yet'),
                                  description: _filter == NotifFilter.unread
                                      ? context.t('قرأت كل شيء. أحسنت!', 'You have read everything.')
                                      : context.t(
                                          'ستظهر هنا الإعجابات والتعليقات والتحديات والحجوزات.',
                                          'Likes, comments, challenges and bookings show up here.',
                                        ),
                                ),
                                NextPage(list: app.notifications.list, more: app.notifications.more),
                              ],
                            )
                          : ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.only(bottom: 24),
                              children: <Widget>[
                                for (final NotifDay d in days) ...<Widget>[
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                                    child: Text(
                                      context.fmtDay(d.day),
                                      style: context.tLabel.copyWith(color: p.mutedForeground),
                                    ),
                                  ),
                                  for (final AppNotification n in d.items) ...<Widget>[
                                    NotificationTile(key: ValueKey<String>(n.id), n: n),
                                    Divider(height: 1, color: p.border),
                                  ],
                                ],
                                NextPage(list: app.notifications.list, more: app.notifications.more),
                              ],
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
