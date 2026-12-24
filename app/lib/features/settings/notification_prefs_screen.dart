import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';

/// How many of the five alert types are on, for the line under "Notifications"
/// in Settings.
int enabledAlerts(AccountSettings s) => <bool>[
  s.pushLikes,
  s.pushComments,
  s.pushMatches,
  s.pushBookings,
  s.pushNews,
].where((bool on) => on).length;

/// Which alerts reach you as push notifications.
class NotificationPrefsScreen extends StatelessWidget {
  const NotificationPrefsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    Widget card(List<Widget> rows) => UiCard(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: <Widget>[
          for (int i = 0; i < rows.length; i++) ...<Widget>[
            if (i > 0) Divider(height: 1, color: p.border),
            rows[i],
          ],
        ],
      ),
    );
    return Scaffold(
      appBar: UiAppBar(title: context.t('الإشعارات', 'Notifications')),
      body: Watch(
        on: <Listenable>[app.auth],
        builder: (BuildContext context) {
          final AccountSettings s = app.auth.settings;
          return UiMaxWidth(
            maxWidth: 640,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: <Widget>[
                Text(
                  context.t(
                    'اختر ما يصلك كتنبيه على جهازك. قائمة الإشعارات داخل التطبيق تعرض كل شيء دائماً.',
                    'Choose what reaches you as an alert on your device. The list inside the app always shows everything.',
                  ),
                  style: context.tMuted,
                ),
                UiSectionHeader(
                  title: context.t('التفاعل', 'Social'),
                  padding: const EdgeInsets.fromLTRB(0, 20, 0, 10),
                ),
                card(<Widget>[
                  UiSwitchTile(
                    icon: Icons.favorite_border_rounded,
                    title: context.t('الإعجابات والمتابعات', 'Likes and new followers'),
                    value: s.pushLikes,
                    onChanged: (bool v) =>
                        app.auth.changeSettings(s.copyWith(pushLikes: v), <String, dynamic>{'push_likes': v}),
                  ),
                  UiSwitchTile(
                    icon: Icons.mode_comment_outlined,
                    title: context.t('التعليقات والإشارات', 'Comments and mentions'),
                    value: s.pushComments,
                    onChanged: (bool v) => app.auth.changeSettings(
                      s.copyWith(pushComments: v),
                      <String, dynamic>{'push_comments': v},
                    ),
                  ),
                ]),
                UiSectionHeader(
                  title: context.t('اللعب', 'Play'),
                  padding: const EdgeInsets.fromLTRB(0, 20, 0, 10),
                ),
                card(<Widget>[
                  UiSwitchTile(
                    icon: Icons.sports_soccer_rounded,
                    title: context.t('المباريات والتحديات', 'Matches and challenges'),
                    subtitle: context.t(
                      'دعوات، طلبات انضمام، ونتائج بانتظار موافقتك.',
                      'Invites, join requests and results waiting for you.',
                    ),
                    value: s.pushMatches,
                    onChanged: (bool v) => app.auth.changeSettings(
                      s.copyWith(pushMatches: v),
                      <String, dynamic>{'push_matches': v},
                    ),
                  ),
                  UiSwitchTile(
                    icon: Icons.event_available_outlined,
                    title: context.t('الحجوزات والمدفوعات', 'Bookings and payments'),
                    subtitle: context.t(
                      'تأكيد الحجز، التذكير قبل الموعد، والاسترداد.',
                      'Confirmations, reminders before kick-off and refunds.',
                    ),
                    value: s.pushBookings,
                    onChanged: (bool v) => app.auth.changeSettings(
                      s.copyWith(pushBookings: v),
                      <String, dynamic>{'push_bookings': v},
                    ),
                  ),
                ]),
                UiSectionHeader(
                  title: context.t('من أجدابيا بلاي', 'From AjdabiyaPlay'),
                  padding: const EdgeInsets.fromLTRB(0, 20, 0, 10),
                ),
                card(<Widget>[
                  UiSwitchTile(
                    icon: Icons.campaign_outlined,
                    title: context.t('الأخبار والعروض', 'News and offers'),
                    subtitle: context.t(
                      'بطولات جديدة وملاعب جديدة وعروض.',
                      'New tournaments, new pitches and offers.',
                    ),
                    value: s.pushNews,
                    onChanged: (bool v) =>
                        app.auth.changeSettings(s.copyWith(pushNews: v), <String, dynamic>{'push_news': v}),
                  ),
                ]),
              ],
            ),
          );
        },
      ),
    );
  }
}
