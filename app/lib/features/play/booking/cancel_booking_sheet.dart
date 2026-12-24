import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/logic/booking_rules.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// Shows what cancelling gives back, and cancels when the person confirms.
Future<void> showCancelBooking(BuildContext context, Booking booking) {
  return showUiSheet<void>(
    context,
    title: context.t('إلغاء الحجز', 'Cancel booking'),
    builder: (BuildContext ctx) => _CancelBody(booking: booking),
  );
}

class _CancelBody extends StatefulWidget {
  const _CancelBody({required this.booking});

  final Booking booking;

  @override
  State<_CancelBody> createState() => _CancelBodyState();
}

class _CancelBodyState extends State<_CancelBody> {
  bool _busy = false;

  Booking get booking => widget.booking;

  Future<void> _cancel() async {
    setState(() => _busy = true);
    final Outcome<Booking> r = await context.app.booking.cancel(booking.id);
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (showFailure(context, r)) {
      return;
    }
    final int refund = r.value!.refunded;
    final String cancelled = context.t('أُلغي حجزك', 'Booking cancelled');
    final String back = context.t(
      'أُعيد ${context.fmtMoney(refund)} إلى محفظتك.',
      '${context.fmtMoney(refund)} went back to your wallet.',
    );
    Navigator.of(context).pop();
    UiToast.success(cancelled, description: refund > 0 ? back : null);
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final AppColors c = context.appColors;
    final UiPalette p = context.ui;
    final Venue? venue = app.directory.venue(booking.venueId);
    final RefundTier tier = app.booking.tierFor(booking);
    final int refund = app.booking.refundFor(booking);
    final String when = '${context.fmtDay(booking.start)} · ${context.fmtClock(booking.start)}';

    Widget tierRow(RefundTier t, String label, String amount) {
      final bool current = booking.paid && t == tier;
      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: current ? c.info.container : null,
          borderRadius: UiRadius.rLg,
          border: Border.all(color: current ? Colors.transparent : p.border),
        ),
        child: Row(
          children: <Widget>[
            Icon(
              current ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
              size: 18,
              color: current ? c.info.onContainer : p.mutedForeground,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: context.tBody.copyWith(color: current ? c.info.onContainer : p.foreground),
              ),
            ),
            Text(
              amount,
              style: context.tLabel.copyWith(
                color: current ? c.info.onContainer : p.mutedForeground,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(venue == null ? '' : context.bi(venue.name), style: context.tTitle),
        const SizedBox(height: 2),
        Text('$when · ${context.fmtDuration(booking.minutes)}', style: context.tMuted),
        const SizedBox(height: 16),
        if (!booking.paid)
          UiAlert(
            icon: Icons.info_outline_rounded,
            title: context.t('لم يُدفع شيء بعد', 'Nothing was paid yet'),
            description: context.t(
              'كان الدفع نقداً في الملعب، فلا يوجد مبلغ لاسترداده.',
              'You were paying at the pitch, so there is nothing to refund.',
            ),
          )
        else ...<Widget>[
          Text(context.t('سياسة الاسترداد', 'Refund policy'), style: context.tLabel),
          const SizedBox(height: 10),
          tierRow(
            RefundTier.full,
            context.t(
              'قبل الموعد بـ ${kFullRefundWindow.inHours} ساعات أو أكثر',
              '${kFullRefundWindow.inHours} hours or more before',
            ),
            context.t('كامل المبلغ', 'Full'),
          ),
          tierRow(
            RefundTier.half,
            context.t(
              'قبل الموعد بأقل من ${kFullRefundWindow.inHours} ساعات',
              'Less than ${kFullRefundWindow.inHours} hours before',
            ),
            context.t('النصف', 'Half'),
          ),
          tierRow(
            RefundTier.none,
            context.t('بعد بدء الموعد', 'After the start'),
            context.t('لا استرداد', 'None'),
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Expanded(child: Text(context.t('ستسترد الآن', 'You get back now'), style: context.tLabel)),
              Text(
                context.fmtMoney(refund),
                style: context.tTitle.copyWith(
                  fontWeight: FontWeight.w800,
                  color: refund > 0 ? c.success.color : p.foreground,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            context.t('يعود المبلغ إلى محفظتك.', 'The money goes back to your wallet.'),
            style: context.tMutedSm,
          ),
        ],
        const SizedBox(height: 20),
        UiButton(
          label: context.t('إلغاء الحجز', 'Cancel booking'),
          variant: UiButtonVariant.destructive,
          size: UiButtonSize.lg,
          expand: true,
          loading: _busy,
          onPressed: _cancel,
        ),
        const SizedBox(height: 8),
        UiButton(
          label: context.t('إبقاء الحجز', 'Keep booking'),
          variant: UiButtonVariant.ghost,
          size: UiButtonSize.lg,
          expand: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
