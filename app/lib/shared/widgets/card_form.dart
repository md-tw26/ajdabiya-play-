import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/card_rules.dart';
import 'package:ajdabiya_play/core/util/input_formatters.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/core/util/validators.dart';
import 'package:ajdabiya_play/data/models/payment_models.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter, TextInputFormatter;

/// Shown while the server uses its pretend payment company: the test cards, so
/// anyone can try every outcome.
class DemoCardHint extends StatelessWidget {
  const DemoCardHint({super.key});

  @override
  Widget build(BuildContext context) {
    return UiAlert(
      variant: UiAlertVariant.info,
      icon: Icons.science_outlined,
      title: context.t('دفع تجريبي', 'Demo payment'),
      description: context.t(
        'الخادم في وضع التجربة ولا يُخصم مال حقيقي. استخدم ${ltr('4242\u00A04242\u00A04242\u00A04242')} مع أي تاريخ قادم وأي 3 أرقام. البطاقة ${ltr('4000\u00A00000\u00A00000\u00A00002')} تُرفض، و${ltr('4000\u00A00000\u00A00000\u00A09995')} رصيدها غير كافٍ. لا تُدخل بطاقتك الحقيقية.',
        'The server is in test mode and no real money moves. Use 4242 4242 4242 4242 with any future date and any 3 digits. 4000 0000 0000 0002 is declined; 4000 0000 0000 9995 has no funds. Do not enter your real card.',
      ),
    );
  }
}

/// Card number, expiry, CVC and the name on the card. Call [validated] on
/// its state (through a `GlobalKey<CardFormState>`) to check the fields and
/// get the [CardDetails], or null when something is wrong.
class CardForm extends StatefulWidget {
  const CardForm({super.key, this.onSubmitted});

  /// The keyboard's "done" on the last field.
  final VoidCallback? onSubmitted;

  @override
  State<CardForm> createState() => CardFormState();
}

class CardFormState extends State<CardForm> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _number = TextEditingController();
  final TextEditingController _expiry = TextEditingController();
  final TextEditingController _cvc = TextEditingController();
  final TextEditingController _holder = TextEditingController();

  @override
  void dispose() {
    _number.dispose();
    _expiry.dispose();
    _cvc.dispose();
    _holder.dispose();
    super.dispose();
  }

  /// Checks every field (showing the errors) and returns the card, or null.
  CardDetails? validated() {
    if (!(_form.currentState?.validate() ?? false)) {
      return null;
    }
    return CardDetails(
      number: _number.text.replaceAll(RegExp(r'[^0-9]'), ''),
      expiry: _expiry.text.trim(),
      cvc: _cvc.text.trim(),
      holder: _holder.text.trim(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final CardBrand brand = cardBrand(_number.text);
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          UiTextFormField(
            controller: _number,
            label: context.t('رقم البطاقة', 'Card number'),
            hint: '0000 0000 0000 0000',
            leading: const Icon(Icons.credit_card_rounded),
            trailing: brand == CardBrand.other
                ? null
                : Padding(
                    padding: const EdgeInsetsDirectional.only(end: 12),
                    child: Text(
                      brand == CardBrand.visa ? 'VISA' : 'Mastercard',
                      style: context.tSmall.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            textInputAction: TextInputAction.next,
            autofillHints: const <String>[AutofillHints.creditCardNumber],
            inputFormatters: <TextInputFormatter>[
              const WesternDigitsFormatter(),
              FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]')),
              const CardNumberFormatter(),
            ],
            onChanged: (_) => setState(() {}),
            validator: (String? v) => luhnValid(v ?? '')
                ? null
                : context.t('رقم البطاقة غير صحيح', 'That card number is not valid'),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: UiTextFormField(
                  controller: _expiry,
                  label: context.t('الانتهاء', 'Expiry'),
                  hint: 'MM/YY',
                  keyboardType: TextInputType.number,
                  textDirection: TextDirection.ltr,
                  textInputAction: TextInputAction.next,
                  autofillHints: const <String>[AutofillHints.creditCardExpirationDate],
                  inputFormatters: <TextInputFormatter>[
                    const WesternDigitsFormatter(),
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9/]')),
                    const ExpiryFormatter(),
                  ],
                  validator: (String? v) =>
                      expiryValid(v ?? '', clockNow()) ? null : context.t('تاريخ غير صحيح', 'Check the date'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: UiTextFormField(
                  controller: _cvc,
                  label: 'CVC',
                  hint: '123',
                  isPassword: true,
                  keyboardType: TextInputType.number,
                  textDirection: TextDirection.ltr,
                  textInputAction: TextInputAction.next,
                  maxLength: 4,
                  autofillHints: const <String>[AutofillHints.creditCardSecurityCode],
                  inputFormatters: <TextInputFormatter>[
                    const WesternDigitsFormatter(),
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  validator: (String? v) => (v ?? '').trim().length >= 3
                      ? null
                      : context.t('3 أرقام على الأقل', 'At least 3 digits'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          UiTextFormField(
            controller: _holder,
            label: context.t('الاسم على البطاقة', 'Name on card'),
            leading: const Icon(Icons.person_outline_rounded),
            textInputAction: TextInputAction.done,
            capitalization: TextCapitalization.characters,
            autofillHints: const <String>[AutofillHints.creditCardName],
            onSubmitted: (_) => widget.onSubmitted?.call(),
            validator: (String? v) {
              final FieldError? e = validateName(v);
              return e == null ? null : context.fieldMessage(e);
            },
          ),
        ],
      ),
    );
  }
}

/// The card part of any payment. In test mode it is the form above; with a
/// real company the card is typed on the company's own page, so all this says
/// is what will happen, and then that we are waiting for the answer.
class CardSection extends StatelessWidget {
  const CardSection({super.key, required this.card, this.onSubmitted});

  final GlobalKey<CardFormState> card;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.auth, app.wallet],
      builder: (BuildContext context) {
        if (app.wallet.waitingForCompany) {
          return UiAlert(
            icon: Icons.hourglass_top_rounded,
            title: context.t('ننتظر تأكيد شركة الدفع', 'Waiting for the payment company'),
            description: context.t(
              'أكمل الدفع في الصفحة التي فتحناها. سيتحدث هذا وحده حين يصلنا التأكيد.',
              'Finish on the page we opened. This updates by itself when the answer arrives.',
            ),
            action: Align(
              alignment: AlignmentDirectional.centerStart,
              child: UiButton(
                label: context.t('لم أعد أريد الانتظار', 'Stop waiting'),
                variant: UiButtonVariant.outline,
                size: UiButtonSize.sm,
                onPressed: app.wallet.stopWaiting,
              ),
            ),
          );
        }
        if (!app.auth.rules.sandboxPayments) {
          return UiAlert(
            icon: Icons.open_in_new_rounded,
            title: context.t('صفحة دفع آمنة', 'A secure payment page'),
            description: context.t(
              'نفتح لك صفحة شركة الدفع لتكتب بيانات بطاقتك هناك. لا تمر أرقامها عبر هذا التطبيق.',
              'We open the payment company\'s page, where you type your card. Its number never passes through this app.',
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            CardForm(key: card, onSubmitted: onSubmitted),
            const SizedBox(height: 12),
            const DemoCardHint(),
          ],
        );
      },
    );
  }
}

/// Whether the pay button can go on, and the test card when there is one.
(bool, CardDetails?) readCard(BuildContext context, GlobalKey<CardFormState> card) {
  if (!context.app.auth.rules.sandboxPayments) {
    return (true, null);
  }
  final CardDetails? typed = card.currentState?.validated();
  return (typed != null, typed);
}
