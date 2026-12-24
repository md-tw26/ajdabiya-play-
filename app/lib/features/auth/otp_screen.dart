import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/features/auth/auth_widgets.dart';
import 'package:ajdabiya_play/features/auth/otp_form.dart';
import 'package:ajdabiya_play/state/auth_controller.dart';

/// Phone verification after sign-up. A right code creates the account and the
/// root moves on to the football profile.
class OtpScreen extends StatelessWidget {
  const OtpScreen({super.key, required this.sent});

  final CodeSent sent;

  @override
  Widget build(BuildContext context) {
    final AuthController auth = context.app.auth;
    final String phone = sent.phone;
    return AuthScaffold(
      onBack: () => Navigator.of(context).maybePop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: 8),
          AuthHeader(
            icon: Icons.sms_outlined,
            title: context.t('تحقق من هاتفك', 'Verify your phone'),
            subtitle: phone.isEmpty
                ? context.t('أدخل الرمز المكوّن من 6 أرقام.', 'Enter the 6-digit code.')
                : context.t('أرسلنا رمزاً من 6 أرقام إلى ${ltr(phone)}', 'We sent a 6-digit code to $phone'),
          ),
          const SizedBox(height: 24),
          OtpVerifyForm(
            confirmLabel: context.t('تأكيد وإنشاء الحساب', 'Verify and create account'),
            sent: sent,
            onVerify: (String code) async => (await auth.verifyCode(code)).failure,
            onResend: () => auth.resendCode(sent.id),
          ),
          const SizedBox(height: 8),
          Center(
            child: UiButton(
              label: context.t('تغيير رقم الهاتف', 'Change phone number'),
              variant: UiButtonVariant.ghost,
              size: UiButtonSize.sm,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
        ],
      ),
    );
  }
}
