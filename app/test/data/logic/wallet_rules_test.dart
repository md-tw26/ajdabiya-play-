import 'package:ajdabiya_play/core/util/bi.dart';
import 'package:ajdabiya_play/data/logic/wallet_rules.dart';
import 'package:ajdabiya_play/data/models/misc_models.dart';
import 'package:flutter_test/flutter_test.dart';

void check(bool ok, String what) => expect(ok, isTrue, reason: what);

WalletTx tx(String id, int amount, DateTime at) => WalletTx(
  id: id,
  kind: amount > 0 ? TxKind.topUp : TxKind.payment,
  amount: amount,
  title: const Bi('x', 'x'),
  at: at,
);

void main() {
  final DateTime now = DateTime(2026, 11, 18, 12);
  final WalletTx inOk = tx('a', 100, now);
  final WalletTx outOk = tx('c', -50, now);
  final List<WalletTx> mixed = <WalletTx>[
    tx('t1', 200, DateTime(2026, 10, 3)),
    tx('t2', -120, DateTime(2026, 11, 17)),
    tx('t3', 90, DateTime(2026, 11, 2)),
    tx('t4', 300, DateTime(2025, 11, 20)), // same month number, other year
    tx('t5', 100, DateTime(2026, 11, 10)),
    tx('t6', -40, DateTime(2026, 11, 12)),
  ];

  group('Wallet rules', () {
    test('Filters', () {
      check(
        matchesTxFilter(inOk, TxFilter.all) && matchesTxFilter(outOk, TxFilter.all),
        'all matches everything',
      );
      check(
        matchesTxFilter(inOk, TxFilter.incoming) && !matchesTxFilter(outOk, TxFilter.incoming),
        'incoming',
      );
      check(
        matchesTxFilter(outOk, TxFilter.outgoing) && !matchesTxFilter(inOk, TxFilter.outgoing),
        'outgoing',
      );
    });

    test('Grouping', () {
      check(groupByMonth(const <WalletTx>[]).isEmpty, 'no transactions, no months');
      final List<TxMonth> months = groupByMonth(mixed);
      check(
        months.length == 3,
        'three months, the same month of another year is separate (got ${months.length})',
      );
      check(months[0].year == 2026 && months[0].month == 11, 'newest month first');
      check(months[1].year == 2026 && months[1].month == 10, 'then the month before');
      check(months[2].year == 2025 && months[2].month == 11, 'a year ago last');
      check(
        months[0].txs.map((WalletTx t) => t.id).join(',') == 't2,t6,t5,t3',
        'newest first inside a month (got ${months[0].txs.map((WalletTx t) => t.id).join(',')})',
      );
      check(months[0].net == -120 - 40 + 100 + 90, 'money in minus money out (got ${months[0].net})');
      check(months[1].net == 200, 'net of October');
      // The input list is not reordered.
      check(mixed.first.id == 't1', 'grouping does not sort the caller list');
    });

    test('Signed amounts', () {
      check(signedAmount(200) == '+200', 'plus');
      check(signedAmount(-120) == '−120', 'real minus sign');
      check(signedAmount(0) == '0', 'zero has no sign');
    });
  });
}
