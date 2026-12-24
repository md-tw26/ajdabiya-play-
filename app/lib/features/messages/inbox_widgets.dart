import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/data/models/chat_models.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/shared/widgets/brand_mark.dart';
import 'package:ajdabiya_play/shared/widgets/team_crest.dart';

/// The round picture of a conversation: the person, the team crest, the
/// ball for a match, the logo for the AjdabiyaPlay team.
class ThreadAvatar extends StatelessWidget {
  const ThreadAvatar({super.key, required this.thread, this.size = 52});

  final ChatThread thread;
  final double size;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    switch (thread.kind) {
      case ChatKind.system:
        return BrandMark(size: size);
      case ChatKind.team:
        final Team? team = app.teams.byId(thread.refId);
        if (team != null) {
          return TeamCrest(
            initial: team.shortName.isEmpty ? '?' : String.fromCharCode(team.shortName.runes.first),
            color: Color(team.colorValue),
            photo: team.crest?.thumb,
            size: size,
          );
        }
        return UiIconBox(Icons.groups_rounded, size: size);
      case ChatKind.match:
        return UiIconBox(Icons.sports_soccer_rounded, size: size);
      case ChatKind.direct:
        final String? other = app.chat.otherId(thread);
        final UserProfile user = app.directory.user(other ?? '');
        return UiAvatar(
          name: user.displayName(arabic: context.isArabic),
          photo: user.photo,
          seed: user.id,
          size: size,
          online: other != null && app.chat.isOnline(other),
        );
    }
  }
}

/// "9:41 PM" today, "Yesterday" or a weekday or a date after that.
String threadTime(BuildContext context, DateTime at) {
  final DateTime now = clockNow();
  final bool today = at.year == now.year && at.month == now.month && at.day == now.day;
  return today ? context.fmtClock(at) : context.fmtDay(at);
}

/// What a message looks like in one line: its text, or what it carries.
String messageSummary(BuildContext context, ChatMessage m) {
  if (m.deleted) {
    return context.t('تم حذف الرسالة', 'Message deleted');
  }
  return switch (m.kind) {
    MessageKind.text => m.text,
    MessageKind.image => context.t('📷 صورة', '📷 Photo'),
    MessageKind.location => context.t('📍 موقع ملعب', '📍 Pitch location'),
    MessageKind.matchInvite => context.t('⚽ دعوة لمباراة', '⚽ Match invite'),
    MessageKind.post => context.t('📝 منشور مُشارَك', '📝 Shared post'),
    MessageKind.system => context.isArabic || m.textEn.isEmpty ? m.text : m.textEn,
  };
}

/// The grey line under a conversation's name.
String threadPreview(BuildContext context, AppState app, ChatThread t) {
  final ChatMessage? m = t.last;
  if (m == null) {
    return '';
  }
  final String body = messageSummary(context, m);
  if (m.kind == MessageKind.system) {
    return body;
  }
  if (m.senderId == app.auth.myId) {
    return context.t('أنت: $body', 'You: $body');
  }
  final bool group = t.kind == ChatKind.team || t.kind == ChatKind.match;
  if (group) {
    final String full = app.directory.user(m.senderId).displayName(arabic: context.isArabic);
    final int space = full.indexOf(' ');
    final String first = space <= 0 ? full : full.substring(0, space);
    return '$first: $body';
  }
  return body;
}

/// The unread count in a small pill.
class UnreadBadge extends StatelessWidget {
  const UnreadBadge({super.key, required this.count, this.muted = false});

  final int count;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.appColors;
    final UiPalette p = context.ui;
    return Container(
      constraints: const BoxConstraints(minWidth: 22),
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: muted ? p.muted : c.badge, borderRadius: BorderRadius.circular(99)),
      child: Text(
        count > 99 ? '99+' : '$count',
        style: TextStyle(
          color: muted ? p.mutedForeground : c.onBadge,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// One conversation in the inbox.
class ThreadTile extends StatelessWidget {
  const ThreadTile({
    super.key,
    required this.thread,
    required this.onTap,
    required this.onMore,
    this.selected = false,
  });

  final ChatThread thread;
  final VoidCallback onTap;

  /// Long press, or the "more" button on wide screens.
  final VoidCallback onMore;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final String title = app.chat.titleOf(thread, arabic: context.isArabic);
    final bool unread = thread.unread > 0;
    final ChatMessage? last = thread.last;
    final bool typing = thread.typing;
    final String preview = typing ? context.t('يكتب الآن…', 'typing…') : threadPreview(context, app, thread);
    // Right click opens the same menu as a long press, for mouse users on a
    // window too narrow to show the "more" button.
    return GestureDetector(
      onSecondaryTap: onMore,
      child: UiPressable(
        onTap: onTap,
        onLongPress: onMore,
        selected: selected,
        semanticLabel: title,
        builder: (BuildContext context, Set<WidgetState> s) => Container(
          color: selected
              ? p.accent
              : (s.contains(WidgetState.hovered) || s.contains(WidgetState.pressed)
                    ? p.accent.withValues(alpha: 0.6)
                    : null),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: <Widget>[
              ThreadAvatar(thread: thread),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            title,
                            style: context.tLabel.copyWith(
                              fontWeight: unread ? FontWeight.w800 : FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (thread.pinned) ...<Widget>[
                          const SizedBox(width: 6),
                          Icon(Icons.push_pin_rounded, size: 14, color: p.mutedForeground),
                        ],
                        if (thread.muted) ...<Widget>[
                          const SizedBox(width: 4),
                          Icon(Icons.notifications_off_rounded, size: 14, color: p.mutedForeground),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      preview,
                      style: context.tMutedSm.copyWith(
                        color: typing ? p.primaryInk : (unread ? p.foreground : p.mutedForeground),
                        fontWeight: unread || typing ? FontWeight.w600 : FontWeight.w400,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  if (last != null)
                    Text(
                      threadTime(context, last.at),
                      style: context.tMutedSm.copyWith(
                        color: unread ? p.primaryInk : p.mutedForeground,
                        fontWeight: unread ? FontWeight.w700 : FontWeight.w400,
                      ),
                    ),
                  const SizedBox(height: 6),
                  if (unread)
                    UnreadBadge(count: thread.unread, muted: thread.muted)
                  else
                    const SizedBox(height: 22),
                ],
              ),
              if (context.isWide)
                UiIconButton(
                  icon: Icons.more_horiz_rounded,
                  tooltip: context.t('المزيد', 'More'),
                  size: UiButtonSize.sm,
                  onPressed: onMore,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// People you talk to who are online now, across the top of the inbox.
class ActiveNowStrip extends StatelessWidget {
  const ActiveNowStrip({super.key, required this.onOpen});

  final void Function(UserProfile user) onOpen;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final List<UserProfile> people = app.chat.activeNow;
    if (people.isEmpty) {
      return const SizedBox.shrink();
    }
    return SizedBox(
      height: 100,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: people.length,
        separatorBuilder: (BuildContext context, int i) => const SizedBox(width: 14),
        itemBuilder: (BuildContext context, int i) {
          final UserProfile u = people[i];
          final String full = u.displayName(arabic: context.isArabic);
          final int space = full.indexOf(' ');
          return UiPressable(
            onTap: () => onOpen(u),
            semanticLabel: full,
            builder: (BuildContext context, Set<WidgetState> s) => SizedBox(
              width: 60,
              child: Column(
                children: <Widget>[
                  UiAvatar(
                    name: u.displayName(arabic: context.isArabic),
                    photo: u.photo,
                    seed: u.id,
                    size: 52,
                    online: true,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    space <= 0 ? full : full.substring(0, space),
                    style: context.tMutedSm,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
