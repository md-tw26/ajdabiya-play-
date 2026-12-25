import 'dart:async';

import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/net/api_failure.dart';
import 'package:ajdabiya_play/core/net/json.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/input_formatters.dart';
import 'package:ajdabiya_play/core/util/validators.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/auth/auth_widgets.dart';
import 'package:ajdabiya_play/features/auth/forgot_password_screen.dart';
import 'package:ajdabiya_play/features/auth/onboarding_screen.dart';
import 'package:ajdabiya_play/features/auth/register_screen.dart';
import 'package:ajdabiya_play/features/auth/server_sheet.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/widgets/after_a_while.dart';
import 'package:ajdabiya_play/shared/widgets/inline_link.dart';
import 'package:ajdabiya_play/state/auth_controller.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// The first screen after the splash: email, username or phone, and a password.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _id = TextEditingController();
  final TextEditingController _pass = TextEditingController();
  final FocusNode _passFocus = FocusNode();

  Timer? _lockTimer;
  int _tab = 0;
  bool _busy = false;
  ApiFailure? _problem;
  int _lockSeconds = 0;

  @override
  void dispose() {
    _lockTimer?.cancel();
    _id.dispose();
    _pass.dispose();
    _passFocus.dispose();
    super.dispose();
  }

  FieldError? _idError(String? value) {
    final String s = (value ?? '').trim();
    if (s.isEmpty) {
      return FieldError.required;
    }
    if (_tab == 1) {
      return validatePhone(s);
    }
    if (s.contains('@') && !s.startsWith('@')) {
      return validateEmail(s);
    }
    // A number typed in the first tab still works.
    if (RegExp(r'^[+0-9\s]+$').hasMatch(s)) {
      return validatePhone(s);
    }
    return validateUsername(s.replaceFirst('@', ''));
  }

  String? _validateId(String? value) {
    final FieldError? e = _idError(value);
    return e == null ? null : context.fieldMessage(e);
  }

  String? _validatePassword(String? value) =>
      (value ?? '').isEmpty ? context.fieldMessage(FieldError.required) : null;

  void _setTab(int i) {
    if (i == _tab) {
      return;
    }
    setState(() {
      _tab = i;
      _problem = null;
    });
    _id.clear();
    _form.currentState?.reset();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && context.app.auth.endedElsewhere) {
        context.app.auth.endedElsewhere = false;
        UiToast.info(
          context.t('انتهت جلستك', 'Your session ended'),
          description: context.t('سجّل الدخول من جديد للمتابعة.', 'Sign in again to continue.'),
        );
      }
    });
  }

  void _startLock(int seconds) {
    _lockTimer?.cancel();
    setState(() => _lockSeconds = seconds);
    _lockTimer = Timer.periodic(const Duration(seconds: 1), (Timer t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_lockSeconds <= 1) {
        t.cancel();
        setState(() {
          _lockSeconds = 0;
          _problem = null;
        });
      } else {
        setState(() => _lockSeconds -= 1);
      }
    });
  }

  Future<void> _submit() async {
    if (_busy || _lockSeconds > 0) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _problem = null);
    if (!_form.currentState!.validate()) {
      return;
    }
    setState(() => _busy = true);
    final Outcome<void> r = await context.app.auth.signIn(_id.text, _pass.text);
    if (!mounted) {
      return;
    }
    // When it worked, the root swaps this screen for the app.
    setState(() {
      _busy = false;
      _problem = r.failure;
    });
    if (r.code == 'account_locked') {
      _pass.clear();
      _startLock(r.failure!.retryAfter ?? 30);
    } else if (r.code == 'invalid_credentials') {
      _pass.clear();
      _passFocus.requestFocus();
    }
  }

  Future<void> _useDemo(BuildContext anchor, List<DemoAccount> accounts) async {
    final DemoAccount? chosen = await showUiMenu<DemoAccount>(
      anchor,
      items: <UiMenuItem<DemoAccount>>[
        for (final DemoAccount a in accounts)
          UiMenuItem<DemoAccount>(
            value: a,
            label: '${context.bi(a.role.label)}: ${context.bi(a.name)}',
            icon: roleIcon(a.role),
          ),
      ],
    );
    if (chosen == null || !mounted) {
      return;
    }
    setState(() {
      _tab = 0;
      _problem = null;
    });
    _id.text = chosen.identifier;
    _pass.text = chosen.password;
    await _submit();
  }

  Future<void> _forgot() async {
    final String? identifier = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (BuildContext context) => const ForgotPasswordScreen()),
    );
    if (identifier != null && mounted) {
      UiToast.success(
        context.t('تم تغيير كلمة المرور', 'Password changed'),
        description: context.t('سجّل الدخول بكلمة المرور الجديدة.', 'Sign in with your new password.'),
      );
      setState(() {
        _tab = 0;
        _problem = null;
      });
      _id.text = identifier;
      _pass.clear();
      _form.currentState?.reset();
    }
  }

  void _openRegister() =>
      Navigator.of(context)
          .push<void>(MaterialPageRoute<void>(builder: (BuildContext context) => const RegisterScreen()));

  void _openTour() =>
      Navigator.of(context)
          .push<void>(MaterialPageRoute<void>(builder: (BuildContext context) => const OnboardingScreen()));

  String _attemptsText(BuildContext context, int n) {
    if (context.isArabic) {
      return switch (n) {
        1 => 'تبقّت لك محاولة واحدة قبل إيقاف الدخول مؤقتاً.',
        2 => 'تبقّت لك محاولتان قبل إيقاف الدخول مؤقتاً.',
        _ => 'تبقّت لك $n محاولات قبل إيقاف الدخول مؤقتاً.',
      };
    }
    return n == 1
        ? 'You have 1 attempt left before sign-in is paused.'
        : 'You have $n attempts left before sign-in is paused.';
  }

  Widget _problemAlert(BuildContext context) {
    final ApiFailure? problem = _problem;
    if (problem == null) {
      return const SizedBox(width: double.infinity);
    }
    final bool locked = problem.code == 'account_locked';
    final int? left = problem.data.wholeOrNull('attempts_left');
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: UiAlert(
        variant: UiAlertVariant.destructive,
        icon: locked ? Icons.lock_clock_outlined : Icons.error_outline_rounded,
        title: locked
            ? context.t('تم إيقاف الدخول مؤقتاً', 'Sign-in is paused')
            : problem.code == 'invalid_credentials'
            ? context.t('بيانات الدخول غير صحيحة', 'Those details are not right')
            : failureText(context, problem),
        description: locked
            ? context.t(
                'محاولات كثيرة. حاول بعد ${ltr(clockMmSs(_lockSeconds))}',
                'Too many tries. Try again in ${clockMmSs(_lockSeconds)}',
              )
            : (left == null ? null : _attemptsText(context, left)),
      ),
    );
  }

  /// A copy for trying asks where the server is; the released app knows, so
  /// there it can only be the connection.
  Widget _lostServer(BuildContext context) {
    final AppState app = context.app;
    final bool ask = app.address.guessed;
    return UiAlert(
      variant: ask ? UiAlertVariant.info : UiAlertVariant.warning,
      icon: ask ? Icons.dns_outlined : Icons.wifi_off_rounded,
      title: ask
          ? context.t('أين الخادم؟', 'Where is the server?')
          : context.t('لا يوجد اتصال بالخادم', 'Could not reach the server'),
      description: ask
          ? context.t(
              'هذه نسخة للتجربة. شغّل start_server على حاسوبك والهاتف على الواي فاي نفسه، أو اكتب عنوان خادمك على الإنترنت.',
              'This is a copy for trying. Run start_server on your computer with the phone on the same Wi-Fi, or type the address of your server on the internet.',
            )
          : context.t('تحقق من الإنترنت ثم أعد المحاولة.', 'Check your internet, then try again.'),
      action: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: <Widget>[
          if (ask)
            UiButton(
              label: context.t('ابحث عن الخادم', 'Find the server'),
              icon: Icons.search_rounded,
              variant: UiButtonVariant.secondary,
              size: UiButtonSize.sm,
              onPressed: () => unawaited(showServerSheet(context)),
            ),
          UiButton(
            label: context.t('أعد المحاولة', 'Try again'),
            icon: Icons.refresh_rounded,
            variant: ask ? UiButtonVariant.ghost : UiButtonVariant.secondary,
            size: UiButtonSize.sm,
            onPressed: () => unawaited(app.auth.loadSetup()),
          ),
          if (app.address.editable && !ask)
            UiButton(
              label: context.t('عنوان الخادم', 'Server address'),
              variant: UiButtonVariant.ghost,
              size: UiButtonSize.sm,
              onPressed: () => unawaited(showServerSheet(context)),
            ),
        ],
      ),
    );
  }

  /// The server cannot be reached, or it runs in test mode with sample data.
  Widget _serverNotice(BuildContext context, {required bool busy}) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.auth],
      builder: (BuildContext context) {
        if (app.auth.setupLoad.failure != null) {
          return _lostServer(context);
        }
        if (app.auth.setupLoad.waiting) {
          return AfterAWhile(
            child: UiAlert(
              variant: UiAlertVariant.info,
              icon: Icons.hourglass_top_rounded,
              title: context.t('نوقظ الخادم…', 'Waking the server…'),
              description: context.t(
                'بعد فترة هدوء يحتاج نحو دقيقة ليبدأ.',
                'After a quiet while it needs about a minute to start.',
              ),
            ),
          );
        }
        final List<DemoAccount> demo = app.auth.rules.demo;
        if (demo.isEmpty) {
          return const SizedBox.shrink();
        }
        return UiAlert(
          variant: UiAlertVariant.info,
          icon: Icons.science_outlined,
          title: context.t('خادم تجريبي', 'Test server'),
          description: context.t(
            'ادخل بحساب جاهز لترى التطبيق من جهة كل نوع من الحسابات.',
            'Sign in with a ready-made account to see the app from each side.',
          ),
          action: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              Builder(
                builder: (BuildContext anchor) => UiButton(
                  label: context.t('اختر حساباً تجريبياً', 'Choose a sample account'),
                  icon: Icons.bolt_rounded,
                  variant: UiButtonVariant.secondary,
                  size: UiButtonSize.sm,
                  onPressed: busy ? null : () => unawaited(_useDemo(anchor, demo)),
                ),
              ),
              if (app.address.editable)
                UiButton(
                  label: context.t('عنوان الخادم', 'Server address'),
                  variant: UiButtonVariant.ghost,
                  size: UiButtonSize.sm,
                  onPressed: busy ? null : () => unawaited(showServerSheet(context)),
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool locked = _lockSeconds > 0;
    final bool phone = _tab == 1;
    return AuthScaffold(
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SizedBox(height: 8),
            AuthHeader(
              title: context.t('أهلاً بعودتك', 'Welcome back'),
              subtitle: context.t('سجّل دخولك لتكمل من حيث توقفت.', 'Sign in to pick up where you left off.'),
            ),
            const SizedBox(height: 24),
            UiTabs(
              index: _tab,
              onChanged: _setTab,
              tabs: <UiTabItem>[
                UiTabItem(
                  label: context.t('بريد أو مستخدم', 'Email or username'),
                  icon: Icons.alternate_email_rounded,
                ),
                UiTabItem(label: context.t('رقم الهاتف', 'Phone number'), icon: Icons.phone_iphone_rounded),
              ],
            ),
            const SizedBox(height: 16),
            AnimatedSize(
              duration: UiMotion.base,
              curve: UiMotion.curve,
              alignment: Alignment.topCenter,
              child: _problemAlert(context),
            ),
            Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  UiTextFormField(
                    controller: _id,
                    label: phone
                        ? context.t('رقم الهاتف', 'Phone number')
                        : context.t('البريد الإلكتروني أو اسم المستخدم', 'Email or username'),
                    hint: phone ? '09X XXX XXXX' : 'name@example.com',
                    leading: Icon(phone ? Icons.phone_outlined : Icons.person_outline_rounded),
                    keyboardType: phone ? TextInputType.phone : TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    textDirection: TextDirection.ltr,
                    inputFormatters: phone ? phoneFormatters : null,
                    autofillHints: <String>[phone ? AutofillHints.telephoneNumber : AutofillHints.username],
                    validator: _validateId,
                    onSubmitted: (String _) => _passFocus.requestFocus(),
                  ),
                  const SizedBox(height: 16),
                  UiTextFormField(
                    controller: _pass,
                    focusNode: _passFocus,
                    label: context.t('كلمة المرور', 'Password'),
                    isPassword: true,
                    leading: const Icon(Icons.lock_outline_rounded),
                    textInputAction: TextInputAction.done,
                    autofillHints: const <String>[AutofillHints.password],
                    validator: _validatePassword,
                    onSubmitted: (String _) => _submit(),
                    trailingLabel: InlineLink(
                      label: context.t('نسيت كلمة المرور؟', 'Forgot password?'),
                      style: context.tSmall,
                      onTap: _forgot,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            UiButton(
              label: locked
                  ? context.t(
                      'حاول بعد ${ltr(clockMmSs(_lockSeconds))}',
                      'Try again in ${clockMmSs(_lockSeconds)}',
                    )
                  : context.t('تسجيل الدخول', 'Sign in'),
              variant: UiButtonVariant.gradient,
              size: UiButtonSize.lg,
              expand: true,
              loading: _busy,
              onPressed: locked ? null : _submit,
            ),
            const SizedBox(height: 16),
            _serverNotice(context, busy: _busy || locked),
            UiSeparator(label: context.t('أو', 'or'), margin: const EdgeInsets.symmetric(vertical: 20)),
            UiButton(
              label: context.t('تصفّح كضيف', 'Browse as a guest'),
              icon: Icons.visibility_outlined,
              variant: UiButtonVariant.outline,
              size: UiButtonSize.lg,
              expand: true,
              onPressed: _busy ? null : context.app.auth.continueAsGuest,
            ),
            const SizedBox(height: 20),
            AuthLinkRow(
              prompt: context.t('ليس لديك حساب؟', "Don't have an account?"),
              action: context.t('أنشئ حساباً', 'Sign up'),
              onTap: _openRegister,
            ),
            Center(
              child: InlineLink(
                label: context.t('ما هو أجدابيا بلاي؟ جولة سريعة', 'What is AjdabiyaPlay? Quick tour'),
                style: context.tSmall,
                onTap: _openTour,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
