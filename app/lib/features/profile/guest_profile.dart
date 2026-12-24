import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/features/settings/info_pages.dart';
import 'package:ajdabiya_play/shared/widgets/app_toggles.dart';

/// The Me tab for someone browsing without an account: a way in, plus the
/// language and theme switches and the help page.
class GuestProfile extends StatelessWidget {
  const GuestProfile({super.key});

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return Scaffold(
      appBar: UiAppBar(automaticallyImplyLeading: false, title: context.t('حسابي', 'Me')),
      body: UiMaxWidth(
        maxWidth: 520,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
          children: <Widget>[
            UiCard(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
              child: Column(
                children: <Widget>[
                  UiIconBox(Icons.person_outline_rounded, size: 64),
                  const SizedBox(height: 16),
                  Text(
                    context.t('أنشئ ملفك الرياضي', 'Build your football profile'),
                    style: context.tH3,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    context.t(
                      'بطاقة لاعب وإحصائيات وشارات، وانضم للمباريات والفرق واحجز ملعبك.',
                      'A player card, stats and badges. Join matches and teams and book a pitch.',
                    ),
                    style: context.tMuted,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  UiButton(
                    label: context.t('تسجيل الدخول أو إنشاء حساب', 'Sign in or create an account'),
                    variant: UiButtonVariant.gradient,
                    size: UiButtonSize.lg,
                    expand: true,
                    onPressed: () => context.app.auth.signOut(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            UiGroup(
              children: <Widget>[
                UiItem(
                  leading: Icon(Icons.language_rounded, size: 20, color: p.mutedForeground),
                  title: context.t('اللغة', 'Language'),
                  trailing: const LanguageToggle(),
                ),
                UiItem(
                  leading: Icon(Icons.palette_outlined, size: 20, color: p.mutedForeground),
                  title: context.t('المظهر', 'Theme'),
                  trailing: const ThemeToggle(),
                ),
                UiItem(
                  leading: Icon(Icons.help_outline_rounded, size: 20, color: p.mutedForeground),
                  title: context.t('المساعدة والدعم', 'Help and support'),
                  showChevron: true,
                  onTap: () => openSupport(context),
                ),
                UiItem(
                  leading: Icon(Icons.info_outline_rounded, size: 20, color: p.mutedForeground),
                  title: context.t('عن أجدابيا بلاي', 'About AjdabiyaPlay'),
                  showChevron: true,
                  onTap: () => openInfoPage(context, InfoPage.about),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
