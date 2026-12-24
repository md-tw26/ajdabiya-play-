import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/auth/auth_widgets.dart' show roleIcon;
import 'package:ajdabiya_play/features/settings/close_account_sheet.dart';
import 'package:ajdabiya_play/features/settings/info_pages.dart';
import 'package:ajdabiya_play/features/settings/notification_prefs_screen.dart';
import 'package:ajdabiya_play/features/settings/password_sheet.dart';
import 'package:ajdabiya_play/features/settings/privacy_screen.dart';
import 'package:ajdabiya_play/features/settings/sessions_screen.dart';
import 'package:ajdabiya_play/shared/widgets/app_toggles.dart' show changeLanguage;
import 'package:ajdabiya_play/state/app_settings.dart';

/// Settings: account, how the app looks, notifications, privacy, help, and
/// signing out.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Scaffold(
      appBar: UiAppBar(title: context.t('الإعدادات', 'Settings')),
      body: Watch(
        on: <Listenable>[app.auth, app.directory, app.settings, app.social],
        builder: (BuildContext context) {
          final UserProfile me = app.auth.me;
          final AppSettings look = app.settings;
          final AccountSettings s = app.auth.settings;
          final UiPalette p = context.ui;
          Widget icon(IconData data) => Icon(data, size: 20, color: p.mutedForeground);
          return UiMaxWidth(
            maxWidth: 640,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
              children: <Widget>[
                UiCard(
                  onTap: () => openEditProfile(context),
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: <Widget>[
                      UiAvatar(
                        name: me.displayName(arabic: context.isArabic),
                        photo: me.photo,
                        seed: me.id,
                        size: 56,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              me.displayName(arabic: context.isArabic),
                              style: context.tTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              ltr('@${me.username}'),
                              style: context.tMuted,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      Text(context.t('تعديل', 'Edit'), style: context.tLabel.copyWith(color: p.primaryInk)),
                      Icon(Icons.chevron_right_rounded, color: p.mutedForeground),
                    ],
                  ),
                ),
                _header(context, context.t('الحساب', 'Account')),
                UiGroup(
                  children: <Widget>[
                    UiItem(
                      leading: icon(Icons.lock_outline_rounded),
                      title: context.t('تغيير كلمة المرور', 'Change password'),
                      showChevron: true,
                      onTap: () => showChangePassword(context),
                    ),
                    UiItem(
                      leading: icon(Icons.devices_rounded),
                      title: context.t('الأجهزة والجلسات', 'Devices and sessions'),
                      subtitle: context.t('أين حسابك مفتوح الآن', 'Where your account is open'),
                      showChevron: true,
                      onTap: () => pushScreen<void>(context, const SessionsScreen()),
                    ),
                    UiItem(
                      leading: icon(roleIcon(me.role)),
                      title: context.t('نوع الحساب', 'Account type'),
                      subtitle: context.bi(me.role.label),
                    ),
                    if (app.auth.account?.phone case final String phone when phone.isNotEmpty)
                      UiItem(
                        leading: icon(Icons.phone_iphone_rounded),
                        title: context.t('رقم الهاتف', 'Phone number'),
                        subtitle: ltr(phone),
                      ),
                    if (app.auth.account?.email case final String email when email.isNotEmpty)
                      UiItem(
                        leading: icon(Icons.alternate_email_rounded),
                        title: context.t('البريد الإلكتروني', 'Email'),
                        subtitle: ltr(email),
                      ),
                  ],
                ),
                _header(context, context.t('المظهر', 'Appearance')),
                UiCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(context.t('المظهر', 'Theme'), style: context.tLabel),
                      const SizedBox(height: 10),
                      UiChipRow<ThemeMode>(
                        values: const <ThemeMode>[ThemeMode.dark, ThemeMode.light, ThemeMode.system],
                        labelOf: (ThemeMode m) => switch (m) {
                          ThemeMode.dark => context.t('داكن', 'Dark'),
                          ThemeMode.light => context.t('فاتح', 'Light'),
                          ThemeMode.system => context.t('حسب الجهاز', 'System'),
                        },
                        iconOf: (ThemeMode m) => switch (m) {
                          ThemeMode.dark => Icons.dark_mode_outlined,
                          ThemeMode.light => Icons.light_mode_outlined,
                          ThemeMode.system => Icons.brightness_auto_rounded,
                        },
                        selected: look.themeMode,
                        onSelected: look.setTheme,
                        padding: EdgeInsets.zero,
                      ),
                      const SizedBox(height: 18),
                      Text(context.t('اللغة', 'Language'), style: context.tLabel),
                      const SizedBox(height: 10),
                      UiChipRow<String>(
                        values: const <String>['ar', 'en'],
                        labelOf: (String code) => code == 'ar' ? 'العربية' : 'English',
                        iconOf: (String code) => Icons.language_rounded,
                        selected: look.locale.languageCode,
                        onSelected: (String code) => changeLanguage(context, code),
                        padding: EdgeInsets.zero,
                      ),
                    ],
                  ),
                ),
                _header(context, context.t('التفضيلات', 'Preferences')),
                UiGroup(
                  children: <Widget>[
                    UiItem(
                      leading: icon(Icons.notifications_none_rounded),
                      title: context.t('الإشعارات', 'Notifications'),
                      subtitle: context.t('${enabledAlerts(s)} من 5 مفعّلة', '${enabledAlerts(s)} of 5 on'),
                      showChevron: true,
                      onTap: () => pushScreen<void>(context, const NotificationPrefsScreen()),
                    ),
                    UiItem(
                      leading: icon(Icons.shield_outlined),
                      title: context.t('الخصوصية والأمان', 'Privacy and safety'),
                      subtitle: s.privateAccount
                          ? context.t('حساب خاص', 'Private account')
                          : context.t('حساب عام', 'Public account'),
                      showChevron: true,
                      onTap: () => pushScreen<void>(context, const PrivacyScreen()),
                    ),
                  ],
                ),
                _header(context, context.t('المساعدة', 'Help')),
                UiGroup(
                  children: <Widget>[
                    UiItem(
                      leading: icon(Icons.support_agent_rounded),
                      title: context.t('المساعدة والدعم', 'Help and support'),
                      showChevron: true,
                      onTap: () => openSupport(context),
                    ),
                    UiItem(
                      leading: icon(Icons.description_outlined),
                      title: context.t('شروط الاستخدام', 'Terms of use'),
                      showChevron: true,
                      onTap: () => openInfoPage(context, InfoPage.terms),
                    ),
                    UiItem(
                      leading: icon(Icons.privacy_tip_outlined),
                      title: context.t('سياسة الخصوصية', 'Privacy policy'),
                      showChevron: true,
                      onTap: () => openInfoPage(context, InfoPage.privacy),
                    ),
                    UiItem(
                      leading: icon(Icons.info_outline_rounded),
                      title: context.t('عن أجدابيا بلاي', 'About AjdabiyaPlay'),
                      subtitle: context.t('الإصدار $kAppVersion', 'Version $kAppVersion'),
                      showChevron: true,
                      onTap: () => openInfoPage(context, InfoPage.about),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                UiButton(
                  label: context.t('تسجيل الخروج', 'Sign out'),
                  icon: Icons.logout_rounded,
                  variant: UiButtonVariant.outline,
                  expand: true,
                  onPressed: () => _signOut(context),
                ),
                const SizedBox(height: 8),
                Center(
                  child: UiButton(
                    label: context.t('حذف الحساب', 'Delete account'),
                    variant: UiButtonVariant.ghost,
                    size: UiButtonSize.sm,
                    onPressed: () => showCloseAccount(context),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _header(BuildContext context, String title) =>
      UiSectionHeader(title: title, padding: const EdgeInsets.fromLTRB(2, 24, 2, 10));

  Future<void> _signOut(BuildContext context) async {
    final AppState app = context.app;
    final String title = context.t('تسجيل الخروج؟', 'Sign out?');
    final String detail = context.t('يمكنك الدخول مجدداً في أي وقت.', 'You can sign back in at any time.');
    final String yes = context.t('تسجيل الخروج', 'Sign out');
    final String no = context.t('إلغاء', 'Cancel');
    final bool sure = await showUiConfirm(
      context,
      title: title,
      description: detail,
      confirmLabel: yes,
      cancelLabel: no,
      destructive: true,
    );
    if (sure) {
      await app.auth.signOut();
    }
  }
}
