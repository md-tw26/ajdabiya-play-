import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/misc_models.dart';
import 'package:ajdabiya_play/features/wallet/tx_tile.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

/// Everything about one transaction.
Future<void> showTxDetails(BuildContext context, WalletTx tx) {
  return showUiSheet<void>(
    context,
    title: context.t('تفاصيل العملية', 'Transaction details'),
    builder: (BuildContext ctx) => _TxDetails(tx: tx),
  );
}

class _TxDetails extends StatelessWidget {
  const _TxDetails({required this.tx});

  final WalletTx tx;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final AppColors c = context.appColors;
    final String? ref = tx.ref;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: 4),
        Center(
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: tx.amount > 0 ? c.success.container : p.accent,
              shape: BoxShape.circle,
            ),
            child: Icon(
              txIcon(tx.kind),
              size: 26,
              color: tx.amount > 0 ? c.success.onContainer : p.foreground,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: Text(
            txAmountText(context, tx.amount),
            style: context.tH3.copyWith(
              color: txAmountColor(context, tx),
              fontWeight: FontWeight.w800,
              fontSize: 30,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(context.bi(tx.title), style: context.tBody, textAlign: TextAlign.center),
        const SizedBox(height: 18),
        UiGroup(
          children: <Widget>[
            _Row(label: context.t('النوع', 'Type'), value: context.bi(txKindLabel(tx.kind))),
            _Row(label: context.t('التاريخ', 'Date'), value: context.fmtWhen(tx.at)),
            if (ref != null)
              _Row(
                label: context.t('رقم المرجع', 'Reference'),
                value: ltr(ref),
                onCopy: () => _copy(context, ref),
              ),
          ],
        ),
        if (tx.kind == TxKind.refund) ...<Widget>[
          const SizedBox(height: 14),
          UiAlert(
            variant: UiAlertVariant.success,
            icon: Icons.check_circle_rounded,
            title: context.t('أُعيد المبلغ', 'Money returned'),
            description: context.t(
              'أُضيف المبلغ إلى رصيد محفظتك.',
              'The amount was added back to your wallet balance.',
            ),
          ),
        ],
        const SizedBox(height: 16),
        UiButton(
          label: context.t('تم', 'Done'),
          variant: UiButtonVariant.outline,
          expand: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Future<void> _copy(BuildContext context, String ref) async {
    final String done = context.t('تم نسخ رقم المرجع', 'Reference copied');
    await Clipboard.setData(ClipboardData(text: ref));
    UiToast.success(done);
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value, this.onCopy});

  final String label;
  final String value;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: <Widget>[
          Text(label, style: context.tMuted),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              style: context.tLabel,
              textAlign: TextAlign.end,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (onCopy != null) ...<Widget>[
            const SizedBox(width: 6),
            UiIconButton(
              icon: Icons.content_copy_rounded,
              tooltip: context.t('نسخ', 'Copy'),
              size: UiButtonSize.sm,
              iconColor: p.mutedForeground,
              onPressed: onCopy,
            ),
          ],
        ],
      ),
    );
  }
}
