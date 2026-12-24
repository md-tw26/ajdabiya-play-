import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/social_models.dart';
import 'package:ajdabiya_play/features/home/home_screen.dart' show FeedFooter, FeedSkeleton;
import 'package:ajdabiya_play/features/home/post_card.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/state/app_core.dart' show Paged;

/// A list of posts that the server sends page by page: with one hashtag, by
/// one person, or saved.
class PostListSliver extends StatelessWidget {
  const PostListSliver({super.key, required this.list, required this.empty});

  final Paged<String> list;
  final Widget empty;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return SliverToBoxAdapter(
      child: LoadOnce(
        key: ValueKey<Paged<String>>(list),
        load: () async {
          if (!list.ready) {
            await app.social.load(list);
          }
        },
        child: Watch(
          on: <Listenable>[app.social, app.directory],
          builder: (BuildContext context) {
            if (list.waiting) {
              return const FeedSkeleton();
            }
            if (!list.ready) {
              return FailureView(failure: list.failure!, retry: () => app.social.load(list));
            }
            final List<Post> posts = app.social.postsIn(list);
            if (posts.isEmpty) {
              return empty;
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final Post p in posts) PostCard(key: ValueKey<String>(p.id), post: p),
                if (list.hasMore)
                  NextPage(list: list, more: () => app.social.more(list))
                else
                  const FeedFooter(done: true),
              ],
            );
          },
        ),
      ),
    );
  }
}
