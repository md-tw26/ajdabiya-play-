import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/bi.dart';
import 'package:ajdabiya_play/data/logic/wallet_rules.dart';
import 'package:ajdabiya_play/data/models/misc_models.dart';
import 'package:ajdabiya_play/features/wallet/tx_details_sheet.dart';

IconData txIcon(TxKind k) => switch (k) {
  TxKind.topUp => Icons.add_card_rounded,
  TxKind.payment => Icons.sports_soccer_rounded,
  TxKind.refund => Icons.undo_rounded,
  TxKind.prize => Icons.emoji_events_rounded,
  TxKind.transfer => Icons.swap_horiz_rounded,
};

Bi txKindLabel(TxKind k) => switch (k) {
  TxKind.topUp => const Bi('شحن الرصيد', 'Top-up'),
  TxKind.payment => const Bi('دفع', 'Payment'),
  TxKind.refund => const Bi('استرداد', 'Refund'),
  TxKind.prize => const Bi('جائزة', 'Prize'),
  TxKind.transfer => const Bi('تحويل', 'Transfer'),
};

/// "+200 د.ل" or "−120 د.ل".
String txAmountText(BuildContext context, int amount) =>
    context.fmtMoney(amount.abs(), sign: signedAmount(amount).replaceAll(RegExp(r'[0-9]'), ''));

/// The colour of an amount: green for money in, plain for money out.
Color txAmountColor(BuildContext context, WalletTx t) =>
    t.amount > 0 ? context.appColors.success.color : context.ui.foreground;

/// One row of the wallet history. Tap for the details.
class TxTile extends StatelessWidget {
  const TxTile({super.key, required this.tx});

  final WalletTx tx;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final AppColors c = context.appColors;
    final bool income = tx.amount > 0;
    final String title = context.bi(tx.title);
    final String amount = txAmountText(context, tx.amount);
    return UiPressable(
      onTap: () => showTxDetails(context, tx),
      semanticLabel: '$title, $amount, ${context.fmtWhen(tx.at)}',
      builder: (BuildContext context, Set<WidgetState> s) => Container(
        color: s.contains(WidgetState.hovered) ? p.accent.withValues(alpha: 0.5) : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: <Widget>[
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: income ? c.success.container : p.accent,
                borderRadius: BorderRadius.circular(UiRadius.lg),
              ),
              child: Icon(txIcon(tx.kind), size: 20, color: income ? c.success.onContainer : p.foreground),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: context.tLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(
                    context.fmtWhen(tx.at),
                    style: context.tMutedSm,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              amount,
              style: context.tLabel.copyWith(color: txAmountColor(context, tx), fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }
}
