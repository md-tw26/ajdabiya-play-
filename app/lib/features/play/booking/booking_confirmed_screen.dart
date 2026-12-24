import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/app_gradients.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/features/play/booking/my_bookings_screen.dart';
import 'package:ajdabiya_play/features/play/matches/create_match_screen.dart';
import 'package:ajdabiya_play/shared/venue_text.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

/// The booking went through: the code to show at the pitch, and what to do
/// next.
class BookingConfirmedScreen extends StatelessWidget {
  const BookingConfirmedScreen({super.key, required this.bookingId});

  final String bookingId;

  void _backToStart(BuildContext context) => Navigator.of(context).popUntil((Route<dynamic> r) => r.isFirst);

  void _openBookings(BuildContext context) {
    final NavigatorState nav = Navigator.of(context)..popUntil((Route<dynamic> r) => r.isFirst);
    nav.push(MaterialPageRoute<void>(builder: (BuildContext c) => const MyBookingsScreen()));
  }

  void _createMatch(BuildContext context, String bookingId) {
    final NavigatorState nav = Navigator.of(context)..popUntil((Route<dynamic> r) => r.isFirst);
    nav.push(MaterialPageRoute<void>(builder: (BuildContext c) => CreateMatchScreen(bookingId: bookingId)));
  }

  Future<void> _copyCode(BuildContext context, String code) async {
    final String done = context.t('تم نسخ رمز الحجز', 'Booking code copied');
    await Clipboard.setData(ClipboardData(text: code));
    UiToast.success(done);
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final Booking? b = app.booking.byId(bookingId);
    final Venue? v = b == null ? null : app.directory.venue(b.venueId);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) {
          _backToStart(context);
        }
      },
      child: Scaffold(
        appBar: UiAppBar(
          title: context.t('تم الحجز', 'Booked'),
          automaticallyImplyLeading: false,
          actions: <Widget>[
            UiIconButton(
              icon: Icons.close_rounded,
              tooltip: context.t('إغلاق', 'Close'),
              onPressed: () => _backToStart(context),
            ),
          ],
        ),
        body: b == null || v == null
            ? UiEmpty(
                icon: Icons.event_busy_rounded,
                title: context.t('لم نجد هذا الحجز', 'We could not find this booking'),
                action: UiButton(
                  label: context.t('حجوزاتي', 'My bookings'),
                  onPressed: () => _openBookings(context),
                ),
              )
            : UiMaxWidth(
                maxWidth: 520,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
                  children: <Widget>[
                    const Center(child: _SuccessBadge()),
                    const SizedBox(height: 18),
                    Text(
                      context.t('تم تأكيد حجزك', 'Your booking is confirmed'),
                      style: context.tH3,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      b.method == PayMethod.cash
                          ? context.t(
                              'ادفع ${context.fmtMoney(b.total)} لصاحب الملعب عند الوصول.',
                              'Pay ${context.fmtMoney(b.total)} to the pitch owner when you arrive.',
                            )
                          : context.t(
                              'تم دفع ${context.fmtMoney(b.total)}. أبرز الرمز عند الوصول.',
                              '${context.fmtMoney(b.total)} paid. Show the code when you arrive.',
                            ),
                      style: context.tMuted,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 22),
                    UiCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(context.bi(v.name), style: context.tTitle),
                                const SizedBox(height: 10),
                                _line(
                                  context,
                                  Icons.event_rounded,
                                  '${context.fmtWeekday(b.start)} ${context.fmtDayMonth(b.start)}',
                                ),
                                _line(
                                  context,
                                  Icons.schedule_rounded,
                                  '${context.fmtClock(b.start)} – ${context.fmtClock(b.end)} · ${context.fmtDuration(b.minutes)}',
                                ),
                                _line(context, Icons.place_outlined, cityPlace(context, v)),
                                _line(
                                  context,
                                  Icons.payments_outlined,
                                  '${context.bi(b.method.label)} · ${context.fmtMoney(b.total)}',
                                ),
                              ],
                            ),
                          ),
                          Divider(height: 1, color: p.border),
                          UiPressable(
                            onTap: () => _copyCode(context, b.code),
                            semanticLabel: '${context.t('رمز الحجز', 'Booking code')} ${b.code}',
                            builder: (BuildContext context, Set<WidgetState> s) => Container(
                              color: s.contains(WidgetState.hovered) ? p.accent : null,
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                              child: Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(context.t('رمز الحجز', 'Booking code'), style: context.tMutedSm),
                                        Text(
                                          ltr(b.code),
                                          style: context.tH3.copyWith(
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 1.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(Icons.content_copy_rounded, size: 18, color: p.mutedForeground),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    UiButton(
                      label: context.t('حجوزاتي', 'My bookings'),
                      icon: Icons.event_available_rounded,
                      variant: UiButtonVariant.gradient,
                      size: UiButtonSize.lg,
                      expand: true,
                      onPressed: () => _openBookings(context),
                    ),
                    if ((b.matchId ?? '').isEmpty) ...<Widget>[
                      const SizedBox(height: 10),
                      UiButton(
                        label: context.t('ادعُ لاعبين: أنشئ مباراة', 'Invite players: create a match'),
                        icon: Icons.sports_soccer_rounded,
                        variant: UiButtonVariant.secondary,
                        size: UiButtonSize.lg,
                        expand: true,
                        onPressed: () => _createMatch(context, b.id),
                      ),
                    ],
                    const SizedBox(height: 10),
                    UiButton(
                      label: context.t('تم', 'Done'),
                      variant: UiButtonVariant.outline,
                      size: UiButtonSize.lg,
                      expand: true,
                      onPressed: () => _backToStart(context),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _line(BuildContext context, IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      children: <Widget>[
        Icon(icon, size: 17, color: context.ui.mutedForeground),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: context.tBody)),
      ],
    ),
  );
}

/// A check that pops in on the brand gradient.
class _SuccessBadge extends StatelessWidget {
  const _SuccessBadge();

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.6, end: 1),
      duration: UiMotion.slow,
      curve: Curves.easeOutBack,
      builder: (BuildContext context, double scale, Widget? child) =>
          Transform.scale(scale: scale, child: child),
      child: Container(
        width: 76,
        height: 76,
        decoration: const BoxDecoration(gradient: AppGradients.action, shape: BoxShape.circle),
        child: const Icon(Icons.check_rounded, size: 42, color: Colors.white),
      ),
    );
  }
}
