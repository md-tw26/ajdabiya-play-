import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/logic/booking_rules.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/features/play/booking/payment_screen.dart';
import 'package:ajdabiya_play/features/play/booking/slot_picker.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/widgets/media_view.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// Step one of booking: choose the day, the length and the hour. Continuing
/// holds the slot for a few minutes while the person pays.
class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key, required this.venueId, this.initial});

  final String venueId;

  /// A time already chosen on the pitch page, so the person does not pick it
  /// twice.
  final SlotChoice? initial;

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  late SlotChoice? _choice = widget.initial;

  bool _busy = false;

  Future<void> _continue(Venue venue) async {
    final SlotChoice? choice = _choice;
    if (choice == null || _busy) {
      return;
    }
    setState(() => _busy = true);
    final Outcome<Booking> r = await context.app.booking.startHold(venue.id, choice.start, choice.minutes);
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (showFailure(context, r)) {
      if (r.code == 'slot_taken') {
        setState(() => _choice = null);
      }
      return;
    }
    await pushScreen<void>(context, PaymentScreen(venueId: venue.id));
    if (mounted) {
      // Coming back without paying: the hold was released, so start over.
      setState(() => _choice = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final Venue? venue = app.directory.venue(widget.venueId);
    if (venue == null) {
      return Scaffold(
        appBar: UiAppBar(title: context.t('احجز موعداً', 'Book a slot')),
        body: UiEmpty(
          icon: Icons.stadium_outlined,
          title: context.t('لم نجد هذا الملعب', 'We could not find this pitch'),
        ),
      );
    }
    final UiPalette p = context.ui;
    final SlotChoice? choice = _choice;
    final int total = choice == null ? 0 : priceFor(venue.pricePerHour, choice.minutes);
    return Scaffold(
      appBar: UiAppBar(title: context.t('احجز موعداً', 'Book a slot')),
      body: UiMaxWidth(
        maxWidth: 640,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: <Widget>[
            UiCard(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: <Widget>[
                  ClipRRect(
                    borderRadius: UiRadius.rLg,
                    child: SizedBox(width: 64, height: 64, child: PitchPicture(venue)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          context.bi(venue.name),
                          style: context.tTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${venue.type.code} · ${context.bi(venue.surface.label)}',
                          style: context.tMutedSm,
                        ),
                        Text(
                          '${context.fmtMoney(venue.pricePerHour)} ${context.t('للساعة', 'per hour')}',
                          style: context.tMutedSm,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SlotPicker(
              venue: venue,
              initial: choice,
              onChanged: (SlotChoice? c) => setState(() => _choice = c),
            ),
            const SizedBox(height: 20),
            UiAlert(
              icon: Icons.timer_outlined,
              title: context.t('نثبّت موعدك أثناء الدفع', 'We hold your slot while you pay'),
              description: context.t(
                'بعد الضغط على «تابع» يبقى الموعد لك 5 دقائق حتى لا يحجزه غيرك.',
                'After you tap Continue the slot is yours for 5 minutes so nobody else can take it.',
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: UiStickyBar(
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    choice == null
                        ? context.t('اختر موعداً', 'Pick a time')
                        : '${context.fmtDay(choice.start)} · ${context.fmtClock(choice.start)}',
                    style: context.tLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    choice == null
                        ? context.t('لم تختر موعداً بعد', 'No time chosen yet')
                        : '${context.fmtDuration(choice.minutes)} · ${context.fmtMoney(total)}',
                    style: context.tMutedSm.copyWith(
                      color: choice == null ? p.mutedForeground : p.primaryInk,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            UiButton(
              label: context.t('تابع', 'Continue'),
              icon: Icons.arrow_forward_rounded,
              variant: UiButtonVariant.gradient,
              size: UiButtonSize.lg,
              loading: _busy,
              onPressed: choice == null ? null : () => _continue(venue),
            ),
          ],
        ),
      ),
    );
  }
}
