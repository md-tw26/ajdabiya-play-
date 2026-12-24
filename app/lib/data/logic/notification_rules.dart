import 'package:ajdabiya_play/core/util/time_format.dart';
import 'package:ajdabiya_play/data/models/misc_models.dart';

/// The chips above the notification list.
enum NotifFilter { all, unread, social, play }

/// Likes, comments, follows and mentions.
const Set<NotifKind> kSocialKinds = <NotifKind>{
  NotifKind.like,
  NotifKind.comment,
  NotifKind.follow,
  NotifKind.mention,
};

/// Challenges, join requests, bookings, matches and tournaments.
const Set<NotifKind> kPlayKinds = <NotifKind>{
  NotifKind.challenge,
  NotifKind.joinRequest,
  NotifKind.booking,
  NotifKind.match,
  NotifKind.tournament,
};

bool matchesFilter(AppNotification n, NotifFilter f) => switch (f) {
  NotifFilter.all => true,
  NotifFilter.unread => !n.read,
  NotifFilter.social => kSocialKinds.contains(n.kind),
  NotifFilter.play => kPlayKinds.contains(n.kind),
};

/// Notifications under one day heading.
class NotifDay {
  const NotifDay(this.day, this.items);

  final DateTime day;
  final List<AppNotification> items;
}

/// Splits [list] (newest first) into calendar days, keeping the order.
List<NotifDay> groupByDay(List<AppNotification> list) {
  final List<NotifDay> days = <NotifDay>[];
  for (final AppNotification n in list) {
    if (days.isNotEmpty && sameDay(days.last.day, n.at)) {
      days.last.items.add(n);
    } else {
      days.add(NotifDay(DateTime(n.at.year, n.at.month, n.at.day), <AppNotification>[n]));
    }
  }
  return days;
}

/// How many notifications each filter would show, for the chip counts.
int countFor(List<AppNotification> list, NotifFilter f) =>
    list.where((AppNotification n) => matchesFilter(n, f)).length;
