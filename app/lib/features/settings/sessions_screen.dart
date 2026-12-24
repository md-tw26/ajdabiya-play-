import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/misc_models.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// The devices the account is signed in on, with a way to sign any of them
/// out, or all but this one.
class SessionsScreen extends StatelessWidget {
  const SessionsScreen({super.key});

  IconData _iconOf(AuthSession s) {
    return switch (s.platform) {
      'android' || 'ios' => Icons.smartphone_rounded,
      'web' => Icons.language_rounded,
      _ => Icons.computer_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    return Scaffold(
      appBar: UiAppBar(title: context.t('الأجهزة والجلسات', 'Devices and sessions')),
      body: LoadOnce(
        load: app.auth.loadSessions,
        child: Watch(
          on: <Listenable>[app.auth],
          builder: (BuildContext context) => LoadGate(
            load: app.auth.sessionsLoad,
            retry: app.auth.loadSessions,
            skeleton: const ListSkeleton(rows: 3, square: true),
            builder: (BuildContext context) {
              final List<AuthSession> list = app.auth.sessions;
              final AuthSession? current = list.where((AuthSession s) => s.current).firstOrNull;
              final List<AuthSession> others = list.where((AuthSession s) => !s.current).toList();
              return UiMaxWidth(
                maxWidth: 640,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  children: <Widget>[
                    Text(
                      context.t(
                        'هذه الأجهزة سجّلت الدخول إلى حسابك. إن لم تعرف جهازاً فأنهِ جلسته وغيّر كلمة المرور.',
                        'These devices are signed in to your account. If you do not recognise one, end its session and change your password.',
                      ),
                      style: context.tMuted,
                    ),
                    if (current != null) ...<Widget>[
                      UiSectionHeader(
                        title: context.t('هذا الجهاز', 'This device'),
                        padding: const EdgeInsets.fromLTRB(0, 20, 0, 10),
                      ),
                      UiGroup(children: <Widget>[_tile(context, current, null)]),
                    ],
                    UiSectionHeader(
                      title: context.t('أجهزة أخرى', 'Other devices'),
                      padding: const EdgeInsets.fromLTRB(0, 20, 0, 10),
                    ),
                    if (others.isEmpty)
                      UiCard(
                        padding: const EdgeInsets.all(20),
                        child: Row(
                          children: <Widget>[
                            Icon(Icons.verified_user_outlined, color: p.mutedForeground),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                context.t(
                                  'لا أجهزة أخرى. حسابك مفتوح على هذا الجهاز فقط.',
                                  'No other devices. Your account is open on this device only.',
                                ),
                                style: context.tMuted,
                              ),
                            ),
                          ],
                        ),
                      )
                    else ...<Widget>[
                      UiGroup(
                        children: <Widget>[
                          for (final AuthSession s in others) _tile(context, s, () => _revoke(context, s)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      UiButton(
                        label: context.t('إنهاء كل الجلسات الأخرى', 'Sign out of all other devices'),
                        variant: UiButtonVariant.outline,
                        expand: true,
                        onPressed: () => _revokeAll(context),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// The device's name, and where it called from.
  String _place(BuildContext context, AuthSession s) =>
      s.ip.isEmpty ? '' : context.t('العنوان ${ltr(s.ip)}', 'Address ${s.ip}');

  Widget _tile(BuildContext context, AuthSession s, VoidCallback? onRevoke) {
    final UiPalette p = context.ui;
    return UiItem(
      leading: Icon(_iconOf(s), size: 22, color: p.mutedForeground),
      title: s.device.isEmpty ? context.t('جهاز غير معروف', 'Unknown device') : ltr(s.device),
      subtitle: <String>[
        _place(context, s),
        if (!s.current) context.fmtAgo(s.lastActive),
      ].where((String part) => part.isNotEmpty).join(' · '),
      trailing: s.current
          ? UiBadge(context.t('نشط الآن', 'Active now'), variant: UiBadgeVariant.success, dense: true)
          : UiButton(
              label: context.t('إنهاء', 'Sign out'),
              variant: UiButtonVariant.outline,
              size: UiButtonSize.sm,
              onPressed: onRevoke,
            ),
    );
  }

  Future<void> _revoke(BuildContext context, AuthSession s) async {
    final AppState app = context.app;
    final String name = s.device.isEmpty ? context.t('هذا الجهاز', 'this device') : ltr(s.device);
    final String title = context.t('إنهاء جلسة $name؟', 'Sign out $name?');
    final String detail = context.t(
      'سيحتاج هذا الجهاز لتسجيل الدخول من جديد.',
      'That device will have to sign in again.',
    );
    final String yes = context.t('إنهاء الجلسة', 'Sign out');
    final String no = context.t('إلغاء', 'Cancel');
    final String done = context.t('تم إنهاء الجلسة', 'Session ended');
    final bool sure = await showUiConfirm(
      context,
      title: title,
      description: detail,
      confirmLabel: yes,
      cancelLabel: no,
      destructive: true,
    );
    if (!sure) {
      return;
    }
    final Outcome<void> r = await app.auth.revokeSession(s.id);
    if (context.mounted && !showFailure(context, r)) {
      UiToast.success(done);
    }
  }

  Future<void> _revokeAll(BuildContext context) async {
    final AppState app = context.app;
    final String title = context.t('إنهاء كل الجلسات الأخرى؟', 'Sign out of every other device?');
    final String detail = context.t(
      'ستبقى مسجلاً على هذا الجهاز فقط.',
      'You will stay signed in on this device only.',
    );
    final String yes = context.t('إنهاء الكل', 'Sign out all');
    final String no = context.t('إلغاء', 'Cancel');
    final String done = context.t('تم إنهاء الجلسات الأخرى', 'Other sessions ended');
    final bool sure = await showUiConfirm(
      context,
      title: title,
      description: detail,
      confirmLabel: yes,
      cancelLabel: no,
      destructive: true,
    );
    if (!sure) {
      return;
    }
    final Outcome<void> r = await app.auth.revokeOtherSessions();
    if (context.mounted && !showFailure(context, r)) {
      UiToast.success(done);
    }
  }
}
