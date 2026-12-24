import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/core/util/time_format.dart' show sameDay;
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/features/manage/close_time_sheet.dart';
import 'package:ajdabiya_play/features/play/play_labels.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/open_link.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:ajdabiya_play/state/pitch_manager.dart';

/// One day of the pitch, hour by hour: who comes, what they owe, and the free
/// hours to close or to give to someone who called.
class PitchDayTab extends StatefulWidget {
  const PitchDayTab({super.key, required this.venue});

  final Venue venue;

  @override
  State<PitchDayTab> createState() => _PitchDayTabState();
}

class _PitchDayTabState extends State<PitchDayTab> {
  /// Yesterday stays within reach: cash is often written down the next morning.
  late final List<DateTime> _days = <DateTime>[
    for (int i = -1; i <= 14; i++) DateTime(clockNow().year, clockNow().month, clockNow().day + i),
  ];
  late DateTime _day = _days[1];

  String _dayLabel(BuildContext context, DateTime d) {
    if (sameDay(d, _days[0])) {
      return context.t('أمس', 'Yesterday');
    }
    if (sameDay(d, _days[1])) {
      return context.t('اليوم', 'Today');
    }
    if (sameDay(d, _days[2])) {
      return context.t('غداً', 'Tomorrow');
    }
    return '${context.fmtWeekday(d, short: true)} ${d.day}';
  }

  @override
  Widget build(BuildContext context) {
    final PitchManager pitches = context.app.pitches;
    final Venue v = widget.venue;
    Future<void> load() => pitches.loadDay(v.id, _day);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        UiChipRow<DateTime>(
          values: _days,
          selected: _day,
          labelOf: (DateTime d) => _dayLabel(context, d),
          onSelected: (DateTime d) => setState(() => _day = d),
          padding: EdgeInsets.zero,
        ),
        const SizedBox(height: 14),
        LoadOnce(
          key: ValueKey<DateTime>(_day),
          load: load,
          child: Watch(
            on: <Listenable>[pitches],
            builder: (BuildContext context) {
              final PitchDay day = pitches.day(v.id, _day);
              return LoadGate(
                load: day,
                retry: load,
                skeleton: const ListSkeleton(rows: 5, square: true, padding: EdgeInsets.zero),
                builder: (BuildContext context) => _Hours(venue: v, day: _day, bookings: day.bookings),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Hours extends StatelessWidget {
  const _Hours({required this.venue, required this.day, required this.bookings});

  final Venue venue;
  final DateTime day;
  final List<Booking> bookings;

  bool _counts(Booking b) => b.status != BookingStatus.cancelled;

  @override
  Widget build(BuildContext context) {
    final List<Booking> standing = bookings.where(_counts).toList();
    final List<Booking> dropped = bookings.where((Booking b) => !_counts(b)).toList();
    final int money = standing.fold<int>(0, (int sum, Booking b) => sum + b.total);
    final int owed = standing.fold<int>(0, (int sum, Booking b) => sum + (b.paid ? 0 : b.total));
    final DateTime now = clockNow();
    final List<Widget> rows = <Widget>[];
    for (int h = venue.openHour; h < venue.closeHour; h++) {
      final DateTime from = DateTime(day.year, day.month, day.day, h);
      final DateTime to = from.add(const Duration(hours: 1));
      for (final Booking b in standing) {
        if (!b.start.isBefore(from) && b.start.isBefore(to)) {
          rows.add(BookingRow(booking: b));
        }
      }
      if (!standing.any((Booking b) => b.overlaps(from, 60)) && to.isAfter(now)) {
        rows.add(_FreeHour(venue: venue, start: from));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        UiCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  standing.isEmpty
                      ? context.t('لا حجوزات في هذا اليوم', 'No bookings on this day')
                      : context.countOf(
                          standing.length,
                          ar: ('حجز واحد', 'حجزان', 'حجوزات', 'حجزاً'),
                          en: ('booking', 'bookings'),
                        ),
                  style: context.tLabel,
                ),
              ),
              if (money > 0)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Text(
                      context.fmtMoney(money),
                      style: context.tTitle.copyWith(fontWeight: FontWeight.w800),
                    ),
                    if (owed > 0)
                      Text(
                        context.t('لم يُدفع ${context.fmtMoney(owed)}', '${context.fmtMoney(owed)} not paid'),
                        style: context.tMutedSm.copyWith(color: context.appColors.warning.color),
                      ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ...rows,
        if (dropped.isNotEmpty) ...<Widget>[
          UiSectionHeader(
            title: context.t('ملغاة', 'Cancelled'),
            padding: const EdgeInsets.fromLTRB(0, 14, 0, 8),
          ),
          for (final Booking b in dropped) BookingRow(booking: b),
        ],
      ],
    );
  }
}

/// A free hour, with a way to take it off the market.
class _FreeHour extends StatelessWidget {
  const _FreeHour({required this.venue, required this.start});

  final Venue venue;
  final DateTime start;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: UiPressable(
        onTap: () => showCloseTimeSheet(context, venue, start),
        semanticLabel: '${context.fmtClock(start)} ${context.t('متاح', 'free')}',
        builder: (BuildContext context, Set<WidgetState> s) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: s.contains(WidgetState.hovered) ? p.accent : null,
            borderRadius: UiRadius.rLg,
            border: Border.all(color: p.border),
          ),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: 82,
                child: Text(
                  context.fmtClock(start),
                  style: context.tLabel.copyWith(color: p.mutedForeground),
                ),
              ),
              Expanded(child: Text(context.t('متاح', 'Free'), style: context.tMuted)),
              Icon(Icons.add_rounded, size: 18, color: p.mutedForeground),
            ],
          ),
        ),
      ),
    );
  }
}

/// A booking as the pitch sees it. Tap for the phone number and what can be
/// done with it.
class BookingRow extends StatelessWidget {
  const BookingRow({super.key, required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final AppColors c = context.appColors;
    final Booking b = booking;
    final bool closed = b.status == BookingStatus.blocked && b.guestName.isEmpty;
    final String who = closed
        ? (b.note.isEmpty ? context.t('مغلق', 'Closed') : b.note)
        : (b.guestName.isEmpty ? context.t('حجز', 'Booking') : b.guestName);
    final (String, UiBadgeVariant)? money = b.total == 0 || b.status == BookingStatus.cancelled
        ? null
        : (b.paid
              ? (context.t('مدفوع', 'Paid'), UiBadgeVariant.success)
              : (context.t('لم يُدفع', 'Not paid'), UiBadgeVariant.warning));
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: UiCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        color: closed ? p.muted : null,
        onTap: () => showStaffBooking(context, b),
        semanticLabel: '${context.fmtClock(b.start)} $who',
        child: Row(
          children: <Widget>[
            Container(
              width: 4,
              height: 40,
              decoration: BoxDecoration(
                color: closed ? p.mutedForeground : (b.paid ? c.success.color : c.warning.color),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 74,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(context.fmtClock(b.start), style: context.tLabel),
                  Text(context.fmtClock(b.end), style: context.tMutedSm),
                ],
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(who, style: context.tLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (b.total > 0)
                    Text(
                      b.status == BookingStatus.blocked
                          ? context.fmtMoney(b.total)
                          : '${context.fmtMoney(b.total)} · ${context.bi(b.method.label)}',
                      style: context.tMutedSm,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (b.status == BookingStatus.noShow || b.status == BookingStatus.cancelled)
              UiBadge(
                context.bi(bookingStatusLabel(b.status)),
                variant: bookingStatusVariant(b.status),
                dense: true,
              )
            else if (money != null)
              UiBadge(money.$1, variant: money.$2, dense: true),
          ],
        ),
      ),
    );
  }
}

/// Everything about one booking, and what the pitch can do with it.
Future<void> showStaffBooking(BuildContext context, Booking booking) {
  return showUiSheet<void>(
    context,
    title: context.t('تفاصيل الحجز', 'Booking details'),
    builder: (BuildContext ctx) => _StaffBooking(booking: booking),
  );
}

class _StaffBooking extends StatefulWidget {
  const _StaffBooking({required this.booking});

  final Booking booking;

  @override
  State<_StaffBooking> createState() => _StaffBookingState();
}

class _StaffBookingState extends State<_StaffBooking> {
  String? _doing;

  Future<void> _act(String action, String done, {String? question, String? detail, String? yes}) async {
    if (question != null) {
      final bool sure = await showUiConfirm(
        context,
        title: question,
        description: detail,
        confirmLabel: yes ?? context.t('نعم', 'Yes'),
        cancelLabel: context.t('رجوع', 'Back'),
        destructive: true,
      );
      if (!sure || !mounted) {
        return;
      }
    }
    setState(() => _doing = action);
    final Outcome<void> r = await context.app.pitches.act(widget.booking, action);
    if (!mounted) {
      return;
    }
    setState(() => _doing = null);
    if (!showFailure(context, r)) {
      Navigator.of(context).pop();
      UiToast.success(done);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Booking b = widget.booking;
    final DateTime now = clockNow();
    final bool started = !b.start.isAfter(now);
    final bool blocked = b.status == BookingStatus.blocked;
    final bool byPhone = blocked && b.guestName.isNotEmpty;
    final bool confirmed = b.status == BookingStatus.confirmed || b.status == BookingStatus.completed;
    Widget line(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: <Widget>[
          Text(label, style: context.tMuted),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              style: context.tLabel,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
    Widget button(String action, String label, IconData icon, UiButtonVariant variant, VoidCallback onTap) =>
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: UiButton(
            label: label,
            icon: icon,
            variant: variant,
            expand: true,
            loading: _doing == action,
            onPressed: _doing == null ? onTap : null,
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        UiGroup(
          children: <Widget>[
            if (b.guestName.isNotEmpty) line(context.t('الاسم', 'Name'), b.guestName),
            if (b.guestPhone.isNotEmpty)
              UiItem(
                leading: const UiIconBox(Icons.call_outlined, size: 36),
                title: ltr(b.guestPhone),
                subtitle: context.t('اضغط للاتصال', 'Tap to call'),
                onTap: () => callPhone(context, b.guestPhone),
              ),
            line(
              context.t('الموعد', 'Time'),
              '${context.fmtDay(b.start)} · ${context.fmtClock(b.start)} – ${context.fmtClock(b.end)}',
            ),
            if (b.total > 0) line(context.t('المبلغ', 'Amount'), context.fmtMoney(b.total)),
            if (!blocked) line(context.t('طريقة الدفع', 'Pays by'), context.bi(b.method.label)),
            line(
              context.t('الحالة', 'State'),
              <String>[
                byPhone ? context.t('حجز هاتفي', 'Phone booking') : context.bi(bookingStatusLabel(b.status)),
                if (b.total > 0) b.paid ? context.t('مدفوع', 'paid') : context.t('لم يُدفع', 'not paid'),
              ].join(' · '),
            ),
            line(context.t('رمز الحجز', 'Code'), ltr(b.code)),
            if (b.note.isNotEmpty) line(context.t('ملاحظة', 'Note'), b.note),
          ],
        ),
        const SizedBox(height: 6),
        if ((confirmed || blocked) && !b.paid && b.total > 0)
          button(
            'paid',
            context.t('استلمت النقود', 'Cash received'),
            Icons.payments_outlined,
            UiButtonVariant.primary,
            () => _act('paid', context.t('سُجّل الدفع', 'Payment noted')),
          ),
        if (confirmed && started)
          button(
            'no_show',
            context.t('لم يحضر أحد', 'Nobody came'),
            Icons.person_off_outlined,
            UiButtonVariant.outline,
            () => _act(
              'no_show',
              context.t('سُجّل عدم الحضور', 'Noted as a no-show'),
              question: context.t('لم يحضر أحد؟', 'Did nobody come?'),
              detail: context.t('يظهر ذلك في سجل الحجز.', 'It shows on the booking.'),
              yes: context.t('نعم، سجّل', 'Yes, note it'),
            ),
          ),
        if (confirmed && !started)
          button(
            'cancel',
            context.t('إلغاء الحجز ورد المبلغ', 'Cancel and refund'),
            Icons.event_busy_outlined,
            UiButtonVariant.outline,
            () => _act(
              'cancel',
              context.t('أُلغي الحجز', 'Booking cancelled'),
              question: context.t('إلغاء هذا الحجز؟', 'Cancel this booking?'),
              detail: b.paid
                  ? context.t(
                      'يُردّ المبلغ كاملاً إلى محفظة اللاعب ويصله إشعار.',
                      'The player gets everything back and a notification.',
                    )
                  : context.t('يصل اللاعب إشعار بالإلغاء.', 'The player gets a notification.'),
              yes: context.t('ألغِ الحجز', 'Cancel booking'),
            ),
          ),
        if (blocked && b.end.isAfter(now))
          button(
            'open',
            byPhone
                ? context.t('إلغاء الحجز الهاتفي', 'Cancel the phone booking')
                : context.t('إعادة فتح الموعد', 'Open this time again'),
            byPhone ? Icons.event_busy_outlined : Icons.lock_open_rounded,
            UiButtonVariant.outline,
            () => _act('open', context.t('عاد الموعد متاحاً', 'The time is free again')),
          ),
      ],
    );
  }
}
