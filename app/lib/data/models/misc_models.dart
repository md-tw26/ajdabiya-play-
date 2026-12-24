import 'package:ajdabiya_play/core/util/bi.dart';

// ---------------------------------------------------------------- Wallet ----

enum TxKind { topUp, payment, refund, prize, transfer }

class WalletTx {
  const WalletTx({
    required this.id,
    required this.kind,
    required this.amount,
    required this.title,
    required this.at,
    this.ref,
  });

  final String id;
  final TxKind kind;

  /// Signed: money in is positive, money out is negative. Whole dinars.
  final int amount;
  final Bi title;
  final DateTime at;
  final String? ref;
}

// --------------------------------------------------------- Notifications ----

enum NotifKind { like, comment, follow, mention, challenge, joinRequest, booking, match, tournament, system }

class AppNotification {
  AppNotification({
    required this.id,
    required this.kind,
    required this.at,
    required this.text,
    this.actorId,
    this.refType = '',
    this.refId,
    this.read = false,
    this.actionable = false,
    this.resolved,
  });

  final String id;
  final NotifKind kind;
  final DateTime at;

  /// The sentence after the actor's name, in both languages.
  final Bi text;
  final String? actorId;

  /// What it is about ("post", "match", "teamRequest" …) and its id.
  final String refType;
  final String? refId;
  bool read;

  /// Shows accept / decline (challenges, join requests) until resolved.
  final bool actionable;

  /// `true` accepted, `false` declined, `null` still waiting.
  bool? resolved;
}

// --------------------------------------------------------------- Support ----

enum TicketStatus { open, inProgress, resolved }

class SupportTicket {
  const SupportTicket({
    required this.id,
    required this.number,
    required this.subject,
    required this.category,
    required this.message,
    required this.at,
    this.status = TicketStatus.open,
    this.isReport = false,
    this.targetLabel,
    this.reply = '',
  });

  final String id;

  /// What people see: "T-1041".
  final String number;
  final String subject;
  final String category;
  final String message;
  final DateTime at;
  final TicketStatus status;

  /// A report about a post, person or venue rather than a question.
  final bool isReport;
  final String? targetLabel;

  /// The team's answer, once there is one.
  final String reply;
}

// -------------------------------------------------------------- Sessions ----

/// A device the account is signed in on.
class AuthSession {
  const AuthSession({
    required this.id,
    required this.device,
    required this.platform,
    required this.ip,
    required this.lastActive,
    this.current = false,
  });

  final String id;
  final String device;
  final String platform;
  final String ip;
  final DateTime lastActive;
  final bool current;
}
