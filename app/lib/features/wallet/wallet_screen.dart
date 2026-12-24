import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/app_gradients.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/time_format.dart' show monthName;
import 'package:ajdabiya_play/data/logic/wallet_rules.dart';
import 'package:ajdabiya_play/data/models/misc_models.dart';
import 'package:ajdabiya_play/features/wallet/top_up_sheet.dart';
import 'package:ajdabiya_play/features/wallet/tx_tile.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';

/// The wallet: what you can spend, what came in and went out, and every
/// transaction. Top up with a card from here.
class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  TxFilter _filter = TxFilter.all;
  bool _hidden = false;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Scaffold(
      appBar: UiAppBar(title: context.t('المحفظة', 'Wallet')),
      body: LoadOnce(
        load: app.wallet.load,
        child: Watch(
          on: <Listenable>[app.wallet],
          builder: (BuildContext context) => LoadGate(
            load: app.wallet.history,
            retry: app.wallet.load,
            skeleton: const _WalletSkeleton(),
            builder: (BuildContext context) {
              final List<WalletTx> all = app.wallet.txs;
              final List<WalletTx> shown = all.where((WalletTx t) => matchesTxFilter(t, _filter)).toList();
              final List<TxMonth> months = groupByMonth(shown);
              final UiPalette p = context.ui;
              return UiMaxWidth(
                maxWidth: 640,
                child: RefreshIndicator(
                  onRefresh: app.wallet.load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                    children: <Widget>[
                      _BalanceCard(
                        balance: app.wallet.balance,
                        hidden: _hidden,
                        onToggle: () => setState(() => _hidden = !_hidden),
                        onTopUp: () => showTopUpSheet(context),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        context.t(
                          'استخدم رصيدك لدفع الحجوزات ورسوم البطولات بضغطة واحدة.',
                          'Use your balance to pay for bookings and tournament fees in one tap.',
                        ),
                        style: context.tMutedSm,
                      ),
                      _header(context, context.t('آخر 30 يوماً', 'Last 30 days')),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            child: _StatCard(
                              income: true,
                              label: context.t('دخل', 'Money in'),
                              value: app.wallet.moneyIn30,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _StatCard(
                              income: false,
                              label: context.t('مصروف', 'Money out'),
                              value: app.wallet.moneyOut30,
                            ),
                          ),
                        ],
                      ),
                      _header(context, context.t('السجل', 'History')),
                      UiChipRow<TxFilter>(
                        values: TxFilter.values,
                        labelOf: (TxFilter f) => switch (f) {
                          TxFilter.all => context.t('الكل', 'All'),
                          TxFilter.incoming => context.t('الداخل', 'Money in'),
                          TxFilter.outgoing => context.t('الخارج', 'Money out'),
                        },
                        selected: _filter,
                        onSelected: (TxFilter f) => setState(() => _filter = f),
                        padding: EdgeInsets.zero,
                      ),
                      if (all.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 24),
                          child: UiEmpty(
                            icon: Icons.receipt_long_rounded,
                            title: context.t('لا توجد عمليات بعد', 'No transactions yet'),
                            description: context.t(
                              'اشحن محفظتك وستظهر هنا كل عملية دفع أو استرداد.',
                              'Top up your wallet and every payment or refund will show up here.',
                            ),
                            action: UiButton(
                              label: context.t('شحن الرصيد', 'Top up'),
                              icon: Icons.add_rounded,
                              onPressed: () => showTopUpSheet(context),
                            ),
                          ),
                        )
                      else if (shown.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 24),
                          child: UiEmpty(
                            icon: Icons.receipt_long_rounded,
                            title: context.t('لا توجد عمليات من هذا النوع', 'Nothing of this kind'),
                            description: context.t('جرّب عرض كل العمليات.', 'Try showing all transactions.'),
                            action: UiButton(
                              label: context.t('عرض الكل', 'Show all'),
                              variant: UiButtonVariant.outline,
                              onPressed: () => setState(() => _filter = TxFilter.all),
                            ),
                          ),
                        )
                      else
                        for (final TxMonth m in months) ...<Widget>[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    '${monthName(m.month, arabic: context.isArabic)} ${m.year}',
                                    style: context.tLabel,
                                  ),
                                ),
                                Text(
                                  '${context.t('الصافي', 'Net')} ${txAmountText(context, m.net)}',
                                  style: context.tMutedSm.copyWith(color: p.mutedForeground),
                                ),
                              ],
                            ),
                          ),
                          UiGroup(children: <Widget>[for (final WalletTx t in m.txs) TxTile(tx: t)]),
                        ],
                      NextPage(list: app.wallet.history, more: app.wallet.more),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, String title) =>
      UiSectionHeader(title: title, padding: const EdgeInsets.fromLTRB(2, 24, 2, 10));
}

/// The balance on the brand gradient. White ink is only allowed on the
/// "action" crop of the gradient, and text here stays at full white.
class _BalanceCard extends StatelessWidget {
  const _BalanceCard({
    required this.balance,
    required this.hidden,
    required this.onToggle,
    required this.onTopUp,
  });

  final int balance;
  final bool hidden;
  final VoidCallback onToggle;
  final VoidCallback onTopUp;

  @override
  Widget build(BuildContext context) {
    const Color ink = Colors.white;
    return Container(
      decoration: const BoxDecoration(gradient: AppGradients.action, borderRadius: UiRadius.rXl),
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(color: ink.withValues(alpha: 0.2), shape: BoxShape.circle),
                child: const Icon(Icons.account_balance_wallet_rounded, size: 18, color: ink),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.t('الرصيد المتاح', 'Available balance'),
                  style: context.tLabel.copyWith(color: ink),
                ),
              ),
              UiIconButton(
                icon: hidden ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                tooltip: hidden
                    ? context.t('إظهار الرصيد', 'Show balance')
                    : context.t('إخفاء الرصيد', 'Hide balance'),
                iconColor: ink,
                onPressed: onToggle,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                hidden ? '••••' : context.fmtMoney(balance),
                style: context.tH3.copyWith(
                  color: ink,
                  fontSize: 40,
                  height: 1.15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: _WhitePill(
              label: context.t('شحن الرصيد', 'Top up'),
              icon: Icons.add_rounded,
              onTap: onTopUp,
            ),
          ),
        ],
      ),
    );
  }
}

/// A white button for use on the gradient.
class _WhitePill extends StatelessWidget {
  const _WhitePill({required this.label, required this.icon, required this.onTap});

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color ink = AppGradients.action.colors.last;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: UiPressable(
        onTap: onTap,
        semanticLabel: label,
        builder: (BuildContext context, Set<WidgetState> s) => AnimatedContainer(
          duration: UiMotion.fast,
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: s.contains(WidgetState.pressed) ? 0.88 : 1),
            borderRadius: UiRadius.rLg,
            boxShadow: s.contains(WidgetState.focused) ? context.ui.focusRing(Colors.white) : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 20, color: ink),
              const SizedBox(width: 8),
              Text(
                label,
                style: context.tLabel.copyWith(color: ink, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.income, required this.label, required this.value});

  final bool income;
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final AppColors c = context.appColors;
    final String text = value == 0 ? context.fmtMoney(0) : txAmountText(context, income ? value : -value);
    return UiCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: income ? c.success.container : p.accent,
              borderRadius: BorderRadius.circular(UiRadius.lg),
            ),
            child: Icon(
              income ? Icons.south_west_rounded : Icons.north_east_rounded,
              size: 18,
              color: income ? c.success.onContainer : p.foreground,
            ),
          ),
          const SizedBox(height: 10),
          Text(label, style: context.tMutedSm, maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              text,
              style: context.tTitle.copyWith(
                fontWeight: FontWeight.w800,
                color: income && value > 0 ? c.success.color : p.foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WalletSkeleton extends StatelessWidget {
  const _WalletSkeleton();

  @override
  Widget build(BuildContext context) => const UiMaxWidth(
    maxWidth: 640,
    child: SingleChildScrollView(
      physics: NeverScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        children: <Widget>[
          UiSkeleton(height: 190, radius: 14),
          SizedBox(height: 24),
          ListSkeleton(square: true, padding: EdgeInsets.zero),
        ],
      ),
    ),
  );
}
