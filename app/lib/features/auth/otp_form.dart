import 'dart:async';

import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/net/api_failure.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/validators.dart';
import 'package:ajdabiya_play/features/auth/auth_widgets.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/state/auth_controller.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// Six boxes for a one-time code, the confirm button and "send again".
/// Shared by sign-up and password recovery.
class OtpVerifyForm extends StatefulWidget {
  const OtpVerifyForm({
    super.key,
    required this.sent,
    required this.onVerify,
    required this.onResend,
    required this.confirmLabel,
  });

  /// The code that was sent when this form opened.
  final CodeSent sent;

  /// Resolves to null when the code is right, or to why it is not.
  final Future<ApiFailure?> Function(String code) onVerify;
  final Future<Outcome<CodeSent>> Function() onResend;
  final String confirmLabel;

  @override
  State<OtpVerifyForm> createState() => _OtpVerifyFormState();
}

class _OtpVerifyFormState extends State<OtpVerifyForm> {
  final TextEditingController _code = TextEditingController();
  Timer? _timer;
  late CodeSent _sent = widget.sent;
  late int _wait = _sent.resendIn.inSeconds;
  bool _busy = false;
  bool _resending = false;
  bool _short = false;
  ApiFailure? _error;

  @override
  void initState() {
    super.initState();
    _runTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _runTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (Timer t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_wait <= 1) {
        t.cancel();
        setState(() => _wait = 0);
      } else {
        setState(() => _wait -= 1);
      }
    });
  }

  Future<void> _verify(String code) async {
    if (_busy) {
      return;
    }
    if (validateCode(code) != null) {
      setState(() {
        _short = true;
        _error = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _short = false;
      _error = null;
    });
    final ApiFailure? e = await widget.onVerify(code);
    if (!mounted) {
      return;
    }
    if (e != null) {
      _code.clear();
    }
    setState(() {
      _busy = false;
      _error = e;
    });
  }

  Future<void> _resend() async {
    setState(() => _resending = true);
    final Outcome<CodeSent> r = await widget.onResend();
    if (!mounted) {
      return;
    }
    setState(() => _resending = false);
    if (r.ok) {
      _code.clear();
      setState(() {
        _error = null;
        _short = false;
        _sent = r.value!;
        _wait = _sent.resendIn.inSeconds;
      });
      _runTimer();
      UiToast.success(context.t('أرسلنا رمزاً جديداً', 'A new code is on its way'));
    } else if (r.code == 'resend_too_soon') {
      setState(() => _wait = (r.failure!.retryAfter ?? 30) + 1);
      _runTimer();
    } else {
      setState(() => _error = r.failure);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String? errorText = _short
        ? context.fieldMessage(FieldError.invalidCode)
        : (_error == null ? null : failureText(context, _error!));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        UiOtpInput(
          controller: _code,
          errorText: errorText,
          enabled: !_busy,
          onChanged: (String _) {
            if (_error != null || _short) {
              setState(() {
                _error = null;
                _short = false;
              });
            }
          },
          onCompleted: _verify,
        ),
        const SizedBox(height: 20),
        UiButton(
          label: widget.confirmLabel,
          variant: UiButtonVariant.gradient,
          size: UiButtonSize.lg,
          expand: true,
          loading: _busy,
          onPressed: () => _verify(_code.text),
        ),
        const SizedBox(height: 16),
        Center(
          child: _wait > 0
              ? Text(
                  context.t(
                    'يمكنك طلب رمز جديد بعد ${ltr(clockMmSs(_wait))}',
                    'You can ask for a new code in ${clockMmSs(_wait)}',
                  ),
                  style: context.tMutedSm,
                  textAlign: TextAlign.center,
                )
              : UiButton(
                  label: context.t('إعادة إرسال الرمز', 'Send the code again'),
                  variant: UiButtonVariant.link,
                  loading: _resending,
                  onPressed: _resend,
                ),
        ),
        if (_sent.testCode case final String code) ...<Widget>[
          const SizedBox(height: 16),
          UiAlert(
            variant: UiAlertVariant.info,
            icon: Icons.science_outlined,
            title: context.t('خادم تجريبي', 'Test server'),
            description: context.t(
              'لم تُربط شركة رسائل SMS بعد. الرمز هو ${ltr(code)}.',
              'No SMS company is connected yet. The code is $code.',
            ),
            action: UiButton(
              label: context.t('تعبئة الرمز', 'Fill in the code'),
              variant: UiButtonVariant.secondary,
              size: UiButtonSize.sm,
              onPressed: _busy ? null : () => _code.text = code,
            ),
          ),
        ],
      ],
    );
  }
}
