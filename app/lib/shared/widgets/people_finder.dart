import 'dart:async';

import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/chat_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/state/chat_controller.dart' show InboxFilter;
import 'package:ajdabiya_play/state/outcome.dart';

/// A box to find a person, with people under it: the ones I talk to and
/// follow while it is empty, everyone who matches while typing.
class PeopleFinder extends StatefulWidget {
  const PeopleFinder({super.key, required this.row, this.limit = 20, this.autofocus = false});

  final Widget Function(BuildContext context, UserProfile person) row;
  final int limit;
  final bool autofocus;

  @override
  State<PeopleFinder> createState() => _PeopleFinderState();
}

class _PeopleFinderState extends State<PeopleFinder> {
  final TextEditingController _query = TextEditingController();
  Timer? _debounce;
  int _turn = 0;
  bool _busy = false;
  Outcome<List<UserProfile>>? _found;

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _changed(String text) {
    _debounce?.cancel();
    final int turn = ++_turn;
    if (text.trim().isEmpty) {
      setState(() {
        _busy = false;
        _found = null;
      });
      return;
    }
    setState(() => _busy = true);
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      final Outcome<List<UserProfile>> r = await context.app.search.people(text);
      if (mounted && turn == _turn) {
        setState(() {
          _busy = false;
          _found = r;
        });
      }
    });
  }

  /// Without words: people I talk to, then the ones I follow, then suggestions.
  List<UserProfile> _known(AppState app) {
    final Map<String, UserProfile> out = <String, UserProfile>{};
    void add(String? id) {
      final UserProfile? u = id == null ? null : app.directory.find(id);
      final bool person = u != null && u.role != AccountRole.admin && !u.gone;
      if (person && u.id != app.auth.myId && !app.social.isBlocked(u.id)) {
        out[u.id] = u;
      }
    }

    for (final ChatThread t in app.chat.inbox(filter: InboxFilter.direct)) {
      if (t.kind == ChatKind.direct) {
        add(app.chat.otherId(t));
      }
    }
    app.social.followingOf(app.auth.myId).ids.forEach(add);
    app.social.suggestedIds.forEach(add);
    return out.values.toList();
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return LoadOnce(
      load: () async {
        if (app.auth.isSignedIn) {
          await app.social.loadPeople(app.auth.myId, followers: false);
        }
      },
      child: Watch(
        on: <Listenable>[app.chat, app.social, app.directory],
        builder: (BuildContext context) {
          final Outcome<List<UserProfile>>? found = _found;
          final List<UserProfile> people =
              (found == null ? _known(app) : found.value ?? const <UserProfile>[])
                  .where((UserProfile u) => u.id != app.auth.myId && !app.social.isBlocked(u.id))
                  .take(widget.limit)
                  .toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              UiTextField(
                controller: _query,
                hint: context.t('ابحث بالاسم أو @المستخدم', 'Search by name or @username'),
                leading: const Icon(Icons.search_rounded),
                textInputAction: TextInputAction.search,
                autofocus: widget.autofocus,
                onChanged: _changed,
              ),
              const SizedBox(height: 10),
              if (found == null && !_busy && people.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(context.t('مقترحون لك', 'Suggested'), style: context.tMutedSm),
                ),
              if (_busy && people.isEmpty)
                const ListSkeleton(rows: 3, padding: EdgeInsets.symmetric(vertical: 8))
              else if (people.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Text(
                    found?.failure != null
                        ? failureText(context, found!.failure!)
                        : found == null
                        ? context.t('اكتب اسم لاعب للبحث عنه.', 'Type a name to find a player.')
                        : context.t('لا يوجد لاعب بهذا الاسم.', 'No player with that name.'),
                    style: context.tMuted,
                    textAlign: TextAlign.center,
                  ),
                )
              else
                for (final UserProfile u in people) widget.row(context, u),
            ],
          );
        },
      ),
    );
  }
}
