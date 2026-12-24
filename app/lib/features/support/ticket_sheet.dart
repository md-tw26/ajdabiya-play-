import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/bi.dart';
import 'package:ajdabiya_play/data/logic/support_rules.dart';
import 'package:ajdabiya_play/data/models/misc_models.dart';

Bi ticketStatusLabel(TicketStatus s) => switch (s) {
  TicketStatus.open => const Bi('تم الاستلام', 'Received'),
  TicketStatus.inProgress => const Bi('قيد المراجعة', 'In review'),
  TicketStatus.resolved => const Bi('تم الحل', 'Resolved'),
};

UiBadgeVariant ticketStatusVariant(TicketStatus s) => switch (s) {
  TicketStatus.open => UiBadgeVariant.secondary,
  TicketStatus.inProgress => UiBadgeVariant.info,
  TicketStatus.resolved => UiBadgeVariant.success,
};

/// One request to the team: what was sent and how far along it is.
Future<void> showTicketSheet(BuildContext context, String ticketId) {
  return showUiSheet<void>(
    context,
    title: context.t('تفاصيل الطلب', 'Request details'),
    builder: (BuildContext ctx) => Watch(
      on: <Listenable>[ctx.app.support],
      builder: (BuildContext ctx) {
        SupportTicket? ticket;
        for (final SupportTicket t in ctx.app.support.tickets) {
          if (t.id == ticketId) {
            ticket = t;
          }
        }
        return ticket == null ? const SizedBox.shrink() : _TicketBody(ticket: ticket);
      },
    ),
  );
}

class _TicketBody extends StatelessWidget {
  const _TicketBody({required this.ticket});

  final SupportTicket ticket;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final TicketStatus status = ticket.status;
    final bool reviewing = status != TicketStatus.open;
    final bool resolved = status == TicketStatus.resolved;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: 2),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: <Widget>[
            UiBadge(context.bi(ticketStatusLabel(status)), variant: ticketStatusVariant(status)),
            UiBadge(
              ticket.isReport
                  ? context.t('بلاغ', 'Report')
                  : context.bi(ticketCategoryLabel(ticket.category)),
              variant: UiBadgeVariant.outline,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(ticket.subject, style: context.tTitle),
        const SizedBox(height: 4),
        Text('${ltr(ticket.number)} · ${context.fmtWhen(ticket.at)}', style: context.tMutedSm),
        if (ticket.targetLabel != null) ...<Widget>[
          const SizedBox(height: 4),
          Text(
            context.t('بخصوص: ${ticket.targetLabel}', 'About: ${ticket.targetLabel}'),
            style: context.tMutedSm,
          ),
        ],
        const SizedBox(height: 14),
        UiCard(
          color: p.muted,
          padding: const EdgeInsets.all(14),
          child: Text(ticket.message, style: context.tBody.copyWith(height: 1.55)),
        ),
        if (ticket.reply.isNotEmpty) ...<Widget>[
          const SizedBox(height: 14),
          UiAlert(
            icon: Icons.support_agent_rounded,
            title: context.t('ردّ الفريق', 'The team\'s answer'),
            description: ticket.reply,
          ),
        ],
        const SizedBox(height: 18),
        Text(context.t('حالة الطلب', 'Progress'), style: context.tLabel),
        const SizedBox(height: 10),
        _Step(
          done: true,
          label: context.t('استلمنا طلبك', 'We received it'),
          detail: context.fmtWhen(ticket.at),
        ),
        _Step(
          done: reviewing,
          label: ticket.isReport
              ? context.t('بدأت مراجعة البلاغ', 'Review started')
              : context.t('الفريق يعمل عليه', 'The team is on it'),
        ),
        _Step(done: resolved, last: true, label: context.t('تم الحل', 'Resolved')),
        const SizedBox(height: 16),
        UiButton(
          label: context.t('تم', 'Done'),
          variant: UiButtonVariant.outline,
          expand: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.done, required this.label, this.detail, this.last = false});

  final bool done;
  final String label;
  final String? detail;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final AppColors c = context.appColors;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 24,
            child: Column(
              children: <Widget>[
                Icon(
                  done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  size: 20,
                  color: done ? c.success.color : p.mutedForeground,
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      color: done ? c.success.color : p.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(label, style: context.tLabel.copyWith(color: done ? p.foreground : p.mutedForeground)),
                  if (detail != null) Text(detail!, style: context.tMutedSm),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
