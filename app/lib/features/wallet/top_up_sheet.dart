import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/net/api_failure.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/input_formatters.dart';
import 'package:ajdabiya_play/data/models/payment_models.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/open_link.dart';
import 'package:ajdabiya_play/shared/widgets/card_form.dart';
import 'package:ajdabiya_play/state/auth_controller.dart' show AppRules;
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:ajdabiya_play/state/wallet_controller.dart' show PaidByCard;
import 'package:flutter/services.dart' show FilteringTextInputFormatter, TextInputFormatter;

const List<int> kTopUpPresets = <int>[20, 50, 100, 200];

/// Add money to the wallet: with a card, or at the team's desk where no
/// payment company is connected yet.
Future<void> showTopUpSheet(BuildContext context) {
  final bool cards = context.app.auth.rules.cards;
  return showUiSheet<void>(
    context,
    title: context.t('شحن المحفظة', 'Top up wallet'),
    builder: (BuildContext ctx) => cards ? const _TopUpForm() : const _CashDesk(),
  );
}

class _CashDesk extends StatelessWidget {
  const _CashDesk();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        UiAlert(
          icon: Icons.storefront_outlined,
          title: context.t('الشحن نقداً حالياً', 'Cash only for now'),
          description: context.t(
            'لم يُفتح الدفع بالبطاقة بعد. ادفع نقداً لفريق أجدابيا بلاي فيضيف المبلغ إلى محفظتك. راسلنا لتعرف أين.',
            'Card payments are not open yet. Pay the AjdabiyaPlay team in cash and they add it to your wallet. Message us to ask where.',
          ),
        ),
        const SizedBox(height: 16),
        UiButton(
          label: context.t('راسل الفريق', 'Message the team'),
          icon: Icons.forum_outlined,
          size: UiButtonSize.lg,
          expand: true,
          onPressed: () {
            final NavigatorState navigator = Navigator.of(context);
            navigator.pop();
            openSupport(navigator.context);
          },
        ),
      ],
    );
  }
}

class _TopUpForm extends StatefulWidget {
  const _TopUpForm();

  @override
  State<_TopUpForm> createState() => _TopUpFormState();
}

class _TopUpFormState extends State<_TopUpForm> {
  final GlobalKey<CardFormState> _card = GlobalKey<CardFormState>();
  final TextEditingController _custom = TextEditingController();
  int _amount = 50;
  ApiFailure? _failure;
  bool _busy = false;

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  AppRules get _rules => context.app.auth.rules;

  bool get _amountOk => _amount >= _rules.topUpLeast && _amount <= _rules.topUpMost;

  void _onCustom(String text) {
    setState(() {
      _failure = null;
      _amount = int.tryParse(text.trim()) ?? 0;
    });
  }

  Future<void> _pay() async {
    if (_busy) {
      return;
    }
    FocusScope.of(context).unfocus();
    if (!_amountOk) {
      setState(() {});
      return;
    }
    final (bool ready, CardDetails? card) = readCard(context, _card);
    if (!ready) {
      return;
    }
    setState(() {
      _busy = true;
      _failure = null;
    });
    final AppState app = context.app;
    final int amount = _amount;
    final String added = context.t(
      'أُضيف ${context.fmtMoney(amount)} إلى محفظتك',
      '${context.fmtMoney(amount)} added to your wallet',
    );
    final Outcome<PaidByCard> r = await app.wallet.payByCard(
      topUp: amount,
      card: card,
      openPage: (Uri page) => openLink(context, page),
    );
    if (r.ok) {
      UiToast.success(added);
    }
    if (!mounted) {
      return;
    }
    if (r.ok) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _busy = false;
        _failure = r.failure;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final bool typed = _custom.text.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: 4),
        Text(context.t('المبلغ', 'Amount'), style: context.tLabel),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final int v in kTopUpPresets)
              UiChip(
                label: context.fmtMoney(v),
                selected: !typed && _amount == v,
                onTap: () => setState(() {
                  _custom.clear();
                  _amount = v;
                  _failure = null;
                }),
              ),
          ],
        ),
        const SizedBox(height: 12),
        UiTextField(
          controller: _custom,
          hint: context.t('أو اكتب مبلغاً آخر', 'Or type another amount'),
          leading: const Icon(Icons.payments_outlined),
          keyboardType: TextInputType.number,
          textDirection: TextDirection.ltr,
          maxLength: 4,
          inputFormatters: <TextInputFormatter>[
            const WesternDigitsFormatter(),
            FilteringTextInputFormatter.digitsOnly,
          ],
          errorText: typed && !_amountOk
              ? context.t(
                  'من ${context.fmtMoney(_rules.topUpLeast)} إلى ${context.fmtMoney(_rules.topUpMost)}',
                  'Between ${context.fmtMoney(_rules.topUpLeast)} and ${context.fmtMoney(_rules.topUpMost)}',
                )
              : null,
          onChanged: _onCustom,
        ),
        const SizedBox(height: 20),
        Text(context.t('بطاقة الدفع', 'Payment card'), style: context.tLabel),
        const SizedBox(height: 10),
        CardSection(card: _card, onSubmitted: _pay),
        if (_failure != null) ...<Widget>[
          const SizedBox(height: 12),
          UiAlert(
            variant: UiAlertVariant.destructive,
            icon: Icons.error_outline_rounded,
            title: context.t('لم تتم العملية', 'Payment not completed'),
            description: failureText(context, _failure!),
          ),
        ],
        const SizedBox(height: 20),
        UiButton(
          label: context.t(
            'ادفع ${context.fmtMoney(_amountOk ? _amount : 0)}',
            'Pay ${context.fmtMoney(_amountOk ? _amount : 0)}',
          ),
          icon: Icons.lock_outline_rounded,
          variant: UiButtonVariant.gradient,
          size: UiButtonSize.lg,
          expand: true,
          loading: _busy,
          onPressed: _amountOk ? _pay : null,
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(Icons.shield_outlined, size: 14, color: p.mutedForeground),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                context.t('لا نحفظ رقم بطاقتك أبداً.', 'We never store your card number.'),
                style: context.tMutedSm,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
