"""The posts, stories and conversations of the invented town."""

from datetime import timedelta

from chat.models import Message, MessageKind, Participant, Reaction, Thread, ThreadKind
from chat.people import pair_key
from core.ids import uuid7
from core.text import hashtags, normalize
from social.models import (
    Answer,
    Comment,
    CommentLike,
    PollOption,
    PollVote,
    Post,
    PostKind,
    PostLike,
    PostResult,
    PostSave,
    PostShare,
    PostTag,
    Recruit,
    RecruitRequest,
    Story,
)

ME = "u_me"


def add_posts(b) -> None:
    most = max(p["likes"] for p in b.data["posts"])
    posts: dict[str, Post] = {}
    for row in b.data["posts"]:
        at = b.ago(row["ago"])
        author = b.users[row["author"]]
        poll = row.get("poll")
        post = Post.objects.create(
            id=uuid7(at),
            created_at=at,
            author=author,
            kind=row["kind"],
            text=row["text"],
            art=row["art"],
            poll_ends_at=b.now + timedelta(hours=poll["left"]) if poll else None,
        )
        posts[row["id"]] = post
        PostTag.objects.bulk_create(
            [PostTag(post=post, tag=t, key=normalize(t), created_at=at) for t in hashtags(post.text)],
            ignore_conflicts=True,
        )
        fans = b.some(3 + round(22 * row["likes"] / most), but=[author, b.users[ME]])
        PostLike.objects.bulk_create([PostLike(post=post, user=u) for u in fans])
        PostShare.objects.bulk_create(
            [PostShare(post=post, user=u) for u in b.some(min(8, row["shares"] // 4))]
        )
        if poll:
            _poll(b, post, poll["options"])
        if card := row.get("recruit"):
            _recruit(b, post, card)
        if post.kind == PostKind.RESULT:
            a, c, score_a, score_b, mvp, venue = row["result"]
            PostResult.objects.create(
                post=post,
                team_a=b.teams[a].name_ar if a in b.teams else a,
                team_b=b.teams[c].name_ar if c in b.teams else c,
                score_a=score_a,
                score_b=score_b,
                mvp=b.users.get(mvp),
                venue=b.venues.get(venue),
            )
    for name in ("p03", "p08"):
        PostLike.objects.create(post=posts[name], user=b.users[ME])
    PostSave.objects.create(post=posts["p05"], user=b.users[ME])
    _comments(b, posts)


def _poll(b, post: Post, options: list) -> None:
    rows = [PollOption.objects.create(post=post, position=i, text=t) for i, (t, _) in enumerate(options)]
    weights = [votes for _, votes in options]
    PollVote.objects.bulk_create(
        [
            PollVote(post=post, option=b.dice.choices(rows, weights)[0], user=u)
            for u in b.some(22, but=[b.users[ME]])
        ]
    )


def _recruit(b, post: Post, card: dict) -> None:
    recruit = Recruit.objects.create(
        post=post,
        position=card["position"],
        spots=card["spots"],
        at=b.at(card["at"]),
        venue=b.venues[card["venue"]],
        price=card["price"],
    )
    for user in b.some(card["joined"], but=[post.author, b.users[ME]]):
        RecruitRequest.objects.create(recruit=recruit, user=user, state=Answer.ACCEPTED)


def _comments(b, posts: dict) -> None:
    made: dict[str, Comment] = {}
    for row in sorted(b.data["comments"], key=lambda r: (r["parent"] is not None, -r["ago"])):
        at = b.ago(row["ago"])
        comment = Comment.objects.create(
            id=uuid7(at),
            created_at=at,
            post=posts[row["post"]],
            author=b.users[row["author"]],
            parent=made.get(row["parent"]),
            text=row["text"],
        )
        made[row["id"]] = comment
        fans = b.some(min(12, row["likes"]), but=[comment.author, b.users[ME]])
        CommentLike.objects.bulk_create([CommentLike(comment=comment, user=u) for u in fans])


def add_stories(b) -> None:
    for group in b.data["stories"]:
        for item in group["items"]:
            at = b.ago(min(item["ago"], 23 * 60))
            Story.objects.create(
                id=uuid7(at),
                created_at=at,
                author=b.users[group["user"]],
                kind=item["kind"],
                caption=item["caption"] or "",
                art=item["art"],
                score_line=item["score"] or "",
            )


def add_conversations(b) -> None:
    for row in b.data["threads"]:
        people = [b.users[name] for name in row["people"]]
        me = b.users[ME]
        link: dict = {"kind": row["kind"]}
        if row["kind"] == ThreadKind.TEAM:
            team = b.teams[row["ref"]]
            link.update(team=team, title_ar=team.name_ar, title_en=team.name_en)
        elif row["kind"] == ThreadKind.MATCH:
            match = b.matches[row["ref"]]
            link.update(match=match, title_ar="مباراة ملعب الواحة", title_en="Match at Al-Waha")
        elif row["kind"] == ThreadKind.SYSTEM:
            link.update(pair=f"support:{me.id}", title_ar="فريق أجدابيا بلاي", title_en="AjdabiyaPlay Team")
        else:
            link.update(pair=pair_key(people[0].id, people[1].id))
        thread = Thread.objects.create(id=uuid7(b.ago(row["messages"][0]["ago"] + 5)), **link)
        messages = _messages(b, thread, row["messages"])
        last = messages[-1]
        thread.last_message = last
        thread.save(update_fields=["last_message"])
        unread = row["unread"]
        seen = messages[-1 - unread] if unread < len(messages) else None
        for person in people:
            mine = person == me
            up_to = (seen and seen.id) if mine else last.id
            Participant.objects.create(
                thread=thread,
                user=person,
                read_to=up_to,
                delivered_to=last.id,
                pinned=mine and row["pinned"],
                request=mine and row["request"],
            )
    _other_teams_talk(b)


def _messages(b, thread: Thread, lines: list) -> list[Message]:
    made: dict[str, Message] = {}
    for i, line in enumerate(lines):
        at = b.ago(line["ago"]) + timedelta(seconds=i)
        ref = line["ref"]
        kind = line["kind"]
        if kind == MessageKind.IMAGE:  # there is no photo to show, so say it in words
            kind = MessageKind.TEXT
        message = Message.objects.create(
            id=uuid7(at),
            thread=thread,
            sender=b.users[line["from"]],
            kind=kind,
            text=line["text"],
            reply_to=made.get(line["reply"]),
            ref=str(b.venues[ref].id) if ref in b.venues else "",
            created_at=at,
        )
        made[line["id"]] = message
        for emoji, names in (line["reactions"] or {}).items():
            Reaction.objects.bulk_create(
                [Reaction(message=message, user=b.users[n], emoji=emoji) for n in names]
            )
    return list(made.values())


def _other_teams_talk(b) -> None:
    """Every team has its chat, also the ones the demo account is not in."""
    for team in b.teams.values():
        thread, made = Thread.objects.get_or_create(
            team=team, defaults={"kind": ThreadKind.TEAM, "title_ar": team.name_ar, "title_en": team.name_en}
        )
        if not made:
            continue
        captain = team.members.get(role="captain").user
        hello = Message.objects.create(thread=thread, sender=captain, text="أهلاً بكم في محادثة الفريق ⚽")
        thread.last_message = hello
        thread.save(update_fields=["last_message"])
        for member in team.members.all():
            Participant.objects.create(
                thread=thread, user=member.user, read_to=hello.id, delivered_to=hello.id
            )
