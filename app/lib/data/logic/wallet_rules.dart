import 'package:ajdabiya_play/data/models/misc_models.dart';

/// The chips above the wallet history.
enum TxFilter { all, incoming, outgoing }

bool matchesTxFilter(WalletTx t, TxFilter f) => switch (f) {
  TxFilter.all => true,
  TxFilter.incoming => t.amount > 0,
  TxFilter.outgoing => t.amount < 0,
};

/// One calendar month of the history, newest first.
class TxMonth {
  TxMonth({required this.year, required this.month}) : txs = <WalletTx>[];

  final int year;
  final int month;
  final List<WalletTx> txs;

  /// Money in minus money out this month.
  int get net => txs.fold<int>(0, (int sum, WalletTx t) => sum + t.amount);
}

/// Groups [txs] by calendar month: the newest month first, and inside each
/// month the newest transaction first.
List<TxMonth> groupByMonth(Iterable<WalletTx> txs) {
  final List<WalletTx> sorted = <WalletTx>[...txs]..sort((WalletTx a, WalletTx b) => b.at.compareTo(a.at));
  final List<TxMonth> months = <TxMonth>[];
  for (final WalletTx t in sorted) {
    if (months.isEmpty || months.last.year != t.at.year || months.last.month != t.at.month) {
      months.add(TxMonth(year: t.at.year, month: t.at.month));
    }
    months.last.txs.add(t);
  }
  return months;
}

/// "+200" / "−120" / "0". The minus is the real minus sign, not a hyphen.
String signedAmount(int amount) {
  if (amount == 0) {
    return '0';
  }
  return '${amount > 0 ? '+' : '−'}${amount.abs()}';
}
