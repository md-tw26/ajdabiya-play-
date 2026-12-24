import 'package:ajdabiya_play/core/net/json.dart';
import 'package:ajdabiya_play/data/json/people_json.dart';
import 'package:ajdabiya_play/data/models/social_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';

Post postFromJson(Json j) {
  final Json? poll = j.object('poll');
  final Json? recruit = j.object('recruit');
  final Json? result = j.object('result');
  return Post(
    id: j.text('id'),
    authorId: j.text('author_id'),
    kind: j.named('kind', PostKind.values, PostKind.text),
    text: j.text('text'),
    createdAt: j.time('at'),
    likes: j.whole('likes'),
    comments: j.whole('comments'),
    shares: j.whole('shares'),
    liked: j.flag('liked'),
    saved: j.flag('saved'),
    edited: j.flag('edited'),
    media: mediaFromJson(j.object('media')),
    mediaVariant: j.whole('art'),
    options: <PollOption>[
      if (poll != null)
        for (final Json o in poll.objects('options'))
          PollOption(id: o.text('id'), text: o.text('text'), votes: o.whole('votes')),
    ],
    pollEndsAt: poll?.timeOrNull('ends_at'),
    votedOption: poll?.textOrNull('voted'),
    recruit: recruit == null
        ? null
        : RecruitInfo(
            position: recruit.named('position', PlayPosition.values, PlayPosition.gk),
            spots: recruit.whole('spots'),
            when: recruit.time('at'),
            venueId: recruit.text('venue_id'),
            pricePerPlayer: recruit.whole('price'),
            joined: recruit.whole('joined'),
            mine: recruit.named('asked', JoinState.values, JoinState.none),
          ),
    result: result == null
        ? null
        : MatchResultInfo(
            teamA: result.text('team_a'),
            teamB: result.text('team_b'),
            scoreA: result.whole('score_a'),
            scoreB: result.whole('score_b'),
            mvpId: result.textOrNull('mvp_id'),
            venueId: result.textOrNull('venue_id'),
          ),
  );
}

Comment commentFromJson(Json j) => Comment(
  id: j.text('id'),
  postId: j.text('post_id'),
  authorId: j.text('author_id'),
  text: j.text('text'),
  createdAt: j.time('at'),
  parentId: j.textOrNull('parent_id'),
  likes: j.whole('likes'),
  liked: j.flag('liked'),
);

StoryGroup storyGroupFromJson(Json j) => StoryGroup(
  userId: j.text('user_id'),
  live: j.flag('live'),
  seen: j.flag('seen'),
  items: <StoryItem>[for (final Json s in j.objects('items')) storyFromJson(s)],
);

StoryItem storyFromJson(Json j) => StoryItem(
  id: j.text('id'),
  kind: j.named('kind', StoryKind.values, StoryKind.gradient),
  at: j.time('at'),
  caption: j.textOrNull('caption'),
  variant: j.whole('art'),
  scoreLine: j.textOrNull('score_line'),
  media: mediaFromJson(j.object('media')),
  viewers: j.wholeOrNull('viewers'),
);
