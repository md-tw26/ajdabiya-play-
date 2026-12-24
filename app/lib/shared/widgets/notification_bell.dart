import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';

/// The bell with the unread count, for the top bar of a tab.
class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.notifications, app.auth],
      builder: (BuildContext context) => UiIconButton(
        icon: Icons.notifications_none_rounded,
        tooltip: context.t('الإشعارات', 'Notifications'),
        badgeCount: app.auth.isGuest ? 0 : app.notifications.unread,
        onPressed: () => openNotifications(context),
      ),
    );
  }
}
