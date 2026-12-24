import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/text_utils.dart';
import 'package:ajdabiya_play/data/models/chat_models.dart';
import 'package:ajdabiya_play/data/models/social_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/guest_gate.dart';
import 'package:ajdabiya_play/shared/widgets/people_finder.dart';
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

/// The link to a post: a page on the server that anyone can open, with the
/// post's words and picture, also without the app.
String postLink(BuildContext context, Post post) => '${context.app.address.base}/p/${post.id}';

/// Share a post: copy its link, send it to a player in a chat, or put it on
/// your story.
Future<void> showShareSheet(BuildContext context, Post post) {
  return showUiSheet<void>(
    context,
    title: context.t('مشاركة المنشور', 'Share post'),
    builder: (BuildContext ctx) => _ShareBody(post: post),
  );
}

String _snippet(Post post, {int max = 90}) {
  final String text = post.text.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (text.length <= max) {
    return text;
  }
  return '${text.substring(0, max).trimRight()}…';
}

class _ShareBody extends StatefulWidget {
  const _ShareBody({required this.post});

  final Post post;

  @override
  State<_ShareBody> createState() => _ShareBodyState();
}

class _ShareBodyState extends State<_ShareBody> {
  final Set<String> _sent = <String>{};
  bool _busy = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: postLink(context, widget.post)));
    if (!mounted) {
      return;
    }
    context.app.social.recordShare(widget.post.id);
    Navigator.of(context).pop();
    UiToast.success(context.t('تم نسخ الرابط', 'Link copied'));
  }

  Future<void> _toStory() async {
    if (_busy || !requireAccount(context)) {
      return;
    }
    setState(() => _busy = true);
    final AppState app = context.app;
    final Outcome<void> r = await app.social.addStory(
      kind: StoryKind.gradient,
      caption: _snippet(widget.post, max: 110),
      variant: stableHash(widget.post.id) % 5,
    );
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (showFailure(context, r)) {
      return;
    }
    app.social.recordShare(widget.post.id);
    Navigator.of(context).pop();
    UiToast.success(context.t('أُضيف إلى قصتك', 'Added to your story'));
  }

  Future<void> _send(UserProfile person) async {
    if (!requireAccount(context)) {
      return;
    }
    setState(() => _sent.add(person.id));
    final AppState app = context.app;
    final String author = app.directory.user(widget.post.authorId).displayName(arabic: context.isArabic);
    final Outcome<ChatThread> r = await app.chat.openDirect(person.id);
    if (!r.ok) {
      if (mounted) {
        setState(() => _sent.remove(person.id));
        showFailure(context, r);
      }
      return;
    }
    app.chat.send(
      r.value!.id,
      text: '$author: ${_snippet(widget.post)}',
      kind: MessageKind.post,
      refId: widget.post.id,
    );
    app.social.recordShare(widget.post.id);
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final String link = postLink(context, widget.post);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: _QuickAction(
                icon: Icons.link_rounded,
                label: context.t('نسخ الرابط', 'Copy link'),
                onTap: _copy,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _QuickAction(
                icon: Icons.auto_awesome_motion_rounded,
                label: context.t('إلى قصتي', 'Add to story'),
                onTap: _toStory,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(context.t('أرسل إلى لاعب', 'Send to a player'), style: context.tTitle),
        const SizedBox(height: 10),
        PeopleFinder(
          limit: 12,
          row: (BuildContext context, UserProfile u) => _PersonRow(
            person: u,
            online: app.chat.isOnline(u.id),
            sent: _sent.contains(u.id),
            onSend: () => _send(u),
          ),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: p.subtle,
            borderRadius: UiRadius.rLg,
            border: Border.all(color: p.border),
          ),
          child: Row(
            children: <Widget>[
              Icon(Icons.link_rounded, size: 16, color: p.mutedForeground),
              const SizedBox(width: 8),
              Expanded(
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(link, style: context.tMutedSm, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return UiPressable(
      onTap: onTap,
      semanticLabel: label,
      builder: (BuildContext context, Set<WidgetState> s) {
        final bool hot = s.contains(WidgetState.hovered);
        return Container(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          decoration: BoxDecoration(
            color: hot ? p.accent : p.card,
            borderRadius: UiRadius.rXl,
            border: Border.all(color: p.border),
            boxShadow: s.contains(WidgetState.focused) ? p.focusRing() : const <BoxShadow>[],
          ),
          child: Column(
            children: <Widget>[
              Icon(icon, size: 24, color: p.foreground),
              const SizedBox(height: 8),
              Text(
                label,
                style: context.tLabel,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({required this.person, required this.online, required this.sent, required this.onSend});

  final UserProfile person;
  final bool online;
  final bool sent;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          UiAvatar(
            name: person.displayName(arabic: context.isArabic),
            photo: person.photo,
            seed: person.id,
            size: 42,
            online: online,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  person.displayName(arabic: context.isArabic),
                  style: context.tLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '@${person.username}',
                    style: context.tMutedSm,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          UiButton(
            label: sent ? context.t('أُرسل', 'Sent') : context.t('إرسال', 'Send'),
            icon: sent ? Icons.check_rounded : null,
            variant: sent ? UiButtonVariant.secondary : UiButtonVariant.outline,
            size: UiButtonSize.sm,
            onPressed: sent ? null : onSend,
          ),
        ],
      ),
    );
  }
}
