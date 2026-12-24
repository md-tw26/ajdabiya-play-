import 'dart:async';
import 'dart:math' as math;

import 'package:ajdabiya_play/core/net/json.dart';
import 'package:ajdabiya_play/core/net/live_connection.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/data/json/social_json.dart';
import 'package:ajdabiya_play/data/models/social_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/state/app_core.dart';
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:flutter/foundation.dart';

enum FeedFilter { all, following, recruit, results, polls }

class TrendingTag {
  const TrendingTag(this.tag, this.posts);

  final String tag;
  final int posts;
}

/// The comments under one post.
class Discussion extends Load {
  List<Comment> comments = <Comment>[];
}

/// A list of people: who follows someone, who someone follows.
class PeopleList extends Load {
  List<String> ids = const <String>[];
}

/// Posts, comments, follows and stories.
///
/// A tap changes the screen at once; the server hears about it in the
/// background, and if it says no the change is taken back.
class SocialController extends ChangeNotifier {
  SocialController(this._core) {
    _hearing = _core.live.events.listen(_hear);
  }

  final AppCore _core;
  late final StreamSubscription<LiveEvent> _hearing;

  final Map<String, Post> _posts = <String, Post>{};
  final Map<String, Paged<String>> _lists = <String, Paged<String>>{};
  final Map<String, Discussion> _discussions = <String, Discussion>{};
  final Map<String, PeopleList> _people = <String, PeopleList>{};
  final Set<String> _hidden = <String>{};

  @override
  void dispose() {
    unawaited(_hearing.cancel());
    super.dispose();
  }

  /// Another account, or none: nothing of the last one stays.
  void reset() {
    _posts.clear();
    _lists.clear();
    _discussions.clear();
    _people.clear();
    _hidden.clear();
    _stories = <StoryGroup>[];
    storiesLoad.reset();
    freshPosts = 0;
    blockedIds = const <String>{};
    suggestedIds = const <String>[];
    _tags = const <TrendingTag>[];
    _popular = const <String>[];
    popularLoad.reset();
    notifyListeners();
  }

  void _hear(LiveEvent event) {
    if (event.topic == 'feed') {
      // Mine comes back with the answer to "publish"; it is not news to me.
      if (event.data.text('by') != _core.myId && !_posts.containsKey(event.id)) {
        freshPosts += 1;
        notifyListeners();
      }
    } else if (event.topic == 'post' && _posts.containsKey(event.id)) {
      unawaited(loadPost(event.id));
    } else if (event.type == 'back') {
      unawaited(loadStories());
    }
  }

  // ----------------------------------------------------------------- lists --

  Paged<String> _list(String path, [Map<String, Object?> query = const <String, Object?>{}]) =>
      _lists.putIfAbsent('$path$query', () => Paged<String>(path, query));

  Paged<String> home(FeedFilter filter) => _list('/posts/', <String, Object?>{'filter': filter.name});

  Paged<String> by(String userId) => _list('/people/$userId/posts/');

  Paged<String> tagged(String tag) => _list('/tags/${Uri.encodeComponent(tag.replaceFirst('#', ''))}/');

  Paged<String> get savedList => _list('/posts/saved/');

  /// The posts of a list, without what I hid and the people I blocked.
  List<Post> postsIn(Paged<String> list) => <Post>[
    for (final String id in list.items)
      if (_posts[id] case final Post p when !_hidden.contains(id) && !isBlocked(p.authorId)) p,
  ];

  /// Reads a list from its start. Gives how many posts were not seen before.
  Future<int> load(Paged<String> list) async {
    int unseen = 0;
    await list.run(() async {
      final Json answer = await _core.get(list.path, list.query);
      final List<String> ids = _keep(answer);
      unseen = ids.where((String id) => !list.items.contains(id)).length;
      list.items
        ..clear()
        ..addAll(ids);
      list.next = answer.textOrNull('next');
      if (list.path == '/posts/') {
        freshPosts = 0;
      }
    }, notifyListeners);
    return unseen;
  }

  /// The next page, when the reader nears the end.
  Future<void> more(Paged<String> list) async {
    if (!list.hasMore || list.busyMore || list.busy) {
      return;
    }
    list.busyMore = true;
    notifyListeners();
    final Outcome<Json> r = await attempt(
      () => _core.get(list.path, <String, Object?>{...list.query, 'cursor': list.next}),
    );
    list.busyMore = false;
    if (r.ok) {
      list.items.addAll(_keep(r.value!).where((String id) => !list.items.contains(id)));
      list.next = r.value!.textOrNull('next');
    } else {
      _core.report(r.failure!);
    }
    notifyListeners();
  }

  List<String> _keep(Json answer) => <String>[
    for (final Json j in answer.objects('posts')) _put(postFromJson(j)).id,
  ];

  Post _put(Post p) => _posts[p.id] = p;

  /// Posts found by the search, so that opening and liking them works.
  List<Post> adopt(Json answer) => _keep(answer).map((String id) => _posts[id]!).toList();

  /// Posts that others wrote since the feed was read.
  int freshPosts = 0;

  Post? post(String id) => _posts[id];

  Future<Outcome<Post>> loadPost(String id) => attempt(() => _readPost(id));

  Future<Post> _readPost(String id) async {
    final Json answer = await _core.get('/posts/$id/');
    final Post p = _put(postFromJson(answer.object('post') ?? const <String, dynamic>{}));
    notifyListeners();
    return p;
  }

  final Load popularLoad = Load();
  List<String> _popular = const <String>[];

  /// The photos and clips people liked most this month.
  List<Post> get popular => _popular.map(post).nonNulls.toList();

  Future<void> loadPopular() => popularLoad.run(() async {
    final Json answer = await _core.get('/posts/popular/');
    _popular = <String>[for (final Json j in answer.objects('posts')) _put(postFromJson(j)).id];
  }, notifyListeners);

  // -------------------------------------------------------------- reacting --

  /// Changes something at once, tells the server, and takes the change back
  /// if the server refuses.
  Future<void> _quick(VoidCallback now, Future<void> Function() tell, VoidCallback back) async {
    now();
    notifyListeners();
    final Outcome<void> r = await attempt(tell);
    if (!r.ok) {
      back();
      notifyListeners();
      _core.report(r.failure!);
    }
  }

  Future<Json> _mark(String path, {required bool on}) => on ? _core.put(path) : _core.delete(path);

  void toggleLike(String postId) {
    final Post? p = post(postId);
    if (p == null) {
      return;
    }
    final bool on = !p.liked;
    void set({required bool liked}) {
      p
        ..liked = liked
        ..likes = math.max(0, p.likes + (liked ? 1 : -1));
    }

    unawaited(
      _quick(() => set(liked: on), () => _mark('/posts/$postId/like/', on: on), () => set(liked: !on)),
    );
  }

  /// Double tap: likes, and never takes a like back.
  void like(String postId) {
    if (!(post(postId)?.liked ?? true)) {
      toggleLike(postId);
    }
  }

  void toggleSave(String postId) {
    final Post? p = post(postId);
    if (p == null) {
      return;
    }
    final bool on = !p.saved;
    unawaited(
      _quick(() => p.saved = on, () async {
        await _mark('/posts/$postId/save/', on: on);
        savedList.reset(); // Read again the next time it is opened.
      }, () => p.saved = !on),
    );
  }

  void recordShare(String postId) {
    final Post? p = post(postId);
    if (p != null) {
      unawaited(_quick(() => p.shares += 1, () => _core.post('/posts/$postId/share/'), () => p.shares -= 1));
    }
  }

  void hide(String postId) => unawaited(
    _quick(
      () => _hidden.add(postId),
      () => _mark('/posts/$postId/hide/', on: true),
      () => _hidden.remove(postId),
    ),
  );

  void unhide(String postId) => unawaited(
    _quick(
      () => _hidden.remove(postId),
      () => _mark('/posts/$postId/hide/', on: false),
      () => _hidden.add(postId),
    ),
  );

  // --------------------------------------------------------------- writing --

  /// Publishes a post. A photo or a clip is sent first; [onProgress] follows it.
  Future<Outcome<Post>> publish({
    required PostKind kind,
    required String text,
    OutgoingFile? media,
    int mediaVariant = 0,
    List<String> pollOptions = const <String>[],
    int pollDays = 1,
    RecruitInfo? recruit,
    MatchResultInfo? result,
    void Function(double part)? onProgress,
  }) => attempt(() async {
    final String? mediaId = media == null ? null : await _core.upload(media, onProgress: onProgress);
    final Json answer = await _core.post('/posts/', <String, Object?>{
      'kind': kind.name,
      'text': text.trim(),
      'media_id': ?mediaId,
      'art': mediaVariant,
      if (kind == PostKind.poll) ...<String, Object>{'poll_options': pollOptions, 'poll_days': pollDays},
      if (recruit != null)
        'recruit': <String, Object>{
          'position': recruit.position.name,
          'spots': recruit.spots,
          'at': toServerTime(recruit.when),
          'venue_id': recruit.venueId,
          'price': recruit.pricePerPlayer,
        },
      if (result != null)
        'result': <String, Object?>{
          'team_a': result.teamA,
          'team_b': result.teamB,
          'score_a': result.scoreA,
          'score_b': result.scoreB,
          'mvp_id': result.mvpId,
          'venue_id': result.venueId,
        },
    });
    final Post p = _put(postFromJson(answer.object('post') ?? const <String, dynamic>{}));
    for (final Paged<String> list in <Paged<String>>[
      home(FeedFilter.all),
      home(FeedFilter.following),
      by(p.authorId),
    ]) {
      if (list.ready && !list.items.contains(p.id)) {
        list.items.insert(0, p.id);
      }
    }
    _core.directory.update(p.authorId, (UserProfile u) => u.copyWith(postsCount: u.postsCount + 1));
    notifyListeners();
    return p;
  });

  Future<Outcome<void>> editText(String postId, String text) => attempt(() async {
    final Json answer = await _core.patch('/posts/$postId/', <String, String>{'text': text.trim()});
    _put(postFromJson(answer.object('post') ?? const <String, dynamic>{}));
    notifyListeners();
  });

  Future<Outcome<void>> delete(String postId) => attempt(() async {
    await _core.delete('/posts/$postId/');
    final Post? gone = _posts.remove(postId);
    for (final Paged<String> list in _lists.values) {
      list.items.remove(postId);
    }
    if (gone != null) {
      _core.directory.update(
        gone.authorId,
        (UserProfile u) => u.copyWith(postsCount: math.max(0, u.postsCount - 1)),
      );
    }
    notifyListeners();
  });

  // ----------------------------------------------------------------- polls --

  /// One vote per person per poll, and it cannot be changed.
  void vote(String postId, String optionId) {
    final Post? p = post(postId);
    final PollOption? option = p?.options.where((PollOption o) => o.id == optionId).firstOrNull;
    if (p == null || option == null || !p.pollOpen || p.votedOption != null) {
      return;
    }
    unawaited(
      _quick(
        () {
          option.votes += 1;
          p.votedOption = optionId;
        },
        () async {
          final Json answer = await _core.post('/posts/$postId/vote/', <String, Object?>{
            'option_id': int.tryParse(optionId) ?? optionId,
          });
          _put(postFromJson(answer.object('post') ?? const <String, dynamic>{}));
          notifyListeners();
        },
        () {
          option.votes -= 1;
          p.votedOption = null;
        },
      ),
    );
  }

  // ------------------------------------------------------ "player wanted" --

  /// Asks to join, or takes the request back.
  Future<Outcome<void>> toggleJoin(String postId) => attempt(() async {
    final Post? p = post(postId);
    final bool asked = p?.recruit?.mine == JoinState.pending || p?.recruit?.mine == JoinState.accepted;
    final Json answer = await _mark('/posts/$postId/join/', on: !asked);
    final Json? fresh = answer.object('post');
    if (fresh != null) {
      _put(postFromJson(fresh));
    } else {
      await _readPost(postId);
    }
    notifyListeners();
  });

  // -------------------------------------------------------------- comments --

  Discussion discussion(String postId) => _discussions.putIfAbsent(postId, Discussion.new);

  Future<void> loadComments(String postId) => discussion(postId).run(() async {
    final Json answer = await _core.get('/posts/$postId/comments/');
    discussion(postId).comments = answer.objects('comments').map(commentFromJson).toList();
  }, notifyListeners);

  /// Top-level comments, the most liked first, then the oldest.
  List<Comment> topLevel(String postId) =>
      discussion(postId).comments.where((Comment c) => c.parentId == null).toList()
        ..sort((Comment a, Comment b) {
          final int byLikes = b.likes.compareTo(a.likes);
          return byLikes != 0 ? byLikes : a.createdAt.compareTo(b.createdAt);
        });

  List<Comment> repliesOf(Comment c) =>
      discussion(c.postId).comments.where((Comment r) => r.parentId == c.id).toList();

  Comment? comment(String postId, String id) =>
      discussion(postId).comments.where((Comment c) => c.id == id).firstOrNull;

  Future<Outcome<Comment>> addComment(String postId, String text, {String? parentId}) => attempt(() async {
    final Json answer = await _core.post('/posts/$postId/comments/', <String, Object?>{
      'text': text.trim(),
      'parent_id': ?parentId,
    });
    final Comment c = commentFromJson(answer.object('comment') ?? const <String, dynamic>{});
    discussion(postId).comments.add(c);
    post(postId)?.comments += 1;
    notifyListeners();
    return c;
  });

  void toggleCommentLike(Comment c) {
    final bool on = !c.liked;
    void set({required bool liked}) {
      c
        ..liked = liked
        ..likes = math.max(0, c.likes + (liked ? 1 : -1));
    }

    unawaited(
      _quick(() => set(liked: on), () => _mark('/comments/${c.id}/like/', on: on), () => set(liked: !on)),
    );
  }

  Future<Outcome<void>> deleteComment(Comment c) => attempt(() async {
    await _core.delete('/comments/${c.id}/');
    final Discussion d = discussion(c.postId);
    final int before = d.comments.length;
    d.comments.removeWhere((Comment x) => x.id == c.id || x.parentId == c.id);
    final Post? p = post(c.postId);
    if (p != null) {
      p.comments = math.max(0, p.comments - (before - d.comments.length));
    }
    notifyListeners();
  });

  // ---------------------------------------------------------------- people --

  FollowState followState(String userId) => _core.directory.user(userId).follow;

  bool isFollowing(String userId) => followState(userId) == FollowState.accepted;

  /// Follows, or stops. A private account answers first.
  void toggleFollow(String userId) {
    final UserProfile? before = _core.directory.find(userId);
    if (before == null || userId == _core.myId || _core.myId.isEmpty) {
      return;
    }
    final bool on = before.follow == FollowState.none;
    void show(FollowState state) =>
        _core.directory.update(userId, (UserProfile u) => u.copyWith(follow: state));
    unawaited(
      _quick(
        () => show(!on ? FollowState.none : (before.isPrivate ? FollowState.pending : FollowState.accepted)),
        () => _mark('/people/$userId/follow/', on: on),
        () => show(before.follow),
      ).then((_) => home(FeedFilter.following).reset()),
    );
  }

  PeopleList followersOf(String userId) => _people.putIfAbsent('/people/$userId/followers/', PeopleList.new);

  PeopleList followingOf(String userId) => _people.putIfAbsent('/people/$userId/following/', PeopleList.new);

  Future<void> loadPeople(String userId, {required bool followers}) {
    final PeopleList list = followers ? followersOf(userId) : followingOf(userId);
    return list.run(() async {
      final Json answer = await _core.get('/people/$userId/${followers ? 'followers' : 'following'}/');
      list.ids = answer.texts('ids');
    }, notifyListeners);
  }

  /// Someone's profile, read again: their numbers and how we stand.
  Future<Outcome<String>> loadPerson(String userId) =>
      attempt(() async => (await _core.get('/people/$userId/')).text('id'));

  Future<Outcome<String>> findPerson(String username) async {
    final String name = username.replaceFirst('@', '');
    return attempt(() async => (await _core.get('/people/@${Uri.encodeComponent(name)}/')).text('id'));
  }

  Set<String> blockedIds = const <String>{};

  bool isBlocked(String userId) => blockedIds.contains(userId);

  Future<void> loadBlocked() async {
    final Outcome<Json> r = await attempt(() => _core.get('/me/people/'));
    if (r.ok) {
      blockedIds = r.value!.texts('blocked').toSet();
      notifyListeners();
    }
  }

  void block(String userId) => _setBlocked(userId, on: true);

  void unblock(String userId) => _setBlocked(userId, on: false);

  void _setBlocked(String userId, {required bool on}) {
    final Set<String> before = blockedIds;
    unawaited(
      _quick(
        () => blockedIds = on ? <String>{...before, userId} : (<String>{...before}..remove(userId)),
        () async {
          await _mark('/people/$userId/block/', on: on);
          _core.directory.update(
            userId,
            (UserProfile u) => u.copyWith(blocked: on, follow: on ? FollowState.none : u.follow),
          );
        },
        () => blockedIds = before,
      ),
    );
  }

  /// Players worth following, from the server.
  List<String> suggestedIds = const <String>[];

  Future<void> loadSuggested() async {
    final Outcome<Json> r = await attempt(() => _core.get('/people/suggested/'));
    if (r.ok) {
      suggestedIds = r.value!.texts('ids');
      notifyListeners();
    }
  }

  List<UserProfile> suggestedPlayers({int limit = 10}) => suggestedIds
      .map(_core.directory.find)
      .nonNulls
      .where((UserProfile u) => u.follow == FollowState.none && !isBlocked(u.id))
      .take(limit)
      .toList();

  /// Someone asked to follow my private account; the answer comes from the
  /// notification.
  Future<Outcome<void>> answerFollow(String requestId, {required bool accept}) =>
      attempt(() => _core.post('/follow-requests/$requestId/', <String, bool>{'accept': accept}));

  /// Someone asked to join a match I am looking for players for.
  Future<Outcome<void>> answerRecruit(String requestId, {required bool accept}) =>
      attempt(() => _core.post('/recruit-requests/$requestId/', <String, bool>{'accept': accept}));

  // -------------------------------------------------------------- hashtags --

  List<TrendingTag> _tags = const <TrendingTag>[];

  List<TrendingTag> trending({int limit = 8}) => _tags.take(limit).toList();

  Future<void> loadTrending() async {
    final Outcome<Json> r = await attempt(() => _core.get('/tags/'));
    if (r.ok) {
      _tags = tagsFromJson(r.value!);
      notifyListeners();
    }
  }

  static List<TrendingTag> tagsFromJson(Json j) => <TrendingTag>[
    for (final Json t in j.objects('tags')) TrendingTag(t.text('tag'), t.whole('posts')),
  ];

  // --------------------------------------------------------------- stories --

  static const Duration storyLife = Duration(hours: 24);

  final Load storiesLoad = Load();
  List<StoryGroup> _stories = <StoryGroup>[];

  Future<void> loadStories() => storiesLoad.run(() async {
    final Json answer = await _core.get('/stories/');
    _stories = answer.objects('groups').map(storyGroupFromJson).toList();
  }, notifyListeners);

  StoryGroup? storyOf(String userId) =>
      storyGroups.where((StoryGroup g) => g.userId == userId && userId.isNotEmpty).firstOrNull;

  StoryGroup? get myStory => storyOf(_core.myId);

  bool hasSeen(String userId) => storyOf(userId)?.seen ?? true;

  /// Mine first, then the ones I have not watched, then the rest: the server
  /// sorts them. Stories older than a day are gone.
  List<StoryGroup> get storyGroups =>
      _stories.where((StoryGroup g) => !isBlocked(g.userId) && liveItems(g).isNotEmpty).toList();

  List<StoryItem> liveItems(StoryGroup g) {
    final DateTime cutoff = clockNow().subtract(storyLife);
    return g.items.where((StoryItem i) => i.at.isAfter(cutoff)).toList();
  }

  void markSeen(String userId) {
    final StoryGroup? g = storyOf(userId);
    if (g != null && !g.seen && _core.myId.isNotEmpty) {
      unawaited(
        _quick(() => g.seen = true, () => _core.put('/stories/of/$userId/seen/'), () => g.seen = false),
      );
    }
  }

  Future<Outcome<void>> addStory({
    required StoryKind kind,
    String caption = '',
    int variant = 0,
    String scoreLine = '',
    OutgoingFile? photo,
    void Function(double part)? onProgress,
  }) => attempt(() async {
    final String? mediaId = photo == null ? null : await _core.upload(photo, onProgress: onProgress);
    await _core.post('/stories/', <String, Object?>{
      'kind': kind.name,
      'caption': caption.trim(),
      'art': variant,
      'score_line': scoreLine,
      'media_id': ?mediaId,
    });
    await loadStories();
  });

  Future<Outcome<void>> deleteStory(String itemId) => attempt(() async {
    await _core.delete('/stories/$itemId/');
    for (final StoryGroup g in _stories) {
      g.items.removeWhere((StoryItem i) => i.id == itemId);
    }
    notifyListeners();
  });
}
