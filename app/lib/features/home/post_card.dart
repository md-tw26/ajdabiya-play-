import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/social_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/home/comments_sheet.dart';
import 'package:ajdabiya_play/features/home/post_widgets.dart';
import 'package:ajdabiya_play/features/home/share_sheet.dart';
import 'package:ajdabiya_play/features/support/report_sheet.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/guest_gate.dart';
import 'package:ajdabiya_play/shared/widgets/inline_link.dart';
import 'package:ajdabiya_play/shared/widgets/media_view.dart';
import 'package:ajdabiya_play/shared/widgets/photo_viewer.dart';
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

enum _Act { edit, delete, save, follow, copy, hide, report, block }

/// One post in the feed: who wrote it, what it says, its picture, clip, poll,
/// recruit card or result, and the like, comment, share and save buttons.
class PostCard extends StatefulWidget {
  const PostCard({super.key, required this.post, this.bordered = false});

  final Post post;

  /// A card with its own border (wide layouts) instead of a divider below.
  final bool bordered;

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> with SingleTickerProviderStateMixin {
  late final AnimationController _heart = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 720),
  );
  bool _expanded = false;

  Post get _post => widget.post;

  @override
  void dispose() {
    _heart.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- actions --

  void _toggleLike() {
    if (!requireAccount(context)) {
      return;
    }
    context.app.social.toggleLike(_post.id);
  }

  void _doubleTapLike() {
    if (!requireAccount(context)) {
      return;
    }
    context.app.social.like(_post.id);
    _heart.forward(from: 0);
  }

  void _toggleSave() {
    if (!requireAccount(context)) {
      return;
    }
    final bool was = _post.saved;
    context.app.social.toggleSave(_post.id);
    UiToast.show(
      was ? context.t('أُزيل من المحفوظات', 'Removed from saved') : context.t('تم الحفظ', 'Saved'),
      kind: was ? UiToastKind.neutral : UiToastKind.success,
    );
  }

  void _openPhoto() => openPhoto(context, file: _post.media, art: _post.mediaVariant, caption: _post.text);

  Future<void> _edit() async {
    final String? text = await showUiSheet<String>(
      context,
      title: context.t('تعديل المنشور', 'Edit post'),
      builder: (BuildContext ctx) => _EditBody(initial: _post.text, allowEmpty: _post.kind != PostKind.text),
    );
    if (text == null || !mounted) {
      return;
    }
    final Outcome<void> r = await context.app.social.editText(_post.id, text);
    if (mounted && !showFailure(context, r)) {
      UiToast.success(context.t('تم حفظ التعديل', 'Changes saved'));
    }
  }

  Future<void> _delete() async {
    final AppState app = context.app;
    final String done = context.t('تم حذف المنشور', 'Post deleted');
    final bool yes = await showUiConfirm(
      context,
      title: context.t('حذف المنشور؟', 'Delete this post?'),
      description: context.t(
        'سيُحذف المنشور وتعليقاته نهائياً.',
        'The post and its comments are removed for good.',
      ),
      confirmLabel: context.t('حذف', 'Delete'),
      cancelLabel: context.t('إلغاء', 'Cancel'),
      destructive: true,
    );
    if (!yes) {
      return;
    }
    final Outcome<void> r = await app.social.delete(_post.id);
    if (r.ok) {
      UiToast.success(done);
    } else if (mounted) {
      showFailure(context, r);
    }
  }

  Future<void> _block(UserProfile author) async {
    if (!requireAccount(context)) {
      return;
    }
    final AppState app = context.app;
    final String name = author.displayName(arabic: context.isArabic);
    final String done = context.t('تم الحظر', 'Blocked');
    final bool yes = await showUiConfirm(
      context,
      title: context.t('حظر $name؟', 'Block $name?'),
      description: context.t(
        'لن ترى منشوراته وقصصه، ولن يتمكن من مراسلتك. يمكنك إلغاء الحظر من الإعدادات.',
        'You will not see their posts or stories and they cannot message you. You can unblock in Settings.',
      ),
      confirmLabel: context.t('حظر', 'Block'),
      cancelLabel: context.t('إلغاء', 'Cancel'),
      destructive: true,
    );
    if (!yes) {
      return;
    }
    app.social.block(author.id);
    UiToast.success(done);
  }

  Future<void> _onMenu(_Act act, UserProfile author) async {
    final AppState app = context.app;
    switch (act) {
      case _Act.edit:
        await _edit();
      case _Act.delete:
        await _delete();
      case _Act.save:
        _toggleSave();
      case _Act.follow:
        if (requireAccount(context)) {
          app.social.toggleFollow(author.id);
        }
      case _Act.copy:
        await Clipboard.setData(ClipboardData(text: postLink(context, _post)));
        if (mounted) {
          UiToast.success(context.t('تم نسخ الرابط', 'Link copied'));
        }
      case _Act.hide:
        if (!requireAccount(context)) {
          return;
        }
        final String id = _post.id;
        app.social.hide(id);
        UiToast.show(
          context.t('تم إخفاء المنشور', 'Post hidden'),
          actionLabel: context.t('تراجع', 'Undo'),
          onAction: () => app.social.unhide(id),
        );
      case _Act.report:
        if (requireAccount(context)) {
          await showReportSheet(
            context,
            target: context.t('هذا المنشور', 'this post'),
            targetType: 'post',
            targetId: _post.id,
          );
        }
      case _Act.block:
        await _block(author);
    }
  }

  List<UiMenuItem<_Act>> _menu(
    BuildContext context, {
    required bool mine,
    required bool saved,
    required bool following,
  }) {
    if (mine) {
      return <UiMenuItem<_Act>>[
        UiMenuItem<_Act>(value: _Act.edit, label: context.t('تعديل', 'Edit'), icon: Icons.edit_outlined),
        UiMenuItem<_Act>(
          value: _Act.copy,
          label: context.t('نسخ الرابط', 'Copy link'),
          icon: Icons.link_rounded,
        ),
        UiMenuItem<_Act>(
          value: _Act.delete,
          label: context.t('حذف', 'Delete'),
          icon: Icons.delete_outline_rounded,
          destructive: true,
          dividerBefore: true,
        ),
      ];
    }
    return <UiMenuItem<_Act>>[
      UiMenuItem<_Act>(
        value: _Act.save,
        label: saved ? context.t('إزالة من المحفوظات', 'Unsave') : context.t('حفظ', 'Save'),
        icon: saved ? Icons.bookmark_remove_outlined : Icons.bookmark_border_rounded,
      ),
      UiMenuItem<_Act>(
        value: _Act.follow,
        label: following ? context.t('إلغاء المتابعة', 'Unfollow') : context.t('متابعة', 'Follow'),
        icon: following ? Icons.person_remove_outlined : Icons.person_add_alt_1_outlined,
      ),
      UiMenuItem<_Act>(
        value: _Act.copy,
        label: context.t('نسخ الرابط', 'Copy link'),
        icon: Icons.link_rounded,
      ),
      UiMenuItem<_Act>(
        value: _Act.hide,
        label: context.t('إخفاء المنشور', 'Hide post'),
        icon: Icons.visibility_off_outlined,
        dividerBefore: true,
      ),
      UiMenuItem<_Act>(
        value: _Act.report,
        label: context.t('إبلاغ', 'Report'),
        icon: Icons.flag_outlined,
        destructive: true,
      ),
      UiMenuItem<_Act>(
        value: _Act.block,
        label: context.t('حظر صاحب المنشور', 'Block this person'),
        icon: Icons.block_rounded,
        destructive: true,
      ),
    ];
  }

  // ------------------------------------------------------------------ build --

  Widget _header(BuildContext context, AppState app, UserProfile author) {
    final bool mine = author.id == app.auth.myId;
    final bool following = app.social.isFollowing(author.id);
    final bool official = author.role == AccountRole.venueOwner || author.role == AccountRole.organizer;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: <Widget>[
          GestureDetector(
            onTap: () => openProfile(context, author.id),
            child: UiAvatar(
              name: author.displayName(arabic: context.isArabic),
              photo: author.photo,
              seed: author.id,
              size: 42,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => openProfile(context, author.id),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          author.displayName(arabic: context.isArabic),
                          style: context.tLabel.copyWith(fontWeight: FontWeight.w700),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (author.verified) ...<Widget>[
                        const SizedBox(width: 4),
                        Icon(Icons.verified_rounded, size: 16, color: context.appColors.verified),
                      ],
                      if (official) ...<Widget>[
                        const SizedBox(width: 6),
                        UiBadge(context.bi(author.role.label), variant: UiBadgeVariant.outline, dense: true),
                      ],
                    ],
                  ),
                  Text(
                    [
                      ltr('@${author.username}'),
                      context.fmtAgo(_post.createdAt),
                      if (_post.edited) context.t('معدّل', 'edited'),
                    ].join(' · '),
                    style: context.tMutedSm,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
          if (!mine && !following) ...<Widget>[
            const SizedBox(width: 8),
            UiButton(
              label: context.t('متابعة', 'Follow'),
              variant: UiButtonVariant.secondary,
              size: UiButtonSize.sm,
              onPressed: () {
                if (requireAccount(context)) {
                  app.social.toggleFollow(author.id);
                }
              },
            ),
          ],
          UiMenuButton<_Act>(
            tooltip: context.t('المزيد', 'More'),
            items: _menu(context, mine: mine, saved: _post.saved, following: following),
            onSelected: (_Act a) => _onMenu(a, author),
          ),
        ],
      ),
    );
  }

  Widget _text(BuildContext context) {
    final String text = _post.text;
    if (text.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    final bool long = text.length > 240 || '\n'.allMatches(text).length >= 5;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: RichPostText(text, maxLines: _expanded || !long ? null : 6),
          ),
          if (long && !_expanded)
            InlineLink(
              label: context.t('عرض المزيد', 'See more'),
              style: context.tSmall,
              onTap: () => setState(() => _expanded = true),
            ),
        ],
      ),
    );
  }

  Widget _media(BuildContext context) {
    final UiPalette p = context.ui;
    final bool video = _post.kind == PostKind.highlight;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      child: Semantics(
        image: true,
        label: video ? context.t('مقطع من المباراة', 'Match clip') : context.t('صورة المنشور', 'Post photo'),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: UiRadius.rXl,
            border: Border.all(color: p.border),
          ),
          child: ClipRRect(
            borderRadius: UiRadius.rXl,
            child: AspectRatio(
              aspectRatio: video ? 1.25 : (_post.media?.ratio ?? 1.25).clamp(0.8, 1.9),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: video ? null : _openPhoto,
                onDoubleTap: _doubleTapLike,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    if (video && _post.media != null)
                      ClipPlayer(file: _post.media!, art: _post.mediaVariant)
                    else
                      MediaPicture(file: _post.media, art: _post.mediaVariant),
                    IgnorePointer(
                      child: Center(child: _HeartBurst(animation: _heart)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _actions(BuildContext context, AppState app) {
    final bool liked = _post.liked;
    final bool saved = _post.saved;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
      child: Row(
        children: <Widget>[
          PostActionButton(
            icon: Icons.favorite_border_rounded,
            activeIcon: Icons.favorite_rounded,
            label: context.t('إعجاب', 'Like'),
            active: liked,
            activeColor: context.likeColor,
            count: _post.likes,
            onTap: _toggleLike,
          ),
          PostActionButton(
            icon: Icons.mode_comment_outlined,
            label: context.t('تعليقات', 'Comments'),
            count: _post.comments,
            onTap: () => showCommentsSheet(context, _post),
          ),
          PostActionButton(
            icon: Icons.send_rounded,
            label: context.t('مشاركة', 'Share'),
            count: _post.shares,
            onTap: () => showShareSheet(context, _post),
          ),
          const Spacer(),
          PostActionButton(
            icon: Icons.bookmark_border_rounded,
            activeIcon: Icons.bookmark_rounded,
            label: context.t('حفظ', 'Save'),
            active: saved,
            onTap: _toggleSave,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    return Watch(
      on: <Listenable>[app.social, app.directory, app.auth],
      builder: (BuildContext context) {
        final UserProfile author = app.directory.user(_post.authorId);
        final Widget body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _header(context, app, author),
            _text(context),
            if (_post.kind == PostKind.recruit && _post.recruit != null) RecruitCard(post: _post),
            if (_post.kind == PostKind.result && _post.result != null) ResultCard(post: _post),
            if (_post.kind == PostKind.poll && _post.options.isNotEmpty) PollCard(post: _post),
            if (_post.hasMedia) _media(context),
            _actions(context, app),
            if (_post.comments > 0)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 16, end: 16),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: InlineLink(
                    label: context.t(
                      _post.comments == 1 ? 'عرض التعليق' : 'عرض كل التعليقات (${_post.comments})',
                      _post.comments == 1 ? 'View the comment' : 'View all ${_post.comments} comments',
                    ),
                    style: context.tSmall.copyWith(color: p.mutedForeground),
                    onTap: () => showCommentsSheet(context, _post),
                  ),
                ),
              )
            else
              const SizedBox(height: 6),
          ],
        );
        if (widget.bordered) {
          return Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.only(top: 14, bottom: 4),
            decoration: BoxDecoration(
              color: p.card,
              borderRadius: UiRadius.rXl,
              border: Border.all(color: p.border),
            ),
            child: body,
          );
        }
        return Container(
          padding: const EdgeInsets.only(top: 14, bottom: 2),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: p.border)),
          ),
          child: body,
        );
      },
    );
  }
}

/// The big heart that pops on a double tap.
class _HeartBurst extends StatelessWidget {
  const _HeartBurst({required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (BuildContext context, Widget? _) {
        final double t = animation.value;
        if (t == 0 || t == 1) {
          return const SizedBox.shrink();
        }
        final double pop = Curves.easeOutBack.transform((t / 0.4).clamp(0.0, 1.0));
        final double fade = t < 0.6 ? 1.0 : (1.0 - (t - 0.6) / 0.4).clamp(0.0, 1.0);
        return Opacity(
          opacity: fade,
          child: Transform.scale(
            scale: 0.3 + 0.9 * pop,
            child: const Icon(
              Icons.favorite_rounded,
              size: 96,
              color: Color(0xFFFFFFFF),
              shadows: <Shadow>[Shadow(color: Color(0x66000000), blurRadius: 24)],
            ),
          ),
        );
      },
    );
  }
}

class _EditBody extends StatefulWidget {
  const _EditBody({required this.initial, required this.allowEmpty});

  final String initial;
  final bool allowEmpty;

  @override
  State<_EditBody> createState() => _EditBodyState();
}

class _EditBodyState extends State<_EditBody> {
  late final TextEditingController _text = TextEditingController(text: widget.initial);

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool get _valid {
    final String t = _text.text.trim();
    return (widget.allowEmpty || t.isNotEmpty) && t != widget.initial.trim();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        UiTextField(
          controller: _text,
          autofocus: true,
          minLines: 4,
          maxLines: 8,
          maxLength: 500,
          showCounter: true,
          hint: context.t('اكتب شيئاً…', 'Write something…'),
        ),
        const SizedBox(height: 16),
        UiButton(
          label: context.t('حفظ', 'Save'),
          variant: UiButtonVariant.gradient,
          size: UiButtonSize.lg,
          onPressed: _valid ? () => Navigator.of(context).pop(_text.text.trim()) : null,
        ),
      ],
    );
  }
}
