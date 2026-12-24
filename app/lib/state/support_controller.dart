import 'package:ajdabiya_play/core/net/json.dart';
import 'package:ajdabiya_play/data/json/misc_json.dart';
import 'package:ajdabiya_play/data/models/misc_models.dart';
import 'package:ajdabiya_play/state/app_core.dart';
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:flutter/foundation.dart';

/// Questions to the team and reports about posts, people and pitches.
/// A report is a ticket with a target.
class SupportController extends ChangeNotifier {
  SupportController(this._core);

  final AppCore _core;
  final Load load = Load();

  /// Newest first.
  List<SupportTicket> tickets = const <SupportTicket>[];

  void reset() {
    tickets = const <SupportTicket>[];
    load.reset();
    notifyListeners();
  }

  Future<void> loadTickets() async {
    if (_core.myId.isEmpty) {
      return;
    }
    await load.run(() async {
      final Json answer = await _core.get('/tickets/');
      tickets = answer.objects('tickets').map(ticketFromJson).toList();
    }, notifyListeners);
  }

  /// [targetType] and [targetId] name what is reported ("post", "user" …);
  /// [target] is how the person sees it.
  Future<Outcome<SupportTicket>> submit({
    required String subject,
    required String category,
    required String message,
    bool isReport = false,
    String target = '',
    String targetType = '',
    String targetId = '',
  }) => attempt(() async {
    final Json answer = await _core.post('/tickets/', <String, Object>{
      'subject': subject.trim(),
      'category': category,
      'message': message.trim(),
      'report': isReport,
      'target_label': target,
      'target_type': targetType,
      'target_id': targetId,
    });
    final SupportTicket t = ticketFromJson(answer.object('ticket') ?? const <String, dynamic>{});
    tickets = <SupportTicket>[t, ...tickets];
    notifyListeners();
    return t;
  });
}
