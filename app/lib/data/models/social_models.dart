import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/data/models/media_file.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';

enum PostKind { text, image, recruit, result, poll, highlight }

class PollOption {
  PollOption({required this.id, required this.text, this.votes = 0});

  final String id;
  final String text;
  int votes;
}

/// Where my request to a "player wanted" post stands.
enum JoinState { none, pending, accepted, declined }

/// "Player wanted": the post that fills a squad.
class RecruitInfo {
  RecruitInfo({
    required this.position,
    required this.spots,
    required this.when,
    required this.venueId,
    required this.pricePerPlayer,
    this.joined = 0,
    this.mine = JoinState.none,
  });

  final PlayPosition position;
  final int spots;
  final DateTime when;
  final String venueId;
  final int pricePerPlayer;
  int joined;
  JoinState mine;

  int get left => spots - joined;
}

class MatchResultInfo {
  const MatchResultInfo({
    required this.teamA,
    required this.teamB,
    required this.scoreA,
    required this.scoreB,
    this.mvpId,
    this.venueId,
  });

  final String teamA;
  final String teamB;
  final int scoreA;
  final int scoreB;
  final String? mvpId;
  final String? venueId;
}

final RegExp _hashtag = RegExp(r'#[\p{L}\p{N}_]+', unicode: true);
final RegExp _mention = RegExp(r'@[A-Za-z0-9_.]+');

List<String> hashtagsIn(String text) => _hashtag.allMatches(text).map((Match m) => m.group(0)!).toList();

List<String> mentionsIn(String text) => _mention.allMatches(text).map((Match m) => m.group(0)!).toList();

class Post {
  Post({
    required this.id,
    required this.authorId,
    required this.kind,
    required this.text,
    required this.createdAt,
    this.likes = 0,
    this.comments = 0,
    this.shares = 0,
    this.liked = false,
    this.saved = false,
    this.edited = false,
    this.media,
    this.mediaVariant = 0,
    this.options = const <PollOption>[],
    this.pollEndsAt,
    this.votedOption,
    this.recruit,
    this.result,
  });

  final String id;
  final String authorId;
  final PostKind kind;
  String text;
  final DateTime createdAt;
  int likes;
  int comments;
  int shares;

  /// What the signed-in person did with it.
  bool liked;
  bool saved;
  bool edited;

  /// The photo or clip. A picture post without one shows [mediaVariant].
  final MediaFile? media;

  /// Which drawn picture stands in for a photo.
  final int mediaVariant;

  final List<PollOption> options;
  final DateTime? pollEndsAt;

  /// The option I voted for.
  String? votedOption;

  final RecruitInfo? recruit;
  final MatchResultInfo? result;

  bool get pollOpen => pollEndsAt?.isAfter(clockNow()) ?? false;

  int get pollVotes => options.fold<int>(0, (int sum, PollOption o) => sum + o.votes);

  bool get hasMedia => kind == PostKind.image || kind == PostKind.highlight;
}

class Comment {
  Comment({
    required this.id,
    required this.postId,
    required this.authorId,
    required this.text,
    required this.createdAt,
    this.parentId,
    this.likes = 0,
    this.liked = false,
  });

  final String id;
  final String postId;
  final String authorId;
  final String text;
  final DateTime createdAt;

  /// Set on a reply: the comment it answers.
  final String? parentId;
  int likes;
  bool liked;
}

enum StoryKind { pitch, gradient, score, photo }

class StoryItem {
  const StoryItem({
    required this.id,
    required this.kind,
    required this.at,
    this.caption,
    this.variant = 0,
    this.scoreLine,
    this.media,
    this.viewers,
  });

  final String id;
  final StoryKind kind;
  final DateTime at;
  final String? caption;
  final int variant;

  /// For [StoryKind.score]: "نسور أجدابيا 3 – 2 فرسان الخليج".
  final String? scoreLine;

  /// For [StoryKind.photo].
  final MediaFile? media;

  /// How many people watched it. Only on your own stories.
  final int? viewers;
}

class StoryGroup {
  StoryGroup({required this.userId, required this.items, this.live = false, this.seen = false});

  final String userId;
  final List<StoryItem> items;

  /// In a match right now.
  final bool live;
  bool seen;
}
