import 'dart:async';

import 'package:ajdabiya_play/core/net/api_failure.dart';
import 'package:ajdabiya_play/core/net/json.dart';
import 'package:ajdabiya_play/core/net/live_connection.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/data/json/play_json.dart';
import 'package:ajdabiya_play/data/logic/booking_rules.dart';
import 'package:ajdabiya_play/data/models/payment_models.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/state/app_core.dart';
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:ajdabiya_play/state/wallet_controller.dart';
import 'package:flutter/foundation.dart';

enum SlotState { free, booked, mine, held, past }

class SlotInfo {
  const SlotInfo(this.start, this.state);

  final DateTime start;
  final SlotState state;

  bool get selectable => state == SlotState.free;
}

/// A stretch of time that is taken at a pitch.
class BusyTime {
  const BusyTime(this.start, this.end, this.state);

  final DateTime start;
  final DateTime end;
  final SlotState state;

  bool overlaps(DateTime from, DateTime to) => start.isBefore(to) && from.isBefore(end);
}

/// The reviews of one pitch.
class ReviewList extends Load {
  List<VenueReview> reviews = const <VenueReview>[];
  bool canReview = false;
}

/// Pitches, their free hours, and my bookings.
///
/// The app never decides that an hour is free. It shows what the server said a
/// moment ago, and the server decides again when the hour is held and when it
/// is paid; its database refuses two bookings of the same minutes.
class BookingController extends ChangeNotifier {
  BookingController(this._core, this._wallet) {
    _hearing = _core.live.events.listen(_hear);
  }

  final AppCore _core;
  final WalletController _wallet;
  late final StreamSubscription<LiveEvent> _hearing;
  late final Refresher _again = Refresher(loadMine);

  @override
  void dispose() {
    unawaited(_hearing.cancel());
    _again.dispose();
    _holdTimer?.cancel();
    super.dispose();
  }

  void reset() {
    _busy.clear();
    _mine = const <Booking>[];
    _reviews.clear();
    _setHold(null);
    for (final Load l in <Load>[venuesLoad, hoursLoad, mineLoad]) {
      l.reset();
    }
    notifyListeners();
  }

  void _hear(LiveEvent event) {
    if (event.topic == 'availability' && hoursLoad.ready) {
      unawaited(attempt(() => _readHours(event.id)));
    } else if (event.topic == 'bookings') {
      _again.poke();
    } else if (event.type == 'back' && hoursLoad.ready) {
      unawaited(loadHours());
      _again.poke();
    }
  }

  // --------------------------------------------------------------- pitches --

  final Load venuesLoad = Load();

  Future<void> loadVenues() => venuesLoad.run(() async {
    final Json answer = await _core.get('/venues/');
    answer.objects('venues').map(venueFromJson).forEach(_core.directory.putVenue);
  }, notifyListeners);

  Future<Outcome<void>> loadVenue(String venueId) => attempt(() async {
    final Json answer = await _core.get('/venues/$venueId/');
    _core.directory.putVenue(venueFromJson(answer.object('venue') ?? const <String, dynamic>{}));
  });

  bool isFavorite(String venueId) => _core.directory.venue(venueId)?.favorite ?? false;

  List<Venue> get favoriteVenues => _core.directory.venues.where((Venue v) => v.favorite).toList();

  Future<void> toggleFavorite(String venueId) async {
    final bool on = !isFavorite(venueId);
    final Outcome<Json> r = await attempt(
      () => on ? _core.put('/venues/$venueId/favorite/') : _core.delete('/venues/$venueId/favorite/'),
    );
    if (r.ok) {
      await loadVenue(venueId);
      notifyListeners();
    } else {
      _core.report(r.failure!);
    }
  }

  // ------------------------------------------------------------ free hours --

  final Load hoursLoad = Load();
  final Map<String, List<BusyTime>> _busy = <String, List<BusyTime>>{};

  /// What is taken at every pitch for the coming two weeks.
  Future<void> loadHours() => hoursLoad.run(() => _readHours(null), notifyListeners);

  Future<void> _readHours(String? venueId) async {
    final Json answer = await _core.get('/availability/', <String, Object?>{'days': 15, 'venue': venueId});
    final Json busy = answer.object('busy') ?? const <String, dynamic>{};
    if (venueId == null) {
      _busy.clear();
    } else {
      _busy.remove(venueId);
    }
    for (final String id in busy.keys) {
      _busy[id] = <BusyTime>[
        for (final Json j in busy.objects(id))
          BusyTime(j.time('start'), j.time('end'), j.named('state', SlotState.values, SlotState.booked)),
      ];
    }
    notifyListeners();
  }

  /// Every hourly start on [day] with what is on it.
  List<SlotInfo> slotsFor(Venue venue, DateTime day, int minutes) {
    final DateTime now = clockNow();
    final List<BusyTime> busy = _busy[venue.id] ?? const <BusyTime>[];
    return startTimes(venue, day, minutes).map((DateTime start) {
      if (!start.isAfter(now)) {
        return SlotInfo(start, SlotState.past);
      }
      final DateTime end = start.add(Duration(minutes: minutes));
      final Set<SlotState> found = <SlotState>{
        for (final BusyTime b in busy)
          if (b.overlaps(start, end)) b.state,
      };
      for (final SlotState s in const <SlotState>[SlotState.mine, SlotState.booked, SlotState.held]) {
        if (found.contains(s)) {
          return SlotInfo(start, s);
        }
      }
      return SlotInfo(start, SlotState.free);
    }).toList();
  }

  /// How many free hours a pitch has on [day], for the cards.
  int freeSlots(Venue venue, DateTime day) =>
      slotsFor(venue, day, 60).where((SlotInfo s) => s.selectable).length;

  // --------------------------------------------------------------- holding --

  Booking? _hold;
  Timer? _holdTimer;

  /// The hour kept for me while I pay, until its time runs out.
  Booking? get hold => (_hold?.holdUntil?.isAfter(clockNow()) ?? false) ? _hold : null;

  void _setHold(Booking? b) {
    _holdTimer?.cancel();
    _hold = b;
    final DateTime? until = b?.holdUntil;
    if (until != null) {
      final Duration wait = until.difference(clockNow()) + const Duration(milliseconds: 100);
      _holdTimer = Timer(wait.isNegative ? Duration.zero : wait, () {
        _hold = null;
        notifyListeners();
      });
    }
  }

  /// Keeps an hour for five minutes. "slot_taken" when someone was faster.
  Future<Outcome<Booking>> startHold(String venueId, DateTime start, int minutes) => attempt(() async {
    final Json answer = await _core.post('/bookings/hold/', <String, Object>{
      'venue_id': venueId,
      'start': toServerTime(start),
      'minutes': minutes,
    });
    final Booking b = _bookingIn(answer);
    _setHold(b);
    notifyListeners();
    return b;
  });

  /// Lets the hour go: the person went back.
  void releaseHold() {
    if (_hold == null) {
      return;
    }
    _setHold(null);
    notifyListeners();
    unawaited(attempt(() => _core.delete('/bookings/hold/')));
  }

  static Booking _bookingIn(Json answer) =>
      bookingFromJson(answer.object('booking') ?? const <String, dynamic>{});

  // --------------------------------------------------------------- booking --

  /// Turns the held hour into a booking.
  Future<Outcome<Booking>> confirm({
    required PayMethod method,
    CardDetails? card,
    required Future<bool> Function(Uri page) openPage,
  }) async {
    final Booking? held = _hold;
    if (held == null) {
      return const Outcome<Booking>.fail(_expired);
    }
    final Outcome<Booking> r;
    if (method == PayMethod.card) {
      final Outcome<PaidByCard> paid = await _wallet.payByCard(
        bookingId: held.id,
        card: card,
        openPage: openPage,
        onStarted: _setHold,
      );
      if (!paid.ok) {
        r = Outcome<Booking>.fail(paid.failure!);
      } else if (paid.value!.payment.toWallet || paid.value!.booking == null) {
        r = const Outcome<Booking>.fail(_paidTooLate);
      } else {
        r = Outcome<Booking>.ok(paid.value!.booking!);
      }
    } else {
      r = await attempt(
        () async => _bookingIn(
          await _core.post('/bookings/${held.id}/confirm/', <String, String>{'method': method.name}),
        ),
      );
    }
    if (r.ok || <String>{'hold_expired', 'slot_taken', 'paid_too_late', 'not_found'}.contains(r.code)) {
      _setHold(null);
      _again.poke();
    }
    if (r.ok) {
      _put(r.value!);
    }
    notifyListeners();
    return r;
  }

  static const ApiFailure _expired = ApiFailure('hold_expired');
  static const ApiFailure _paidTooLate = ApiFailure('paid_too_late');

  // ----------------------------------------------------------- my bookings --

  final Load mineLoad = Load();
  List<Booking> _mine = const <Booking>[];

  Future<void> loadMine() async {
    if (_core.myId.isEmpty) {
      return;
    }
    await mineLoad.run(() async {
      final Json answer = await _core.get('/bookings/');
      _mine = answer.objects('bookings').map(bookingFromJson).toList();
    }, notifyListeners);
  }

  void _put(Booking b) => _mine = <Booking>[
    b,
    for (final Booking x in _mine)
      if (x.id != b.id) x,
  ];

  Booking? byId(String id) => _mine.where((Booking b) => b.id == id).firstOrNull;

  /// Booked and not over, soonest first.
  List<Booking> get upcoming =>
      _mine.where((Booking b) => b.active && b.end.isAfter(clockNow())).toList()
        ..sort((Booking a, Booking b) => a.start.compareTo(b.start));

  /// Past and cancelled, newest first.
  List<Booking> get history =>
      _mine.where((Booking b) => !(b.active && b.end.isAfter(clockNow()))).toList()
        ..sort((Booking a, Booking b) => b.start.compareTo(a.start));

  RefundTier tierFor(Booking b) => refundTier(b.start, clockNow());

  int refundFor(Booking b) => b.paid ? refundAmount(b.total, b.start, clockNow()) : 0;

  bool canCancel(Booking b) => b.userId == _core.myId && b.active && b.start.isAfter(clockNow());

  Future<Outcome<Booking>> cancel(String id) => attempt(() async {
    final Booking b = _bookingIn(await _core.post('/bookings/$id/cancel/'));
    _put(b);
    notifyListeners();
    return b;
  });

  // --------------------------------------------------------------- reviews --

  final Map<String, ReviewList> _reviews = <String, ReviewList>{};

  ReviewList reviewsOf(String venueId) => _reviews.putIfAbsent(venueId, ReviewList.new);

  Future<void> loadReviews(String venueId) => reviewsOf(venueId)
      .run(() async => _keepReviews(venueId, await _core.get('/venues/$venueId/reviews/')), notifyListeners);

  void _keepReviews(String venueId, Json answer) {
    reviewsOf(venueId)
      ..reviews = answer.objects('reviews').map(reviewFromJson).toList()
      ..canReview = answer.flag('can_review');
    _core.directory.putVenue(venueFromJson(answer.object('venue') ?? const <String, dynamic>{}));
  }

  /// Only people who played at a pitch can review it, once.
  Future<Outcome<void>> addReview(String venueId, int stars, String text) => attempt(() async {
    _keepReviews(
      venueId,
      await _core.post('/venues/$venueId/reviews/', <String, Object>{'stars': stars, 'text': text.trim()}),
    );
    notifyListeners();
  });
}
