import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/chat_models.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/social_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/home/post_widgets.dart' show directionOfText;
import 'package:ajdabiya_play/shared/match_feedback.dart';
import 'package:ajdabiya_play/shared/venue_text.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/shared/widgets/media_view.dart';
import 'package:ajdabiya_play/shared/widgets/pitch_art.dart';

/// The width of the cards a chat carries (pitch, match, post).
const double kChatCardWidth = 264;

/// A bordered card inside a chat, tappable when it leads somewhere.
class ChatCardFrame extends StatelessWidget {
  const ChatCardFrame({super.key, required this.child, this.onTap, this.label});

  final Widget child;
  final VoidCallback? onTap;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final Widget card = Container(
      width: kChatCardWidth,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: UiRadius.rXl,
        border: Border.all(color: p.border),
      ),
      child: child,
    );
    if (onTap == null) {
      return card;
    }
    return UiPressable(
      onTap: onTap,
      semanticLabel: label,
      builder: (BuildContext context, Set<WidgetState> s) => card,
    );
  }
}

/// What it carried was deleted, or is not for this person.
class _GoneCard extends StatelessWidget {
  const _GoneCard(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => ChatCardFrame(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Text(text, style: context.tMuted),
    ),
  );
}

class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton();

  @override
  Widget build(BuildContext context) => const ChatCardFrame(
    child: Padding(
      padding: EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          UiSkeleton(width: 130),
          SizedBox(height: 10),
          UiSkeleton(width: 190, height: 11),
          SizedBox(height: 8),
          UiSkeleton(width: 160, height: 11),
        ],
      ),
    ),
  );
}

/// A pitch somebody shared: its picture, its name, where it is.
class LocationCard extends StatelessWidget {
  const LocationCard({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final Venue? venue = app.directory.venue(message.refId ?? '');
    final String name = venue == null ? message.text : context.bi(venue.name);
    return ChatCardFrame(
      label: name,
      onTap: venue == null ? null : () => openVenue(context, venue.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                if (venue?.photos.isEmpty ?? true)
                  const PitchArt(style: PitchStyle.night)
                else
                  PitchPicture(venue),
                const Center(
                  child: Icon(
                    Icons.location_on_rounded,
                    size: 38,
                    color: Color(0xFFFFFFFF),
                    shadows: <Shadow>[Shadow(blurRadius: 8, color: Color(0x99000000))],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(name, style: context.tLabel, maxLines: 2, overflow: TextOverflow.ellipsis),
                if (venue != null) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(venuePlace(context, venue), style: context.tMutedSm),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Icon(Icons.open_in_new_rounded, size: 14, color: p.primaryInk),
                      const SizedBox(width: 4),
                      Text(
                        context.t('فتح صفحة الملعب', 'Open pitch page'),
                        style: context.tMutedSm.copyWith(color: p.primaryInk, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// An invitation to a match, with a way to join it right here.
class MatchInviteCard extends StatelessWidget {
  const MatchInviteCard({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final String id = message.refId ?? '';
    return RemoteItem<MatchGame>(
      on: <Listenable>[app.matches, app.directory],
      find: () => app.matches.byId(id),
      load: () => app.matches.loadMatch(id),
      skeleton: const _CardSkeleton(),
      gone: (BuildContext context) =>
          _GoneCard(context.t('هذه المباراة لم تعد متاحة.', 'This match is no longer available.')),
      builder: (BuildContext context, MatchGame m) {
        final UiPalette p = context.ui;
        final Venue? venue = app.directory.venue(m.venueId);
        final bool over = app.matches.isOver(m);
        final bool inside = app.matches.isIn(m);
        final bool canJoin = !inside && !over && !m.full;
        final String venueName = venue == null ? '' : context.bi(venue.name);
        return ChatCardFrame(
          label: venueName,
          onTap: () => openMatch(context, m.id),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const UiIconBox(Icons.sports_soccer_rounded, size: 40),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(context.t('دعوة إلى مباراة', 'Match invite'), style: context.tMutedSm),
                          Text(
                            venueName,
                            style: context.tLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _Fact(icon: Icons.schedule_rounded, text: context.fmtWhen(m.start)),
                const SizedBox(height: 6),
                _Fact(
                  icon: Icons.groups_rounded,
                  text: context.t(
                    '${m.playerIds.length} من ${m.playersNeeded} لاعباً',
                    '${m.playerIds.length} of ${m.playersNeeded} players',
                  ),
                ),
                const SizedBox(height: 6),
                _Fact(
                  icon: Icons.payments_outlined,
                  text: m.costPerPlayer == 0
                      ? context.t('مجاناً', 'Free')
                      : context.t(
                          '${context.fmtMoney(m.costPerPlayer)} للاعب',
                          '${context.fmtMoney(m.costPerPlayer)} per player',
                        ),
                ),
                const SizedBox(height: 12),
                if (canJoin)
                  UiButton(
                    label: context.t('انضم إلى المباراة', 'Join match'),
                    variant: UiButtonVariant.gradient,
                    size: UiButtonSize.sm,
                    expand: true,
                    onPressed: () => joinMatch(context, m.id),
                  )
                else
                  UiBadge(
                    inside
                        ? context.t('أنت منضم', 'You are in')
                        : over
                        ? context.t('انتهت', 'Over')
                        : context.t('مكتملة', 'Full'),
                    variant: inside ? UiBadgeVariant.success : UiBadgeVariant.secondary,
                    icon: inside ? Icons.check_rounded : null,
                  ),
                const SizedBox(height: 2),
                Text(
                  context.t('اضغط لعرض التفاصيل', 'Tap for details'),
                  style: context.tMutedSm.copyWith(color: p.mutedForeground),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 16, color: context.ui.mutedForeground),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: context.tBody, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }
}

/// A post sent in a chat: who wrote it, how it starts, its picture.
class SharedPostCard extends StatelessWidget {
  const SharedPostCard({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final String id = message.refId ?? '';
    return RemoteItem<Post>(
      on: <Listenable>[app.social, app.directory],
      find: () => app.social.post(id),
      load: () => app.social.loadPost(id),
      skeleton: const _CardSkeleton(),
      gone: (BuildContext context) =>
          _GoneCard(context.t('هذا المنشور لم يعد متاحاً.', 'This post is no longer available.')),
      builder: (BuildContext context, Post post) {
        final UserProfile author = app.directory.user(post.authorId);
        final String text = post.text.trim();
        return ChatCardFrame(
          label: context.t('منشور', 'Post'),
          onTap: () => openPost(context, post.id),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                child: Row(
                  children: <Widget>[
                    UiAvatar(
                      name: author.displayName(arabic: context.isArabic),
                      photo: author.photo,
                      seed: author.id,
                      size: 28,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        author.displayName(arabic: context.isArabic),
                        style: context.tLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Icon(Icons.article_outlined, size: 16, color: context.ui.mutedForeground),
                  ],
                ),
              ),
              if (post.hasMedia)
                AspectRatio(
                  aspectRatio: 16 / 10,
                  child: MediaPicture(file: post.media, art: post.mediaVariant, small: true),
                ),
              if (text.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Text(
                    text,
                    style: context.tBody,
                    textDirection: directionOfText(text),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                )
              else
                const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }
}

/// "You joined the match": a small centred line, not a bubble.
class SystemLine extends StatelessWidget {
  const SystemLine({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final String text = context.isArabic || message.textEn.isEmpty ? message.text : message.textEn;
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: p.muted, borderRadius: BorderRadius.circular(99)),
        child: Text(text, style: context.tMutedSm, textAlign: TextAlign.center),
      ),
    );
  }
}
