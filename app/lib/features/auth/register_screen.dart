import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/input_formatters.dart';
import 'package:ajdabiya_play/core/util/validators.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/auth/auth_widgets.dart';
import 'package:ajdabiya_play/features/auth/otp_screen.dart';
import 'package:ajdabiya_play/features/settings/info_pages.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/widgets/inline_link.dart';
import 'package:ajdabiya_play/state/auth_controller.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// Sign-up in two steps: what you are, then who you are.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _pass = TextEditingController();
  final TextEditingController _confirm = TextEditingController();

  int _step = 0;
  AccountRole _role = AccountRole.player;
  bool _terms = false;
  bool _termsError = false;
  bool _busy = false;
  String? _phoneProblem;
  String? _emailProblem;
  String? _passProblem;
  String? _formProblem;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _pass.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _back() {
    if (_step > 0) {
      setState(() => _step = 0);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  String? _msg(FieldError? e) => e == null ? null : context.fieldMessage(e);

  String? _vName(String? v) => _msg(validateName(v));

  String? _vPhone(String? v) => _phoneProblem ?? _msg(validatePhone(v));

  String? _vEmail(String? v) {
    if (_emailProblem != null) {
      return _emailProblem;
    }
    return (v ?? '').trim().isEmpty ? null : _msg(validateEmail(v));
  }

  String? _vPassword(String? v) => _passProblem ?? _msg(validatePassword(v));

  String? _vConfirm(String? v) {
    if ((v ?? '').isEmpty) {
      return _msg(FieldError.required);
    }
    return v == _pass.text ? null : _msg(FieldError.passwordMismatch);
  }

  Future<void> _submit() async {
    if (_busy) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _formProblem = null;
      _termsError = !_terms;
    });
    final bool valid = _form.currentState!.validate();
    if (!valid || !_terms) {
      return;
    }
    setState(() => _busy = true);
    final Outcome<CodeSent> r = await context.app.auth.register(
      name: _name.text,
      email: _email.text,
      phone: _phone.text,
      password: _pass.text,
      role: _role,
    );
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (r.ok) {
      await Navigator.of(context)
          .push<void>(MaterialPageRoute<void>(builder: (BuildContext context) => OtpScreen(sent: r.value!)));
      return;
    }
    final String text = failureText(context, r.failure!);
    setState(() {
      switch (r.code) {
        case 'email_taken':
          _emailProblem = text;
        case 'phone_taken' || 'invalid_phone':
          _phoneProblem = text;
        case 'short_password' || 'weak_password' || 'password_too_common':
          _passProblem = text;
        default:
          _formProblem = text;
      }
    });
    _form.currentState!.validate();
  }

  Widget _roleStep(BuildContext context) {
    return Column(
      key: const ValueKey<int>(0),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AuthHeader(
          title: context.t('أنشئ حسابك', 'Create your account'),
          subtitle: context.t(
            'كيف ستستخدم أجدابيا بلاي؟ لتغيير نوع الحساب لاحقاً راسل الدعم.',
            'How will you use AjdabiyaPlay? To change the account type later, message support.',
          ),
        ),
        const SizedBox(height: 20),
        for (final AccountRole r in AccountRole.values.where((AccountRole r) => r.selectableAtSignUp))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: UiOptionCard(
              selected: _role == r,
              onTap: () => setState(() => _role = r),
              title: context.bi(r.label),
              subtitle: context.bi(r.blurb),
              leading: UiIconBox(roleIcon(r)),
            ),
          ),
        const SizedBox(height: 10),
        UiButton(
          label: context.t('متابعة', 'Continue'),
          trailingIcon: Icons.arrow_forward_rounded,
          variant: UiButtonVariant.gradient,
          size: UiButtonSize.lg,
          expand: true,
          onPressed: () => setState(() => _step = 1),
        ),
        const SizedBox(height: 20),
        AuthLinkRow(
          prompt: context.t('لديك حساب بالفعل؟', 'Already have an account?'),
          action: context.t('سجّل الدخول', 'Sign in'),
          onTap: () => Navigator.of(context).maybePop(),
        ),
      ],
    );
  }

  Widget _detailsStep(BuildContext context) {
    return Column(
      key: const ValueKey<int>(1),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AuthHeader(
          title: context.t('بياناتك', 'Your details'),
          subtitle: context.t(
            'نرسل لك رمز تحقق على هاتفك لتأكيد الحساب.',
            'We text a code to your phone to confirm the account.',
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: <Widget>[
            UiIconBox(roleIcon(_role), size: 32),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                context.t('حساب ${context.bi(_role.label)}', '${context.bi(_role.label)} account'),
                style: context.tLabel,
              ),
            ),
            InlineLink(label: context.t('تغيير', 'Change'), onTap: () => setState(() => _step = 0)),
          ],
        ),
        const SizedBox(height: 12),
        if (_formProblem != null) ...<Widget>[
          UiAlert(
            variant: UiAlertVariant.destructive,
            icon: Icons.error_outline_rounded,
            title: context.t('تعذّر إنشاء الحساب', "Couldn't create the account"),
            description: _formProblem,
          ),
          const SizedBox(height: 12),
        ],
        AutofillGroup(
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                UiTextFormField(
                  controller: _name,
                  label: context.t('الاسم الكامل', 'Full name'),
                  hint: context.t('مثال: أحمد المبروك', 'e.g. Ahmed Al-Mabrouk'),
                  leading: const Icon(Icons.person_outline_rounded),
                  textInputAction: TextInputAction.next,
                  capitalization: TextCapitalization.words,
                  autofillHints: const <String>[AutofillHints.name],
                  validator: _vName,
                ),
                const SizedBox(height: 14),
                UiTextFormField(
                  controller: _phone,
                  label: context.t('رقم الهاتف', 'Phone number'),
                  hint: '09X XXX XXXX',
                  leading: Text(ltr('+218')),
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  textDirection: TextDirection.ltr,
                  inputFormatters: phoneFormatters,
                  autofillHints: const <String>[AutofillHints.telephoneNumber],
                  validator: _vPhone,
                  onChanged: (String _) {
                    if (_phoneProblem != null) {
                      setState(() => _phoneProblem = null);
                    }
                  },
                ),
                if (_phoneProblem != null)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: InlineLink(
                      label: context.t('لديّ حساب، سجّل الدخول', 'I have an account, sign in'),
                      style: context.tSmall,
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                  ),
                const SizedBox(height: 14),
                UiTextFormField(
                  controller: _email,
                  label: context.t('البريد الإلكتروني', 'Email'),
                  description: context.t(
                    'اختياري: يمكنك الدخول به بدل رقم الهاتف.',
                    'Optional: you can sign in with it instead of your number.',
                  ),
                  hint: 'name@example.com',
                  leading: const Icon(Icons.mail_outline_rounded),
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  textDirection: TextDirection.ltr,
                  autofillHints: const <String>[AutofillHints.email],
                  validator: _vEmail,
                  onChanged: (String _) {
                    if (_emailProblem != null) {
                      setState(() => _emailProblem = null);
                    }
                  },
                ),
                const SizedBox(height: 14),
                UiTextFormField(
                  controller: _pass,
                  label: context.t('كلمة المرور', 'Password'),
                  isPassword: true,
                  leading: const Icon(Icons.lock_outline_rounded),
                  textInputAction: TextInputAction.next,
                  autofillHints: const <String>[AutofillHints.newPassword],
                  validator: _vPassword,
                  onChanged: (String _) {
                    if (_passProblem != null) {
                      setState(() => _passProblem = null);
                    }
                  },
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
                  autofillHints: const <String>[AutofillHints.newPassword],
                  validator: _vConfirm,
                  onSubmitted: (String _) => _submit(),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        UiCheckbox(
          value: _terms,
          errorText: _termsError && !_terms
              ? context.t('يلزم الموافقة للمتابعة', 'You need to agree to continue')
              : null,
          onChanged: (bool v) => setState(() {
            _terms = v;
            _termsError = false;
          }),
          label: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            children: <Widget>[
              Text(context.t('أوافق على', 'I agree to the'), style: context.tBody),
              InlineLink(
                label: context.t('شروط الاستخدام', 'terms of use'),
                onTap: () => openInfoPage(context, InfoPage.terms),
              ),
              Text(context.t('و', 'and'), style: context.tBody),
              InlineLink(
                label: context.t('سياسة الخصوصية', 'privacy policy'),
                onTap: () => openInfoPage(context, InfoPage.privacy),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        UiButton(
          label: context.t('إنشاء الحساب', 'Create account'),
          variant: UiButtonVariant.gradient,
          size: UiButtonSize.lg,
          expand: true,
          loading: _busy,
          onPressed: _submit,
        ),
        const SizedBox(height: 16),
        AuthLinkRow(
          prompt: context.t('لديك حساب بالفعل؟', 'Already have an account?'),
          action: context.t('سجّل الدخول', 'Sign in'),
          onTap: () => Navigator.of(context).maybePop(),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) {
          setState(() => _step = 0);
        }
      },
      child: AuthScaffold(
        onBack: _back,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SizedBox(height: 8),
            AuthSteps(step: _step, total: 2),
            const SizedBox(height: 24),
            AnimatedSwitcher(
              duration: UiMotion.slow,
              layoutBuilder: topFadeLayout,
              child: _step == 0 ? _roleStep(context) : _detailsStep(context),
            ),
          ],
        ),
      ),
    );
  }
}
