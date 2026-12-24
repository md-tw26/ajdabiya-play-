import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/features/wallet/top_up_sheet.dart';
import 'package:ajdabiya_play/shared/widgets/card_form.dart';

/// The way to pay when nothing was chosen yet: the wallet if it covers
/// [total], otherwise the card, or cash where cards are not open yet.
PayMethod defaultPayMethod(AppState app, int total) =>
    app.wallet.canPay(total) ? PayMethod.wallet : (app.auth.rules.cards ? PayMethod.card : PayMethod.cash);

/// Wallet, card or cash for a pitch, with the card part under the card
/// option. Used by the booking screen and by "create a match".
class PayMethodPicker extends StatelessWidget {
  const PayMethodPicker({
    super.key,
    required this.method,
    required this.total,
    required this.onChanged,
    required this.cardKey,
    this.onCardSubmitted,
  });

  final PayMethod method;

  /// What would be charged, to tell whether the wallet covers it.
  final int total;
  final ValueChanged<PayMethod> onChanged;
  final GlobalKey<CardFormState> cardKey;
  final VoidCallback? onCardSubmitted;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.wallet],
      builder: (BuildContext context) {
        final bool canWallet = app.wallet.canPay(total);
        final String balance = context.fmtMoney(app.wallet.balance);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            UiOptionCard(
              selected: method == PayMethod.wallet,
              onTap: canWallet ? () => onChanged(PayMethod.wallet) : null,
              title: context.bi(PayMethod.wallet.label),
              subtitle: canWallet
                  ? context.t('رصيدك $balance', 'Balance $balance')
                  : context.t('رصيدك $balance لا يكفي', 'Balance $balance is not enough'),
              leading: const Icon(Icons.account_balance_wallet_outlined, size: 22),
              trailing: canWallet
                  ? null
                  : UiButton(
                      label: context.t('شحن', 'Top up'),
                      size: UiButtonSize.sm,
                      variant: UiButtonVariant.outline,
                      onPressed: () => showTopUpSheet(context),
                    ),
            ),
            if (app.auth.rules.cards) ...<Widget>[
              const SizedBox(height: 8),
              UiOptionCard(
                selected: method == PayMethod.card,
                onTap: () => onChanged(PayMethod.card),
                title: context.bi(PayMethod.card.label),
                subtitle: context.t('ادفع الآن بالبطاقة', 'Pay now by card'),
                leading: const Icon(Icons.credit_card_rounded, size: 22),
              ),
              if (method == PayMethod.card) ...<Widget>[
                const SizedBox(height: 14),
                CardSection(card: cardKey, onSubmitted: onCardSubmitted),
              ],
            ],
            const SizedBox(height: 8),
            UiOptionCard(
              selected: method == PayMethod.cash,
              onTap: () => onChanged(PayMethod.cash),
              title: context.bi(PayMethod.cash.label),
              subtitle: context.t(
                'لا يُخصم شيء الآن. تدفع لصاحب الملعب عند الوصول.',
                'Nothing is charged now. You pay the pitch owner on arrival.',
              ),
              leading: const Icon(Icons.payments_outlined, size: 22),
            ),
          ],
        );
      },
    );
  }
}
