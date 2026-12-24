import 'dart:async';

import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/text_utils.dart';
import 'package:ajdabiya_play/data/models/social_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/home/post_widgets.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/guest_gate.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:ajdabiya_play/state/social_controller.dart' show Discussion;

/// All the comments on a post, with replies, in a sheet.
Future<void> showCommentsSheet(BuildContext context, Post post) {
  return showUiSheet<void>(
    context,
    title: context.t('التعليقات', 'Comments'),
    scrollable: false,
    maxHeightFactor: 0.94,
    padding: EdgeInsets.zero,
    builder: (BuildContext ctx) => CommentsView(post: post),
  );
}

/// The comments of a post with a box to write in. In a sheet it stands alone;
/// on the post's own screen [header] (the post itself) scrolls with them.
class CommentsView extends StatefulWidget {
  const CommentsView({super.key, required this.post, this.header});

  final Post post;
  final Widget? header;

  @override
  State<CommentsView> createState() => _CommentsViewState();
}

class _CommentsViewState extends State<CommentsView> {
  final TextEditingController _input = TextEditingController();
  final FocusNode _focus = FocusNode();
  final ScrollController _scroll = ScrollController();
  final Set<String> _open = <String>{};
  Comment? _replyTo;
  bool _canSend = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_load()));
    _input.addListener(() {
      final bool can = _input.text.trim().isNotEmpty;
      if (can != _canSend) {
        setState(() => _canSend = can);
      }
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) {
      await context.app.social.loadComments(widget.post.id);
    }
  }

  Future<void> _send() async {
    if (_busy || !requireAccount(context)) {
      return;
    }
    final String text = _input.text.trim();
    if (text.isEmpty) {
      return;
    }
    setState(() => _busy = true);
    final Outcome<Comment> r = await context.app.social.addComment(
      widget.post.id,
      text,
      parentId: _replyTo?.id,
    );
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (showFailure(context, r)) {
      return; // What was typed stays, to send it again.
    }
    final Comment c = r.value!;
    if (c.parentId != null) {
      _open.add(c.parentId!);
    }
    _input.clear();
    setState(() => _replyTo = null);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients && c.parentId == null) {
        _scroll.animateTo(_scroll.position.maxScrollExtent, duration: UiMotion.slow, curve: UiMotion.curve);
      }
    });
  }

  void _reply(Comment c) {
    if (!requireAccount(context)) {
      return;
    }
    setState(() => _replyTo = c);
    _focus.requestFocus();
  }

  Future<void> _delete(Comment c) async {
    final bool yes = await showUiConfirm(
      context,
      title: context.t('حذف التعليق؟', 'Delete this comment?'),
      description: context.t('تُحذف معه ردوده أيضاً.', 'Its replies are deleted with it.'),
      confirmLabel: context.t('حذف', 'Delete'),
      cancelLabel: context.t('إلغاء', 'Cancel'),
      destructive: true,
    );
    if (yes && mounted) {
      final Outcome<void> r = await context.app.social.deleteComment(c);
      if (mounted) {
        showFailure(context, r);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Column(
      children: <Widget>[
        Expanded(
          child: Watch(
            on: <Listenable>[app.social, app.directory],
            builder: (BuildContext context) {
              final List<Comment> top = app.social.topLevel(widget.post.id);
              final Widget? header = widget.header;
              final Discussion d = app.social.discussion(widget.post.id);
              if (header == null && !d.ready) {
                return d.failure == null
                    ? const ListSkeleton()
                    : FailureView(failure: d.failure!, retry: _load);
              }
              if (top.isEmpty && header == null) {
                return UiEmpty(
                  icon: Icons.mode_comment_outlined,
                  title: context.t('لا تعليقات بعد', 'No comments yet'),
                  description: context.t('كن أول من يعلّق.', 'Be the first to comment.'),
                );
              }
              final int lead = header == null ? 0 : 1;
              final int tail = top.isEmpty ? 1 : 0;
              return ListView.builder(
                controller: _scroll,
                padding: EdgeInsets.only(top: header == null ? 12 : 0, bottom: 12),
                itemCount: lead + top.length + tail,
                itemBuilder: (BuildContext context, int i) {
                  if (header != null && i == 0) {
                    return header;
                  }
                  if (top.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
                      child: Text(
                        !d.ready && d.failure == null
                            ? context.t('جارٍ تحميل التعليقات…', 'Loading comments…')
                            : d.failure != null && !d.ready
                            ? failureText(context, d.failure!)
                            : context.t(
                                'لا تعليقات بعد. كن أول من يعلّق.',
                                'No comments yet. Be the first to comment.',
                              ),
                        style: context.tMuted,
                        textAlign: TextAlign.center,
                      ),
                    );
                  }
                  final Comment c = top[i - lead];
                  final List<Comment> replies = app.social.repliesOf(c);
                  final bool open = _open.contains(c.id);
                  return Padding(
                    padding: EdgeInsets.fromLTRB(16, i == lead && header != null ? 16 : 0, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _CommentTile(comment: c, onReply: () => _reply(c), onDelete: () => _delete(c)),
                        if (replies.isNotEmpty && !open)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(start: 46, bottom: 8),
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: UiPressable(
                                onTap: () => setState(() => _open.add(c.id)),
                                semanticLabel: context.t('عرض الردود', 'Show replies'),
                                builder: (BuildContext context, Set<WidgetState> s) => Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 4),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Container(width: 22, height: 1, color: context.ui.borderStrong),
                                      const SizedBox(width: 8),
                                      Text(
                                        context.t(
                                          'عرض ${replies.length} ${replies.length == 1 ? 'رد' : 'ردود'}',
                                          'View ${replies.length} ${replies.length == 1 ? 'reply' : 'replies'}',
                                        ),
                                        style: context.tMutedSm.copyWith(fontWeight: FontWeight.w700),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (open)
                          for (final Comment r in replies)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(start: 44),
                              child: _CommentTile(
                                comment: r,
                                small: true,
                                onReply: () => _reply(r),
                                onDelete: () => _delete(r),
                              ),
                            ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
        _InputBar(
          controller: _input,
          focus: _focus,
          canSend: _canSend && !_busy,
          replyTo: _replyTo,
          onCancelReply: () => setState(() => _replyTo = null),
          onSend: _send,
        ),
      ],
    );
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({
    required this.comment,
    required this.onReply,
    required this.onDelete,
    this.small = false,
  });

  final Comment comment;
  final VoidCallback onReply;
  final VoidCallback onDelete;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final UserProfile author = app.directory.user(comment.authorId);
    // The author of a post can also tidy up under it.
    final bool mine =
        comment.authorId == app.auth.myId || app.social.post(comment.postId)?.authorId == app.auth.myId;
    final bool liked = comment.liked;
    final double avatar = small ? 28 : 36;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: mine ? onDelete : null,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            GestureDetector(
              onTap: () => openProfile(context, author.id),
              child: UiAvatar(
                name: author.displayName(arabic: context.isArabic),
                photo: author.photo,
                seed: author.id,
                size: avatar,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          author.displayName(arabic: context.isArabic),
                          style: context.tLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(context.fmtAgo(comment.createdAt), style: context.tMutedSm),
                    ],
                  ),
                  const SizedBox(height: 2),
                  RichPostText(comment.text),
                  const SizedBox(height: 4),
                  Row(
                    children: <Widget>[
                      _MiniAction(label: context.t('رد', 'Reply'), onTap: onReply),
                      if (mine) ...<Widget>[
                        const SizedBox(width: 14),
                        _MiniAction(label: context.t('حذف', 'Delete'), onTap: onDelete),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            UiPressable(
              onTap: () {
                if (!requireAccount(context)) {
                  return;
                }
                app.social.toggleCommentLike(comment);
              },
              semanticLabel: context.t('إعجاب', 'Like'),
              selected: liked,
              builder: (BuildContext context, Set<WidgetState> s) => Padding(
                padding: const EdgeInsets.fromLTRB(4, 2, 4, 2),
                child: Column(
                  children: <Widget>[
                    Icon(
                      liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      size: 18,
                      color: liked ? context.appColors.like : p.mutedForeground,
                    ),
                    if (comment.likes > 0) Text(compactCount(comment.likes), style: context.tMutedSm),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniAction extends StatelessWidget {
  const _MiniAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return UiPressable(
      onTap: onTap,
      semanticLabel: label,
      builder: (BuildContext context, Set<WidgetState> s) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text(
          label,
          style: context.tMutedSm.copyWith(
            fontWeight: FontWeight.w700,
            color: s.contains(WidgetState.hovered) ? context.ui.foreground : context.ui.mutedForeground,
          ),
        ),
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.focus,
    required this.canSend,
    required this.replyTo,
    required this.onCancelReply,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final bool canSend;
  final Comment? replyTo;
  final VoidCallback onCancelReply;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    return Watch(
      on: <Listenable>[app.auth, app.directory],
      builder: (BuildContext context) {
        final bool guest = app.auth.isGuest;
        final UserProfile? replyAuthor = replyTo == null ? null : app.directory.user(replyTo!.authorId);
        return Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: p.background,
            border: Border(top: BorderSide(color: p.border)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (replyAuthor != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          context.t(
                            'ترد على ${replyAuthor.displayName(arabic: true)}',
                            'Replying to ${replyAuthor.displayName(arabic: false)}',
                          ),
                          style: context.tMutedSm,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      UiIconButton(
                        icon: Icons.close_rounded,
                        tooltip: context.t('إلغاء الرد', 'Cancel reply'),
                        size: UiButtonSize.sm,
                        onPressed: onCancelReply,
                      ),
                    ],
                  ),
                ),
              if (guest)
                UiButton(
                  label: context.t('سجّل الدخول للتعليق', 'Sign in to comment'),
                  variant: UiButtonVariant.outline,
                  expand: true,
                  onPressed: () => requireAccount(context),
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    UiAvatar(
                      name: app.auth.me.displayName(arabic: context.isArabic),
                      photo: app.auth.me.photo,
                      seed: app.auth.myId,
                      size: 36,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: UiTextField(
                        controller: controller,
                        focusNode: focus,
                        hint: context.t('أضف تعليقاً…', 'Add a comment…'),
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (String _) => onSend(),
                        trailing: UiIconButton(
                          icon: Icons.send_rounded,
                          tooltip: context.t('إرسال', 'Send'),
                          size: UiButtonSize.sm,
                          iconColor: canSend ? p.primaryInk : p.mutedForeground,
                          onPressed: canSend ? onSend : null,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}
