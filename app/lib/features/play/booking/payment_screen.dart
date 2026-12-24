import 'dart:async';

import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/net/api_failure.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/data/logic/play_rules.dart';
import 'package:ajdabiya_play/data/models/payment_models.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/features/play/booking/booking_confirmed_screen.dart';
import 'package:ajdabiya_play/features/play/booking/pay_method_picker.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/open_link.dart';
import 'package:ajdabiya_play/shared/venue_text.dart';
import 'package:ajdabiya_play/shared/widgets/card_form.dart';
import 'package:ajdabiya_play/state/booking_controller.dart';
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:ajdabiya_play/state/wallet_controller.dart';

/// Step two of booking: the slot is held for a few minutes while the person
/// chooses how to pay. Leaving the screen gives the slot back.
class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key, required this.venueId});

  final String venueId;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final GlobalKey<CardFormState> _card = GlobalKey<CardFormState>();
  // Kept from the start: `dispose` needs them, and may not look anything up.
  late final BookingController _booking;
  late final WalletController _wallet;
  Timer? _tick;
  PayMethod? _method;
  ApiFailure? _failure;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _booking = context.app.booking;
    _wallet = context.app.wallet;
    _tick = Timer.periodic(const Duration(seconds: 1), (Timer _) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    // The hold is given back after this frame: releasing it notifies other
    // screens, which is not allowed while the tree is being taken apart. A card
    // payment that is still open on the company's page keeps its hour.
    final BookingController booking = _booking;
    final WalletController wallet = _wallet;
    Future<void>.microtask(() => wallet.waitingForCompany ? wallet.stopWaiting() : booking.releaseHold());
    super.dispose();
  }

  Future<void> _pay(PayMethod method) async {
    if (_busy) {
      return;
    }
    CardDetails? card;
    if (method == PayMethod.card) {
      final (bool ready, CardDetails? typed) = readCard(context, _card);
      if (!ready) {
        return;
      }
      card = typed;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _failure = null;
    });
    final NavigatorState nav = Navigator.of(context);
    final Outcome<Booking> r = await _booking.confirm(
      method: method,
      card: card,
      openPage: (Uri page) => openLink(context, page),
    );
    if (!mounted) {
      return;
    }
    if (r.ok) {
      await nav.pushReplacement(
        MaterialPageRoute<void>(
          builder: (BuildContext context) => BookingConfirmedScreen(bookingId: r.value!.id),
        ),
      );
      return;
    }
    setState(() {
      _busy = false;
      _failure = r.failure;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Scaffold(
      appBar: UiAppBar(title: context.t('الدفع', 'Payment')),
      body: Watch(
        on: <Listenable>[app.booking, app.wallet],
        builder: (BuildContext context) {
          final Booking? hold = _booking.hold;
          final Venue? venue = app.directory.venue(widget.venueId);
          if (hold == null || venue == null) {
            return _Expired(failure: _failure);
          }
          final int total = hold.total;
          final PayMethod method = _method ?? defaultPayMethod(app, total);
          return Column(
            children: <Widget>[
              Expanded(
                child: UiMaxWidth(
                  maxWidth: 640,
                  child: ListView(
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                    children: <Widget>[
                      _HoldTimer(hold: hold),
                      const SizedBox(height: 14),
                      _Summary(venue: venue, hold: hold, total: total),
                      const SizedBox(height: 20),
                      Text(context.t('طريقة الدفع', 'Pay with'), style: context.tLabel),
                      const SizedBox(height: 10),
                      PayMethodPicker(
                        method: method,
                        total: total,
                        cardKey: _card,
                        onChanged: (PayMethod m) => setState(() => _method = m),
                        onCardSubmitted: () => _pay(method),
                      ),
                      if (_failure != null) ...<Widget>[
                        const SizedBox(height: 14),
                        UiAlert(
                          variant: UiAlertVariant.destructive,
                          icon: Icons.error_outline_rounded,
                          title: context.t('لم يتم الحجز', 'Booking not made'),
                          description: failureText(context, _failure!),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              UiStickyBar(
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(context.t('الإجمالي', 'Total'), style: context.tMutedSm),
                          Text(
                            context.fmtMoney(total),
                            style: context.tTitle.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    UiButton(
                      label: method == PayMethod.cash
                          ? context.t('أكّد الحجز', 'Confirm booking')
                          : context.t('ادفع وأكّد', 'Pay and confirm'),
                      icon: method == PayMethod.cash ? Icons.check_rounded : Icons.lock_outline_rounded,
                      variant: UiButtonVariant.gradient,
                      size: UiButtonSize.lg,
                      loading: _busy,
                      onPressed: () => _pay(method),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// How long the slot is still held, with a bar that runs down.
class _HoldTimer extends StatelessWidget {
  const _HoldTimer({required this.hold});

  final Booking hold;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.appColors;
    final DateTime until = hold.holdUntil ?? clockNow();
    final Duration left = until.difference(clockNow());
    final int whole = until.difference(hold.createdAt).inMilliseconds;
    final bool urgent = left < const Duration(seconds: 60);
    final StatusColors status = urgent ? c.warning : c.info;
    final double fraction = whole <= 0 ? 0 : (left.inMilliseconds / whole).clamp(0.0, 1.0);
    return UiCard(
      color: status.container,
      borderColor: Colors.transparent,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.timer_outlined, size: 20, color: status.onContainer),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.t('الموعد محجوز لك', 'This slot is held for you'),
                  style: context.tLabel.copyWith(color: status.onContainer),
                ),
              ),
              Text(
                ltr(countdownText(left)),
                style: context.tTitle.copyWith(
                  color: status.onContainer,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          UiProgress(value: fraction, color: status.onContainer),
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.venue, required this.hold, required this.total});

  final Venue venue;
  final Booking hold;
  final int total;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    Widget row(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 17, color: p.mutedForeground),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: context.tBody)),
        ],
      ),
    );
    return UiCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(context.bi(venue.name), style: context.tTitle),
          row(Icons.event_rounded, '${context.fmtWeekday(hold.start)} ${context.fmtDayMonth(hold.start)}'),
          row(
            Icons.schedule_rounded,
            '${context.fmtClock(hold.start)} – ${context.fmtClock(hold.end)} · ${context.fmtDuration(hold.minutes)}',
          ),
          row(Icons.place_outlined, cityPlace(context, venue)),
          const SizedBox(height: 12),
          Divider(height: 1, color: p.border),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${context.fmtMoney(venue.pricePerHour)} × ${context.fmtDuration(hold.minutes)}',
                  style: context.tMuted,
                ),
              ),
              Text(context.fmtMoney(total), style: context.tLabel.copyWith(fontWeight: FontWeight.w800)),
            ],
          ),
        ],
      ),
    );
  }
}

/// The hold ran out, was taken, or was given up: nothing is reserved.
class _Expired extends StatelessWidget {
  const _Expired({required this.failure});

  final ApiFailure? failure;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (failure != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: UiAlert(
              variant: UiAlertVariant.destructive,
              icon: Icons.error_outline_rounded,
              title: context.t('لم يتم الحجز', 'Booking not made'),
              description: failureText(context, failure!),
            ),
          ),
        Expanded(
          child: UiEmpty(
            icon: Icons.hourglass_bottom_rounded,
            title: context.t('انتهت مدة تثبيت الموعد', 'The slot hold ended'),
            description: context.t(
              'لم يعد الموعد محجوزاً لك. اختر موعداً من جديد.',
              'The slot is no longer held for you. Pick a time again.',
            ),
            action: UiButton(
              label: context.t('اختر موعداً', 'Pick a time'),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ),
      ],
    );
  }
}
