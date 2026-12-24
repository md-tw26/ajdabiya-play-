import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/net/api_failure.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/validators.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// Deletes the account for good: what goes and what stays, then the password.
Future<void> showCloseAccount(BuildContext context) {
  return showUiSheet<void>(
    context,
    title: context.t('حذف الحساب', 'Delete account'),
    description: context.t('لا يمكن التراجع عن الحذف.', 'This cannot be undone.'),
    builder: (BuildContext ctx) => const _CloseForm(),
  );
}

class _CloseForm extends StatefulWidget {
  const _CloseForm();

  @override
  State<_CloseForm> createState() => _CloseFormState();
}

class _CloseFormState extends State<_CloseForm> {
  final TextEditingController _password = TextEditingController();
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (_password.text.isEmpty) {
      setState(() => _problem = context.fieldMessage(FieldError.required));
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _problem = null;
    });
    final String done = context.t('حُذف حسابك', 'Your account was deleted');
    final Outcome<void> r = await context.app.auth.closeAccount(_password.text);
    if (r.ok) {
      UiToast.success(done);
      return; // The app is back at the sign-in screen by now.
    }
    if (mounted) {
      final ApiFailure f = r.failure!;
      setState(() {
        _busy = false;
        _problem = failureText(context, f);
      });
    }
  }

  Widget _line(BuildContext context, IconData icon, String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 18, color: context.ui.mutedForeground),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: context.tSmall)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _line(
          context,
          Icons.delete_outline_rounded,
          context.t(
            'يُحذف: اسمك ورقمك وصورك ومنشوراتك وقصصك وإشعاراتك.',
            'Deleted: your name, number, photos, posts, stories and notifications.',
          ),
        ),
        _line(
          context,
          Icons.history_rounded,
          context.t(
            'يبقى باسم «حساب محذوف»: نتائج المباريات التي لعبتها، لأن غيرك يعتمد عليها.',
            'Kept under "Deleted account": the results of matches you played, because others rely on them.',
          ),
        ),
        _line(
          context,
          Icons.account_balance_wallet_outlined,
          context.t(
            'أولاً: رصيد المحفظة صفر، ولا حجوزات قادمة، وملاعبك (إن وُجدت) متوقفة.',
            'First: an empty wallet, no coming bookings, and your pitches (if any) paused.',
          ),
        ),
        const SizedBox(height: 14),
        UiTextField(
          controller: _password,
          label: context.t('كلمة المرور', 'Password'),
          leading: const Icon(Icons.lock_outline_rounded),
          isPassword: true,
          errorText: _problem,
          textInputAction: TextInputAction.done,
          onChanged: (_) {
            if (_problem != null) {
              setState(() => _problem = null);
            }
          },
          onSubmitted: (_) => _close(),
        ),
        const SizedBox(height: 18),
        UiButton(
          label: context.t('حذف حسابي نهائياً', 'Delete my account'),
          variant: UiButtonVariant.destructive,
          size: UiButtonSize.lg,
          expand: true,
          loading: _busy,
          onPressed: _close,
        ),
      ],
    );
  }
}
