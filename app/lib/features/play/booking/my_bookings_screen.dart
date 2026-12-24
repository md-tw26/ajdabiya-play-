import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/features/play/booking/cancel_booking_sheet.dart';
import 'package:ajdabiya_play/features/play/matches/create_match_screen.dart';
import 'package:ajdabiya_play/features/play/play_labels.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/shared/widgets/media_view.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

/// Pitches the person booked: what is coming, and what has been.
class MyBookingsScreen extends StatefulWidget {
  const MyBookingsScreen({super.key});

  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen> {
  int _tab = 0;

  void _bookAPitch() {
    Navigator.of(context).popUntil((Route<dynamic> r) => r.isFirst);
    context.app.playSection.value = PlaySection.venues;
    context.app.tab.value = AppTab.play;
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Scaffold(
      appBar: UiAppBar(title: context.t('حجوزاتي', 'My bookings')),
      body: LoadOnce(
        load: app.booking.loadMine,
        child: Watch(
          on: <Listenable>[app.booking, app.directory],
          builder: (BuildContext context) => LoadGate(
            load: app.booking.mineLoad,
            retry: app.booking.loadMine,
            skeleton: const CardListSkeleton(picture: 0),
            builder: (BuildContext context) {
              final List<Booking> upcoming = app.booking.upcoming;
              final List<Booking> history = app.booking.history;
              final List<Booking> shown = _tab == 0 ? upcoming : history;
              return UiMaxWidth(
                maxWidth: 640,
                child: RefreshIndicator(
                  onRefresh: app.booking.loadMine,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                    children: <Widget>[
                      UiTabs(
                        tabs: <UiTabItem>[
                          UiTabItem(label: context.t('القادمة', 'Upcoming'), count: upcoming.length),
                          UiTabItem(label: context.t('السابقة', 'Past')),
                        ],
                        index: _tab,
                        onChanged: (int i) => setState(() => _tab = i),
                      ),
                      const SizedBox(height: 14),
                      if (shown.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 24),
                          child: UiEmpty(
                            icon: Icons.event_available_rounded,
                            title: _tab == 0
                                ? context.t('لا حجوزات قادمة', 'No upcoming bookings')
                                : context.t('لا حجوزات سابقة', 'No past bookings'),
                            description: _tab == 0
                                ? context.t(
                                    'احجز ملعباً وسيظهر هنا مع رمز الدخول.',
                                    'Book a pitch and it shows up here with its code.',
                                  )
                                : context.t(
                                    'حجوزاتك المنتهية والملغاة تظهر هنا.',
                                    'Finished and cancelled bookings show up here.',
                                  ),
                            action: _tab == 0
                                ? UiButton(
                                    label: context.t('احجز ملعباً', 'Book a pitch'),
                                    icon: Icons.stadium_outlined,
                                    onPressed: _bookAPitch,
                                  )
                                : null,
                          ),
                        )
                      else
                        for (final Booking b in shown)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: BookingCard(booking: b),
                          ),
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
}

/// One booking: where, when, its code, and what can be done with it.
class BookingCard extends StatelessWidget {
  const BookingCard({super.key, required this.booking});

  final Booking booking;

  Future<void> _copy(BuildContext context) async {
    final String done = context.t('تم نسخ رمز الحجز', 'Booking code copied');
    await Clipboard.setData(ClipboardData(text: booking.code));
    UiToast.success(done);
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final Venue? venue = app.directory.venue(booking.venueId);
    final BookingStatus status = booking.status;
    final bool cancellable = app.booking.canCancel(booking);
    final bool dimmed = status == BookingStatus.cancelled;
    final String matchId = booking.matchId ?? '';
    final bool hasMatch = matchId.isNotEmpty;
    final bool canMakeMatch =
        matchId.isEmpty && status == BookingStatus.confirmed && booking.start.isAfter(clockNow());
    return UiCard(
      padding: const EdgeInsets.all(14),
      child: Opacity(
        opacity: dimmed ? 0.7 : 1,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                ClipRRect(
                  borderRadius: UiRadius.rLg,
                  child: SizedBox(width: 56, height: 56, child: PitchPicture(venue)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        venue == null ? '' : context.bi(venue.name),
                        style: context.tTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${context.fmtDay(booking.start)} · ${context.fmtClock(booking.start)}',
                        style: context.tBody,
                      ),
                      Text(
                        '${context.fmtDuration(booking.minutes)} · ${context.fmtMoney(booking.total)}',
                        style: context.tMutedSm,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                UiBadge(
                  context.bi(bookingStatusLabel(status)),
                  variant: bookingStatusVariant(status),
                  dense: true,
                ),
              ],
            ),
            const SizedBox(height: 12),
            UiPressable(
              onTap: () => _copy(context),
              semanticLabel: '${context.t('رمز الحجز', 'Booking code')} ${booking.code}',
              builder: (BuildContext context, Set<WidgetState> s) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: s.contains(WidgetState.hovered) ? p.accent : p.muted,
                  borderRadius: UiRadius.rLg,
                ),
                child: Row(
                  children: <Widget>[
                    Icon(Icons.confirmation_number_outlined, size: 18, color: p.mutedForeground),
                    const SizedBox(width: 8),
                    Text(ltr(booking.code), style: context.tLabel.copyWith(letterSpacing: 1)),
                    const Spacer(),
                    Text(context.bi(booking.method.label), style: context.tMutedSm),
                    const SizedBox(width: 8),
                    Icon(Icons.content_copy_rounded, size: 16, color: p.mutedForeground),
                  ],
                ),
              ),
            ),
            if (booking.refunded > 0) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                context.t(
                  'أُعيد ${context.fmtMoney(booking.refunded)} إلى محفظتك.',
                  '${context.fmtMoney(booking.refunded)} went back to your wallet.',
                ),
                style: context.tMutedSm,
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                if (venue != null)
                  UiButton(
                    label: context.t('الملعب', 'Pitch'),
                    icon: Icons.stadium_outlined,
                    variant: UiButtonVariant.outline,
                    size: UiButtonSize.sm,
                    onPressed: () => openVenue(context, venue.id),
                  ),
                if (hasMatch)
                  UiButton(
                    label: context.t('المباراة', 'Match'),
                    icon: Icons.sports_soccer_rounded,
                    variant: UiButtonVariant.outline,
                    size: UiButtonSize.sm,
                    onPressed: () => openMatch(context, matchId),
                  ),
                if (canMakeMatch)
                  UiButton(
                    label: context.t('أنشئ مباراة', 'Create match'),
                    icon: Icons.sports_soccer_rounded,
                    variant: UiButtonVariant.outline,
                    size: UiButtonSize.sm,
                    onPressed: () => pushScreen<void>(context, CreateMatchScreen(bookingId: booking.id)),
                  ),
                if (cancellable)
                  UiButton(
                    label: context.t('إلغاء', 'Cancel'),
                    icon: Icons.close_rounded,
                    variant: UiButtonVariant.ghost,
                    size: UiButtonSize.sm,
                    onPressed: () => showCancelBooking(context, booking),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
