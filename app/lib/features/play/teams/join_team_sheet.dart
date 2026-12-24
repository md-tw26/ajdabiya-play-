import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/play/teams/team_widgets.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/guest_gate.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// Ask to join a team. Guests are asked to sign in first, and a player who is
/// already in a team is told so: a player can be in one team.
Future<void> showJoinTeamSheet(BuildContext context, Team team) async {
  if (!requireAccount(context, reason: context.t('سجّل الدخول لتنضم إلى فريق.', 'Sign in to join a team.'))) {
    return;
  }
  if (context.app.teams.myTeam != null) {
    UiToast.error(
      context.t('أنت في فريق بالفعل', 'You are already in a team'),
      description: context.t('غادر فريقك الحالي لتنضم إلى غيره.', 'Leave your team to join another.'),
    );
    return;
  }
  await showUiSheet<void>(
    context,
    title: context.t('طلب الانضمام', 'Ask to join'),
    builder: (BuildContext ctx) => _JoinForm(team: team),
  );
}

class _JoinForm extends StatefulWidget {
  const _JoinForm({required this.team});

  final Team team;

  @override
  State<_JoinForm> createState() => _JoinFormState();
}

class _JoinFormState extends State<_JoinForm> {
  final TextEditingController _message = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final String done = context.t('أُرسل طلبك', 'Request sent');
    final String note = context.t(
      'سيردّ عليك قائد ${context.bi(widget.team.name)} قريباً.',
      'The captain of ${context.bi(widget.team.name)} will answer soon.',
    );
    setState(() => _busy = true);
    final Outcome<void> r = await context.app.teams.requestJoin(widget.team.id, _message.text);
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (!showFailure(context, r)) {
      Navigator.of(context).pop();
      UiToast.success(done, description: note);
    }
  }

  @override
  Widget build(BuildContext context) {
    final UserProfile me = context.app.auth.me;
    final Team t = widget.team;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            TeamCrestOf(t, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    context.bi(t.name),
                    style: context.tTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    t.needs.isEmpty
                        ? context.t('يبحث عن لاعبين', 'Recruiting')
                        : context.t(
                            'يحتاج: ${t.needs.map((PlayPosition p) => context.bi(p.label)).join('، ')}',
                            'Needs: ${t.needs.map((PlayPosition p) => context.bi(p.label)).join(', ')}',
                          ),
                    style: context.tMutedSm,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        UiAlert(
          icon: Icons.badge_outlined,
          title: context.t('يرى القائد ملفك', 'The captain sees your profile'),
          description: context.t(
            'مركزك ${context.bi(me.position.label)} ومستواك ${context.bi(me.level.label)}.',
            'You play ${context.bi(me.position.label)} at ${context.bi(me.level.label)} level.',
          ),
        ),
        const SizedBox(height: 14),
        UiTextField(
          controller: _message,
          label: context.t('رسالة للقائد (اختياري)', 'Message to the captain (optional)'),
          hint: context.t('عرّف بنفسك وبمتى تستطيع اللعب.', 'Say who you are and when you can play.'),
          minLines: 3,
          maxLines: 5,
          maxLength: 200,
          showCounter: true,
        ),
        const SizedBox(height: 16),
        UiButton(
          label: context.t('أرسل الطلب', 'Send request'),
          icon: Icons.send_rounded,
          size: UiButtonSize.lg,
          expand: true,
          loading: _busy,
          onPressed: _send,
        ),
      ],
    );
  }
}
