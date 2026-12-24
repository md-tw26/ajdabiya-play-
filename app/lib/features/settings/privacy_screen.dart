import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/state/auth_controller.dart';

String messagePolicyLabel(BuildContext context, MessagePolicy m) => switch (m) {
  MessagePolicy.everyone => context.t('الجميع', 'Everyone'),
  MessagePolicy.followers => context.t('من أتابعهم', 'People I follow'),
  MessagePolicy.nobody => context.t('لا أحد', 'Nobody'),
};

/// Who sees your profile, stats and status, who can message you, and the
/// players you have blocked.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    return Scaffold(
      appBar: UiAppBar(title: context.t('الخصوصية والأمان', 'Privacy and safety')),
      body: Watch(
        on: <Listenable>[app.auth, app.social],
        builder: (BuildContext context) {
          final AccountSettings s = app.auth.settings;
          return UiMaxWidth(
            maxWidth: 640,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: <Widget>[
                UiSectionHeader(
                  title: context.t('ملفك', 'Your profile'),
                  padding: const EdgeInsets.fromLTRB(0, 20, 0, 10),
                ),
                UiCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: <Widget>[
                      UiSwitchTile(
                        icon: Icons.lock_outline_rounded,
                        title: context.t('حساب خاص', 'Private account'),
                        subtitle: context.t(
                          'لا يتابعك ولا يرى منشوراتك إلا من توافق عليه.',
                          'Only people you approve can follow you and see your posts.',
                        ),
                        value: s.privateAccount,
                        onChanged: (bool v) => app.auth.changeSettings(
                          s.copyWith(privateAccount: v),
                          <String, dynamic>{'private_account': v},
                        ),
                      ),
                      Divider(height: 1, color: p.border),
                      UiSwitchTile(
                        icon: Icons.circle_outlined,
                        title: context.t('إظهار حالة الاتصال', 'Show when I am online'),
                        subtitle: context.t(
                          'النقطة الخضراء بجانب صورتك.',
                          'The green dot next to your picture.',
                        ),
                        value: s.showOnline,
                        onChanged: (bool v) => app.auth.changeSettings(
                          s.copyWith(showOnline: v),
                          <String, dynamic>{'show_online': v},
                        ),
                      ),
                      Divider(height: 1, color: p.border),
                      UiSwitchTile(
                        icon: Icons.query_stats_rounded,
                        title: context.t('إظهار إحصائياتي', 'Show my stats'),
                        subtitle: context.t(
                          'بطاقتك وأرقامك وشاراتك للاعبين الآخرين.',
                          'Your card, numbers and badges to other players.',
                        ),
                        value: s.showStats,
                        onChanged: (bool v) => app.auth.changeSettings(
                          s.copyWith(showStats: v),
                          <String, dynamic>{'show_stats': v},
                        ),
                      ),
                    ],
                  ),
                ),
                UiSectionHeader(
                  title: context.t('الرسائل', 'Messages'),
                  padding: const EdgeInsets.fromLTRB(0, 20, 0, 10),
                ),
                UiGroup(
                  children: <Widget>[
                    UiItem(
                      leading: Icon(Icons.chat_bubble_outline_rounded, size: 20, color: p.mutedForeground),
                      title: context.t('من يستطيع مراسلتي', 'Who can message me'),
                      subtitle: messagePolicyLabel(context, s.messagePolicy),
                      showChevron: true,
                      onTap: () => _pickPolicy(context),
                    ),
                  ],
                ),
                UiSectionHeader(
                  title: context.t('الأمان', 'Safety'),
                  padding: const EdgeInsets.fromLTRB(0, 20, 0, 10),
                ),
                UiGroup(
                  children: <Widget>[
                    UiItem(
                      leading: Icon(Icons.block_rounded, size: 20, color: p.mutedForeground),
                      title: context.t('الحسابات المحظورة', 'Blocked accounts'),
                      subtitle: app.social.blockedIds.isEmpty
                          ? context.t('لا أحد', 'Nobody')
                          : context.countOf(
                              app.social.blockedIds.length,
                              ar: ('لاعب واحد', 'لاعبان', 'لاعبين', 'لاعباً'),
                              en: ('player', 'players'),
                            ),
                      showChevron: true,
                      onTap: () => pushScreen<void>(context, const BlockedScreen()),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _pickPolicy(BuildContext context) {
    final AuthController auth = context.app.auth;
    final AccountSettings s = auth.settings;
    showUiSheet<void>(
      context,
      title: context.t('من يستطيع مراسلتي', 'Who can message me'),
      builder: (BuildContext ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final MessagePolicy m in MessagePolicy.values) ...<Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: UiOptionCard(
                selected: s.messagePolicy == m,
                title: messagePolicyLabel(ctx, m),
                subtitle: switch (m) {
                  MessagePolicy.everyone => ctx.t(
                    'رسائل الغرباء تصلك كطلبات تقبلها أو تحذفها.',
                    'Messages from strangers arrive as requests you can accept or delete.',
                  ),
                  MessagePolicy.followers => ctx.t(
                    'يراسلك من تتابعهم فقط.',
                    'Only people you follow can message you.',
                  ),
                  MessagePolicy.nobody => ctx.t(
                    'لا أحد يبدأ محادثة معك.',
                    'Nobody can start a conversation with you.',
                  ),
                },
                onTap: () {
                  auth.changeSettings(s.copyWith(messagePolicy: m), <String, dynamic>{
                    'message_policy': m.name,
                  });
                  Navigator.of(ctx).pop();
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Players you blocked, each with a way to unblock.
class BlockedScreen extends StatelessWidget {
  const BlockedScreen({super.key});

  void _unblock(BuildContext context, String userId) {
    context.app.social.unblock(userId);
    UiToast.success(context.t('أُلغي الحظر', 'Unblocked'));
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Scaffold(
      appBar: UiAppBar(title: context.t('الحسابات المحظورة', 'Blocked accounts')),
      body: LoadOnce(
        load: app.social.loadBlocked,
        child: Watch(
          on: <Listenable>[app.social, app.directory],
          builder: (BuildContext context) {
            final List<UserProfile> list = app.social.blockedIds
                .map(app.directory.user)
                .where((UserProfile u) => u.id.isNotEmpty)
                .toList();
            if (list.isEmpty) {
              return UiEmpty(
                icon: Icons.how_to_reg_rounded,
                title: context.t('لم تحظر أحداً', 'You have not blocked anyone'),
                description: context.t(
                  'من تحظره لا يستطيع مراسلتك، ولن ترى منشوراته.',
                  'Someone you block cannot message you, and you will not see their posts.',
                ),
              );
            }
            return UiMaxWidth(
              maxWidth: 640,
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: list.length,
                itemBuilder: (BuildContext context, int i) {
                  final UserProfile u = list[i];
                  return UiItem(
                    leading: UiAvatar(
                      name: u.displayName(arabic: context.isArabic),
                      photo: u.photo,
                      seed: u.id,
                      size: 44,
                    ),
                    title: u.displayName(arabic: context.isArabic),
                    subtitle: '@${u.username}',
                    trailing: UiButton(
                      label: context.t('إلغاء الحظر', 'Unblock'),
                      variant: UiButtonVariant.outline,
                      size: UiButtonSize.sm,
                      onPressed: () => _unblock(context, u.id),
                    ),
                    onTap: () => openProfile(context, u.id),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}
