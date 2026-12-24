import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/net/api_failure.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/validators.dart';
import 'package:ajdabiya_play/features/auth/auth_widgets.dart';
import 'package:ajdabiya_play/features/auth/otp_form.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/state/auth_controller.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// Password recovery: who you are, the code we text, a new password.
///
/// Pops with the identifier the person typed once the password is changed, so
/// the sign-in screen can fill it in.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final GlobalKey<FormState> _idForm = GlobalKey<FormState>();
  final GlobalKey<FormState> _pwForm = GlobalKey<FormState>();
  final TextEditingController _id = TextEditingController();
  final TextEditingController _pass = TextEditingController();
  final TextEditingController _confirm = TextEditingController();

  /// 0 who, 1 code, 2 new password, 3 done.
  int _step = 0;
  bool _busy = false;
  CodeSent? _sent;
  String _identifier = '';
  String _code = '';
  String? _problem;

  @override
  void dispose() {
    _id.dispose();
    _pass.dispose();
    _confirm.dispose();
    super.dispose();
  }

  AuthController get _auth => context.app.auth;

  void _back() {
    if (_step == 0 || _step == 3) {
      Navigator.of(context).maybePop();
    } else {
      setState(() {
        _step = 0;
        _problem = null;
      });
    }
  }

  String? _vId(String? value) {
    final String s = (value ?? '').trim();
    if (s.isEmpty) {
      return context.fieldMessage(FieldError.required);
    }
    if (s.length < 3) {
      return context.fieldMessage(FieldError.tooShort);
    }
    return null;
  }

  String? _vPassword(String? v) {
    final FieldError? e = validatePassword(v);
    return e == null ? null : context.fieldMessage(e);
  }

  String? _vConfirm(String? v) {
    if ((v ?? '').isEmpty) {
      return context.fieldMessage(FieldError.required);
    }
    return v == _pass.text ? null : context.fieldMessage(FieldError.passwordMismatch);
  }

  Future<void> _sendCode() async {
    if (_busy) {
      return;
    }
    FocusScope.of(context).unfocus();
    if (!_idForm.currentState!.validate()) {
      return;
    }
    setState(() {
      _busy = true;
      _problem = null;
    });
    final String identifier = _id.text.trim();
    final Outcome<CodeSent> r = await _auth.startReset(identifier);
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      if (r.ok) {
        _sent = r.value;
        _identifier = identifier;
        _step = 1;
      } else {
        _problem = failureText(context, r.failure!);
      }
    });
  }

  Future<ApiFailure?> _verify(String code) async {
    final Outcome<void> r = await _auth.checkResetCode(_sent!.id, code);
    if (!r.ok) {
      return r.failure;
    }
    if (mounted) {
      setState(() {
        _code = code;
        _step = 2;
        _problem = null;
      });
    }
    return null;
  }

  Future<void> _save() async {
    if (_busy) {
      return;
    }
    FocusScope.of(context).unfocus();
    if (!_pwForm.currentState!.validate()) {
      return;
    }
    setState(() {
      _busy = true;
      _problem = null;
    });
    final Outcome<void> r = await _auth.finishReset(
      challengeId: _sent!.id,
      code: _code,
      newPassword: _pass.text,
    );
    if (!mounted) {
      return;
    }
    if (r.ok) {
      setState(() {
        _busy = false;
        _step = 3;
      });
      return;
    }
    // When the code no longer works, a new one is needed.
    final bool restart = <String>{'code_expired', 'wrong_code', 'too_many_attempts'}.contains(r.code);
    setState(() {
      _busy = false;
      if (restart) {
        _step = 0;
      } else {
        _problem = failureText(context, r.failure!);
      }
    });
    if (restart) {
      toastFailure(context, r.failure!);
    }
  }

  Widget _who(BuildContext context) {
    return Column(
      key: const ValueKey<int>(0),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AuthHeader(
          icon: Icons.lock_reset_rounded,
          title: context.t('نسيت كلمة المرور؟', 'Forgot your password?'),
          subtitle: context.t(
            'أدخل بريدك أو رقم هاتفك أو اسم المستخدم، وسنرسل رمزاً إلى هاتفك.',
            'Enter your email, phone or username and we will text a code to your phone.',
          ),
        ),
        const SizedBox(height: 24),
        if (_problem != null) ...<Widget>[
          UiAlert(
            variant: UiAlertVariant.destructive,
            icon: Icons.error_outline_rounded,
            title: context.t('تعذّر الإرسال', "Couldn't send the code"),
            description: _problem,
          ),
          const SizedBox(height: 16),
        ],
        Form(
          key: _idForm,
          child: UiTextFormField(
            controller: _id,
            label: context.t('البريد أو الهاتف أو اسم المستخدم', 'Email, phone or username'),
            leading: const Icon(Icons.person_search_outlined),
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            textDirection: TextDirection.ltr,
            autofocus: true,
            validator: _vId,
            onSubmitted: (String _) => _sendCode(),
          ),
        ),
        const SizedBox(height: 20),
        UiButton(
          label: context.t('إرسال الرمز', 'Send the code'),
          variant: UiButtonVariant.gradient,
          size: UiButtonSize.lg,
          expand: true,
          loading: _busy,
          onPressed: _sendCode,
        ),
        const SizedBox(height: 16),
        Center(
          child: UiButton(
            label: context.t('العودة لتسجيل الدخول', 'Back to sign in'),
            variant: UiButtonVariant.ghost,
            size: UiButtonSize.sm,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
      ],
    );
  }

  Widget _codeStep(BuildContext context) {
    return Column(
      key: const ValueKey<int>(1),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AuthHeader(
          icon: Icons.sms_outlined,
          title: context.t('أدخل الرمز', 'Enter the code'),
          subtitle: context.t(
            'إن كان هناك حساب مطابق لـ ${ltr(_identifier)} فقد أرسلنا رمزاً إلى هاتفه المسجّل.',
            'If an account matches $_identifier, we sent a code to its phone.',
          ),
        ),
        const SizedBox(height: 24),
        OtpVerifyForm(
          confirmLabel: context.t('متابعة', 'Continue'),
          sent: _sent!,
          onVerify: _verify,
          onResend: () => _auth.resendCode(_sent!.id),
        ),
        const SizedBox(height: 8),
        Center(
          child: UiButton(
            label: context.t('استخدام حساب آخر', 'Use a different account'),
            variant: UiButtonVariant.ghost,
            size: UiButtonSize.sm,
            onPressed: _back,
          ),
        ),
      ],
    );
  }

  Widget _newPassword(BuildContext context) {
    return Column(
      key: const ValueKey<int>(2),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AuthHeader(
          icon: Icons.password_rounded,
          title: context.t('كلمة مرور جديدة', 'Set a new password'),
          subtitle: context.t(
            'اختر كلمة مرور قوية لا تستخدمها في مكان آخر.',
            'Pick a strong password you do not use anywhere else.',
          ),
        ),
        const SizedBox(height: 24),
        if (_problem != null) ...<Widget>[
          UiAlert(
            variant: UiAlertVariant.destructive,
            icon: Icons.error_outline_rounded,
            title: context.t('تعذّر الحفظ', "Couldn't save"),
            description: _problem,
          ),
          const SizedBox(height: 16),
        ],
        Form(
          key: _pwForm,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              UiTextFormField(
                controller: _pass,
                label: context.t('كلمة المرور الجديدة', 'New password'),
                isPassword: true,
                leading: const Icon(Icons.lock_outline_rounded),
                textInputAction: TextInputAction.next,
                autofocus: true,
                validator: _vPassword,
              ),
              const SizedBox(height: 8),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _pass,
                builder: (BuildContext context, TextEditingValue v, Widget? _) =>
                    PasswordStrengthMeter(password: v.text),
              ),
              const SizedBox(height: 14),
              UiTextFormField(
                controller: _confirm,
                label: context.t('تأكيد كلمة المرور', 'Confirm password'),
                isPassword: true,
                leading: const Icon(Icons.lock_reset_rounded),
                textInputAction: TextInputAction.done,
                validator: _vConfirm,
                onSubmitted: (String _) => _save(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        UiButton(
          label: context.t('حفظ كلمة المرور', 'Save password'),
          variant: UiButtonVariant.gradient,
          size: UiButtonSize.lg,
          expand: true,
          loading: _busy,
          onPressed: _save,
        ),
      ],
    );
  }

  Widget _done(BuildContext context) {
    final AppColors c = context.appColors;
    return Column(
      key: const ValueKey<int>(3),
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        const SizedBox(height: 24),
        UiIconBox(
          Icons.check_rounded,
          size: 72,
          color: c.success.onContainer,
          background: c.success.container,
        ),
        const SizedBox(height: 20),
        Text(
          context.t('تم تغيير كلمة المرور', 'Password changed'),
          style: context.tH3,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          context.t(
            'يمكنك الآن تسجيل الدخول بكلمة المرور الجديدة.',
            'You can now sign in with your new password.',
          ),
          style: context.tMuted,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 28),
        UiButton(
          label: context.t('تسجيل الدخول', 'Sign in'),
          variant: UiButtonVariant.gradient,
          size: UiButtonSize.lg,
          expand: true,
          onPressed: () => Navigator.of(context).pop(_identifier),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget body = switch (_step) {
      0 => _who(context),
      1 => _codeStep(context),
      2 => _newPassword(context),
      _ => _done(context),
    };
    return PopScope(
      canPop: _step == 0 || _step == 3,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) {
          _back();
        }
      },
      child: AuthScaffold(
        onBack: _back,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SizedBox(height: 8),
            if (_step < 3) ...<Widget>[AuthSteps(step: _step, total: 3), const SizedBox(height: 24)],
            AnimatedSwitcher(duration: UiMotion.slow, layoutBuilder: topFadeLayout, child: body),
          ],
        ),
      ),
    );
  }
}
