import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/bi.dart';
import 'package:ajdabiya_play/data/models/chat_models.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/shared/pick_media.dart';
import 'package:ajdabiya_play/shared/venue_text.dart';
import 'package:ajdabiya_play/state/app_core.dart' show OutgoingFile;

/// What can be sent besides words: a picture, a pitch, a match invite. The
/// thing chosen is sent straight away and the sheet closes.
Future<void> showChatAttachSheet(
  BuildContext context, {
  required ChatThread thread,
  required VoidCallback onSent,
  String? replyToId,
}) {
  return showUiSheet<void>(
    context,
    builder: (BuildContext ctx) => _AttachBody(thread: thread, replyToId: replyToId, onSent: onSent),
  );
}

enum _Step { menu, pitch, match }

class _AttachBody extends StatefulWidget {
  const _AttachBody({required this.thread, required this.onSent, this.replyToId});

  final ChatThread thread;
  final String? replyToId;
  final VoidCallback onSent;

  @override
  State<_AttachBody> createState() => _AttachBodyState();
}

class _AttachBodyState extends State<_AttachBody> {
  _Step _step = _Step.menu;

  void _done() {
    Navigator.of(context).pop();
    widget.onSent();
  }

  Future<void> _sendPhoto() async {
    final OutgoingFile? photo = await pickPhoto(context);
    if (photo == null || !mounted) {
      return;
    }
    context.app.chat.send(
      widget.thread.id,
      kind: MessageKind.image,
      photo: photo,
      replyToId: widget.replyToId,
    );
    _done();
  }

  void _sendPitch(Venue venue) {
    context.app.chat.send(
      widget.thread.id,
      text: context.bi(venue.name),
      kind: MessageKind.location,
      refId: venue.id,
      replyToId: widget.replyToId,
    );
    _done();
  }

  void _sendMatch(MatchGame match) {
    context.app.chat.send(
      widget.thread.id,
      text: context.t('دعوة إلى مباراة', 'Match invite'),
      kind: MessageKind.matchInvite,
      refId: match.id,
      replyToId: widget.replyToId,
    );
    _done();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: UiMotion.base,
      child: KeyedSubtree(
        key: ValueKey<_Step>(_step),
        child: switch (_step) {
          _Step.menu => _menu(context),
          _Step.pitch => _pitches(context),
          _Step.match => _matches(context),
        },
      ),
    );
  }

  Widget _header(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: <Widget>[
          UiIconButton(
            icon: Icons.arrow_back_rounded,
            tooltip: context.t('رجوع', 'Back'),
            size: UiButtonSize.sm,
            onPressed: () => setState(() => _step = _Step.menu),
          ),
          const SizedBox(width: 6),
          Expanded(child: Text(title, style: context.tTitle)),
        ],
      ),
    );
  }

  Widget _menu(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 14),
          child: Text(context.t('إرفاق', 'Attach'), style: context.tTitle),
        ),
        Row(
          children: <Widget>[
            Expanded(
              child: _Option(
                icon: Icons.photo_outlined,
                label: context.t('صورة', 'Photo'),
                onTap: _sendPhoto,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Option(
                icon: Icons.location_on_outlined,
                label: context.t('ملعب', 'Pitch'),
                onTap: () => setState(() => _step = _Step.pitch),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Option(
                icon: Icons.sports_soccer_outlined,
                label: context.t('دعوة مباراة', 'Match invite'),
                onTap: () => setState(() => _step = _Step.match),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _pitches(BuildContext context) {
    final List<Venue> venues = context.app.directory.venues;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _header(context, context.t('أرسل موقع ملعب', 'Send a pitch')),
        if (venues.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              context.t('لا ملاعب متاحة الآن.', 'No pitches available right now.'),
              style: context.tMuted,
              textAlign: TextAlign.center,
            ),
          )
        else
          for (final Venue v in venues)
            UiItem(
              padding: const EdgeInsets.symmetric(vertical: 10),
              leading: const UiIconBox(Icons.location_on_rounded, size: 42),
              title: context.bi(v.name),
              subtitle: venuePlace(context, v),
              onTap: () => _sendPitch(v),
            ),
      ],
    );
  }

  Widget _matches(BuildContext context) {
    final AppState app = context.app;
    final List<MatchGame> list = app.matches.mineUpcoming.take(8).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _header(context, context.t('ادعُ إلى مباراة', 'Invite to a match')),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              context.t(
                'ليست لديك مباريات قادمة. أنشئ مباراة أو انضم إلى واحدة ثم ادعُ أصدقاءك.',
                'You have no upcoming matches. Create or join one, then invite your friends.',
              ),
              style: context.tMuted,
              textAlign: TextAlign.center,
            ),
          )
        else
          for (final MatchGame m in list)
            UiItem(
              padding: const EdgeInsets.symmetric(vertical: 10),
              leading: const UiIconBox(Icons.sports_soccer_rounded, size: 42),
              title: context.bi(app.directory.venue(m.venueId)?.name ?? const Bi('', '')),
              subtitle: '${context.fmtWhen(m.start)} · ${m.playerIds.length}/${m.playersNeeded}',
              onTap: () => _sendMatch(m),
            ),
      ],
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return UiPressable(
      onTap: onTap,
      semanticLabel: label,
      builder: (BuildContext context, Set<WidgetState> s) => Container(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 6),
        decoration: BoxDecoration(
          color: s.contains(WidgetState.hovered) ? p.accent : p.card,
          borderRadius: UiRadius.rXl,
          border: Border.all(color: p.border),
          boxShadow: s.contains(WidgetState.focused) ? p.focusRing() : const <BoxShadow>[],
        ),
        child: Column(
          children: <Widget>[
            Icon(icon, size: 26, color: p.primaryInk),
            const SizedBox(height: 8),
            Text(
              label,
              style: context.tLabel,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
