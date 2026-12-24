import 'package:ajdabiya_play/core/net/json.dart';
import 'package:ajdabiya_play/data/models/misc_models.dart';
import 'package:ajdabiya_play/data/models/payment_models.dart';

WalletTx entryFromJson(Json j) => WalletTx(
  id: j.text('id'),
  kind: j.named('kind', TxKind.values, TxKind.payment),
  amount: j.whole('amount'),
  title: j.bi('title'),
  at: j.time('at'),
  ref: j.textOrNull('ref'),
);

AppNotification notificationFromJson(Json j) => AppNotification(
  id: j.text('id'),
  kind: j.named('kind', NotifKind.values, NotifKind.system),
  at: j.time('at'),
  text: j.bi('text'),
  actorId: j.textOrNull('actor_id'),
  refType: j.text('ref_type'),
  refId: j.textOrNull('ref'),
  read: j.flag('read'),
  actionable: j.flag('actionable'),
  resolved: j['accepted'] is bool ? j.flag('accepted') : null,
);

SupportTicket ticketFromJson(Json j) => SupportTicket(
  id: j.text('id'),
  number: j.text('number'),
  subject: j.text('subject'),
  category: j.text('category'),
  message: j.text('message'),
  at: j.time('at'),
  status: j.named('state', TicketStatus.values, TicketStatus.open),
  isReport: j.flag('report'),
  targetLabel: j.textOrNull('target_label'),
  reply: j.text('reply'),
);

CardPayment paymentFromJson(Json j) {
  final Json next = j.object('next_step') ?? const <String, dynamic>{};
  return CardPayment(
    id: j.text('id'),
    amount: j.whole('amount'),
    state: j.named('state', PaymentState.values, PaymentState.waiting),
    problem: j.text('problem'),
    page: next.text('type') == 'redirect' ? Uri.tryParse(next.text('url')) : null,
    toWallet: j.flag('to_wallet'),
  );
}
