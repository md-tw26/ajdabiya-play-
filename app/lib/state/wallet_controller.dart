import 'dart:async';

import 'package:ajdabiya_play/core/net/api_failure.dart';
import 'package:ajdabiya_play/core/net/json.dart';
import 'package:ajdabiya_play/core/net/live_connection.dart';
import 'package:ajdabiya_play/data/json/misc_json.dart';
import 'package:ajdabiya_play/data/json/play_json.dart';
import 'package:ajdabiya_play/data/models/misc_models.dart';
import 'package:ajdabiya_play/data/models/payment_models.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/state/app_core.dart';
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:flutter/foundation.dart';

/// How a card payment ended, with the booking it was for.
class PaidByCard {
  const PaidByCard(this.payment, this.booking);

  final CardPayment payment;
  final Booking? booking;
}

/// The wallet and card payments. The balance is the server's sum of the
/// ledger; the app only shows it.
class WalletController extends ChangeNotifier {
  WalletController(this._core) {
    _hearing = _core.live.events.listen((LiveEvent event) {
      if (event.topic == 'wallet' || event.type == 'back') {
        _again.poke();
      } else if (event.topic == 'payment' && event.id == _watched) {
        _news?.call();
      }
    });
  }

  final AppCore _core;
  late final StreamSubscription<LiveEvent> _hearing;
  late final Refresher _again = Refresher(load);

  final Paged<WalletTx> history = Paged<WalletTx>('/wallet/');

  int balance = 0;

  /// Money in and out over the last 30 days.
  int moneyIn30 = 0;
  int moneyOut30 = 0;

  @override
  void dispose() {
    unawaited(_hearing.cancel());
    _again.dispose();
    super.dispose();
  }

  void reset() {
    balance = moneyIn30 = moneyOut30 = 0;
    history
      ..reset()
      ..items.clear()
      ..next = null;
    stopWaiting();
    notifyListeners();
  }

  /// Newest first.
  List<WalletTx> get txs => history.items;

  bool canPay(int amount) => balance >= amount;

  Future<void> load() async {
    if (_core.myId.isEmpty) {
      return;
    }
    await history.run(() async {
      final Json answer = await _core.get(history.path);
      balance = answer.whole('balance');
      moneyIn30 = answer.whole('in_30');
      moneyOut30 = answer.whole('out_30');
      history.items
        ..clear()
        ..addAll(answer.objects('entries').map(entryFromJson));
      history.next = answer.textOrNull('next');
    }, notifyListeners);
  }

  Future<void> more() async {
    if (!history.hasMore || history.busyMore) {
      return;
    }
    history.busyMore = true;
    notifyListeners();
    final Outcome<Json> r = await attempt(
      () => _core.get(history.path, <String, Object?>{'cursor': history.next}),
    );
    history.busyMore = false;
    if (r.ok) {
      final Set<String> known = history.items.map((WalletTx t) => t.id).toSet();
      history.items.addAll(
        r.value!.objects('entries').map(entryFromJson).where((WalletTx t) => !known.contains(t.id)),
      );
      history.next = r.value!.textOrNull('next');
    } else {
      _core.report(r.failure!);
    }
    notifyListeners();
  }

  // ----------------------------------------------------------------- cards --

  String? _watched;
  VoidCallback? _news;
  bool _waiting = false;

  /// True while the person is on the payment company's page.
  bool get waitingForCompany => _waiting;

  /// The person gave up waiting. The payment itself may still arrive; the
  /// server counts it then, and the wallet or the booking shows it.
  void stopWaiting() {
    _waiting = false;
    _news?.call();
  }

  /// Pays by card, to fill the wallet ([topUp]) or for a held booking
  /// ([bookingId]). With a real company [openPage] shows its page and this
  /// waits for the company's answer; in the sandbox [card] decides it.
  Future<Outcome<PaidByCard>> payByCard({
    int topUp = 0,
    String? bookingId,
    CardDetails? card,
    required Future<bool> Function(Uri page) openPage,
    void Function(Booking held)? onStarted,
  }) => attempt(() async {
    Json answer = await _core.post('/payments/', <String, Object?>{
      'purpose': bookingId == null ? 'topUp' : 'booking',
      if (bookingId == null) 'amount': topUp,
      'booking_id': ?bookingId,
    });
    CardPayment payment = _paymentIn(answer);
    if (answer.object('booking') case final Json held) {
      onStarted?.call(bookingFromJson(held)); // The hour is now kept for longer.
    }
    if (payment.state == PaymentState.waiting && payment.page != null) {
      if (!await openPage(payment.page!)) {
        throw const ApiFailure('page_not_opened');
      }
      answer = await _untilDecided(payment.id);
      payment = _paymentIn(answer);
    } else if (payment.state == PaymentState.waiting) {
      answer = await _core.post('/payments/${payment.id}/test-card/', <String, String>{
        'card': card?.testOutcome ?? 'test_declined',
      });
      payment = _paymentIn(answer);
    }
    if (payment.state == PaymentState.failed) {
      throw ApiFailure(payment.problem.isEmpty ? 'declined' : 'card_${payment.problem}');
    }
    _again.poke();
    final Json? booking = answer.object('booking');
    return PaidByCard(payment, booking == null ? null : bookingFromJson(booking));
  });

  static CardPayment _paymentIn(Json answer) =>
      paymentFromJson(answer.object('payment') ?? const <String, dynamic>{});

  /// Asks the server until the company decided, sooner when the live line
  /// says something happened.
  Future<Json> _untilDecided(String id) async {
    _watched = id;
    _waiting = true;
    notifyListeners();
    try {
      while (true) {
        final Outcome<Json> r = await attempt(() => _core.get('/payments/$id/'));
        if (r.ok && _paymentIn(r.value!).state != PaymentState.waiting) {
          return r.value!;
        }
        if (!r.ok && !r.failure!.unreachable) {
          throw r.failure!;
        }
        if (!_waiting) {
          throw const ApiFailure('payment_waiting');
        }
        final Completer<void> news = Completer<void>();
        void go() {
          if (!news.isCompleted) {
            news.complete();
          }
        }

        _news = go;
        final Timer timer = Timer(const Duration(seconds: 4), go);
        await news.future;
        timer.cancel();
      }
    } finally {
      _watched = null;
      _news = null;
      _waiting = false;
      notifyListeners();
    }
  }
}
