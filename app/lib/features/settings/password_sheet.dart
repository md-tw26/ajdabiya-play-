import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/net/api_failure.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/validators.dart';
import 'package:ajdabiya_play/features/auth/auth_widgets.dart' show PasswordStrengthMeter;
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// Change the password: the current one, then a new one twice.
Future<void> showChangePassword(BuildContext context) {
  return showUiSheet<void>(
    context,
    title: context.t('تغيير كلمة المرور', 'Change password'),
    description: context.t(
      'ستبقى مسجلاً على هذا الجهاز، وتُغلق الجلسات الأخرى.',
      'You stay signed in here. Your other devices are signed out.',
    ),
    builder: (BuildContext ctx) => const _PasswordForm(),
  );
}

class _PasswordForm extends StatefulWidget {
  const _PasswordForm();

  @override
  State<_PasswordForm> createState() => _PasswordFormState();
}

class _PasswordFormState extends State<_PasswordForm> {
  static const Set<String> _currentCodes = <String>{'wrong_password'};
  static const Set<String> _nextCodes = <String>{
    'same_password',
    'password_too_common',
    'short_password',
    'weak_password',
  };

  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _current = TextEditingController();
  final TextEditingController _next = TextEditingController();
  final TextEditingController _again = TextEditingController();
  ApiFailure? _refused;
  bool _busy = false;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) {
      return;
    }
    setState(() => _refused = null);
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) {
      return;
    }
    setState(() => _busy = true);
    final Outcome<void> r = await context.app.auth.changePassword(_current.text, _next.text);
    if (!mounted) {
      return;
    }
    if (!r.ok) {
      setState(() {
        _busy = false;
        _refused = r.failure;
      });
      if (_currentCodes.contains(r.failure!.code) || _nextCodes.contains(r.failure!.code)) {
        _form.currentState!.validate(); // Under the field it is about.
      } else {
        showFailure(context, r);
      }
      return;
    }
    final String done = context.t('تم تغيير كلمة المرور', 'Password changed');
    Navigator.of(context).pop();
    UiToast.success(done);
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: 8),
          UiTextFormField(
            controller: _current,
            label: context.t('كلمة المرور الحالية', 'Current password'),
            leading: const Icon(Icons.lock_outline_rounded),
            isPassword: true,
            textInputAction: TextInputAction.next,
            autofillHints: const <String>[AutofillHints.password],
            onChanged: (_) {
              if (_refused != null) {
                setState(() => _refused = null);
              }
            },
            validator: (String? v) {
              if ((v ?? '').isEmpty) {
                return context.fieldMessage(FieldError.required);
              }
              final ApiFailure? f = _refused;
              return f != null && _currentCodes.contains(f.code) ? failureText(context, f) : null;
            },
          ),
          const SizedBox(height: 16),
          UiTextFormField(
            controller: _next,
            label: context.t('كلمة المرور الجديدة', 'New password'),
            leading: const Icon(Icons.lock_reset_rounded),
            isPassword: true,
            textInputAction: TextInputAction.next,
            autofillHints: const <String>[AutofillHints.newPassword],
            onChanged: (_) => setState(() => _refused = null),
            validator: (String? v) {
              final FieldError? e = validatePassword(v);
              if (e != null) {
                return context.fieldMessage(e);
              }
              final ApiFailure? f = _refused;
              return f != null && _nextCodes.contains(f.code) ? failureText(context, f) : null;
            },
          ),
          const SizedBox(height: 8),
          PasswordStrengthMeter(password: _next.text),
          const SizedBox(height: 16),
          UiTextFormField(
            controller: _again,
            label: context.t('أعد كتابة كلمة المرور الجديدة', 'Repeat the new password'),
            leading: const Icon(Icons.lock_outline_rounded),
            isPassword: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            validator: (String? v) =>
                v == _next.text ? null : context.fieldMessage(FieldError.passwordMismatch),
          ),
          const SizedBox(height: 20),
          UiButton(
            label: context.t('حفظ كلمة المرور', 'Save password'),
            variant: UiButtonVariant.gradient,
            size: UiButtonSize.lg,
            expand: true,
            loading: _busy,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
