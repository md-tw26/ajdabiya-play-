import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/social_models.dart';
import 'package:ajdabiya_play/features/home/comments_sheet.dart';
import 'package:ajdabiya_play/features/home/home_screen.dart' show FeedSkeleton;
import 'package:ajdabiya_play/features/home/post_card.dart';
import 'package:ajdabiya_play/features/home/post_list.dart';
import 'package:ajdabiya_play/features/home/post_widgets.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';

/// One post on its own screen, with its comments under it.
class PostScreen extends StatelessWidget {
  const PostScreen({super.key, required this.postId});

  final String postId;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Scaffold(
      appBar: UiAppBar(title: context.t('المنشور', 'Post')),
      body: RemoteItem<Post>(
        on: <Listenable>[app.social],
        find: () => app.social.post(postId),
        load: () => app.social.loadPost(postId),
        skeleton: const FeedSkeleton(),
        gone: (BuildContext context) => UiEmpty(
          icon: Icons.layers_clear_outlined,
          title: context.t('المنشور غير متاح', 'This post is gone'),
          description: context.t('ربما حذفه صاحبه.', 'Its author may have deleted it.'),
          action: UiButton(
            label: context.t('رجوع', 'Go back'),
            variant: UiButtonVariant.outline,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        builder: (BuildContext context, Post post) => UiMaxWidth(
          maxWidth: 640,
          child: CommentsView(
            post: post,
            header: PostCard(post: post),
          ),
        ),
      ),
    );
  }
}

/// Everything posted with one hashtag, newest first.
class HashtagScreen extends StatelessWidget {
  const HashtagScreen({super.key, required this.tag});

  final String tag;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    return Scaffold(
      appBar: UiAppBar(
        titleWidget: Text(
          tag,
          style: context.tTitle,
          textDirection: directionOfText(tag),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: UiMaxWidth(
        maxWidth: 640,
        child: CustomScrollView(
          slivers: <Widget>[
            SliverToBoxAdapter(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: p.border)),
                ),
                child: Row(
                  children: <Widget>[
                    const UiIconBox(Icons.tag_rounded, size: 52),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        tag,
                        style: context.tH3,
                        textDirection: directionOfText(tag),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            PostListSliver(
              list: app.social.tagged(tag),
              empty: UiEmpty(
                icon: Icons.tag_rounded,
                title: context.t('لا منشورات بهذا الوسم', 'No posts with this tag'),
                description: context.t('كن أول من ينشر به.', 'Be the first to post with it.'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
